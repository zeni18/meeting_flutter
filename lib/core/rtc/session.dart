import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../../shared/models.dart';
import 'engine.dart';
import 'factory.dart';

typedef RtcCommand = Future<Json> Function(String path, Json data);

enum RtcStatus { connecting, incoming, ringing, active, ended }

class RtcSeat {
  RtcSeat.fromJson(Json row)
    : userId = row['userId'] as String,
      muted = row['muted'] as bool;
  final String userId;
  final bool muted;
}

/// Signaling is independent of the media SDK and of chat IM.
class RtcSession extends ChangeNotifier {
  RtcSession({
    required this.scene,
    required this.id,
    required this.send,
    required this.requestMicrophone,
    this.factory = createRtcEngine,
    String? invitation,
  }) : _sessionId = invitation,
       status = invitation == null ? RtcStatus.connecting : RtcStatus.incoming;

  final RtcCommand send;
  final RtcScene scene;
  final String id;
  final RtcFactory factory;
  final Future<bool> Function() requestMicrophone;
  String? _sessionId;
  RtcStatus status;
  RtcEngine? _engine;
  RtcGrant? _grant;
  StreamSubscription<RtcEvent>? _subscription;
  Timer? _timer;
  Future<void>? _closing;
  Future<void> _pending = Future.value();
  bool _busy = false, _background = false;
  bool _renewRequested = false;
  int _failures = 0;
  String? error;
  bool muted = true, playback = true, handsFree = false;
  bool reconnecting = false, peerOnline = false;
  int count = 0;
  Map<int, RtcSeat> seats = {};
  String? get userId => _grant?.userId;
  bool get active => status == RtcStatus.active;
  bool get ended => status == RtcStatus.ended;
  bool get call => scene == RtcScene.call;
  bool get canPublish => active && _grant?.role == RtcRole.speaker;
  String get _path =>
      '/rtc/${call ? 'orders' : 'rooms'}/${Uri.encodeComponent(id)}';

  Future<Json> _command(String action, {int? position}) => send(_path, {
    'action': action,
    if (_sessionId != null) 'sessionId': _sessionId,
    'seat': ?position,
    'muted': muted,
    'grant':
        status != RtcStatus.incoming &&
        (_engine == null || action == 'heartbeat' && _needsRenewal),
  });

  bool get _needsRenewal {
    final grant = _grant;
    return _engine is RenewableRtcEngine &&
        grant != null &&
        (_renewRequested ||
            grant.expiresAt.difference(DateTime.now()) <=
                const Duration(seconds: 45));
  }

  Future<void> start() => _run(() async {
    if (status == RtcStatus.incoming) {
      await _refresh();
    } else {
      if (call && !await requestMicrophone()) {
        throw const RtcFailure('通话需要麦克风权限');
      }
      if (ended) return;
      await _update(await _command(call ? 'dial' : 'join'));
    }
    if (!ended) {
      _timer = Timer.periodic(Duration(seconds: call ? 2 : 4), (_) => poll());
    }
  });

  Future<void> answer() => _run(() async {
    if (status != RtcStatus.incoming) return;
    if (!await requestMicrophone()) throw const RtcFailure('通话需要麦克风权限');
    if (ended) return;
    status = RtcStatus.connecting;
    await _update(await _command('accept'));
  });

  Future<void> poll() => _run(_refresh, polling: true);

  Future<void> _refresh() async {
    final response = await _command('heartbeat');
    await _update(response);
  }

  Future<void> moveTo(int position) => _run(() async {
    if (!active || call) return;
    await _mute();
    await _update(await _command('seat', position: position));
  }, seat: true);

  Future<void> toggleMicrophone() => _run(() async {
    if (!canPublish) return;
    if (muted) {
      if (!await requestMicrophone()) {
        error = '请允许麦克风权限后再开麦';
        return;
      }
      if (_background || ended) return;
      await _unmute();
    } else {
      await _mute();
    }
    if (!call && !ended) await _refresh();
  });

  Future<void> _unmute() async {
    final engine = _engine!;
    await engine.setMicrophone(true);
    // A native audio start may finish after the app has been backgrounded.
    if (_background || ended) {
      await engine.setMicrophone(false);
      return;
    }
    muted = false;
  }

  Future<void> _mute() async {
    if (muted) return;
    await _engine?.setMicrophone(false);
    muted = true;
  }

  Future<void> toggleOutput() => _run(() async {
    if (!active) return;
    if (call) {
      try {
        await _engine!.setSpeakerphone(!handsFree);
        handsFree = !handsFree;
      } on RtcFailure catch (failure) {
        error = failure.message;
      }
    } else {
      await _engine!.setPlayback(!playback);
      playback = !playback;
    }
  });

  void background(bool value) {
    _background = value;
    if (value && !ended) {
      unawaited(
        _mute()
            .then((_) {
              if (!ended) notifyListeners();
            })
            .catchError((Object _) {
              unawaited(close('无法关闭麦克风，已退出语音'));
            }),
      );
    }
  }

  Future<void> _update(Json data) async {
    _sessionId = data['sessionId'] as String;
    if (ended) return;
    if (data['status'] == 'ringing') {
      if (status != RtcStatus.incoming) status = RtcStatus.ringing;
      return;
    }
    if (data['status'] != 'active' ||
        status == RtcStatus.incoming && data['grant'] == null) {
      throw const RtcFailure('语音已结束');
    }
    if (data['grant'] case final Json payload) {
      final g = RtcGrant.fromJson(payload);
      if (g.scene != scene ||
          g.channel.isEmpty ||
          g.userId.isEmpty ||
          g.expiresAt.isBefore(DateTime.now()) ||
          (_grant != null &&
              (_grant!.userId != g.userId ||
                  _grant!.provider != g.provider ||
                  _grant!.channel != g.channel))) {
        throw const RtcFailure('语音凭证无效，请重新进入');
      }
      if (_engine == null) {
        final engine = _engine = factory(g.provider);
        _subscription = engine.events.listen(_onEvent);
        await engine.join(g);
        if (ended) return;
        if (call) {
          await engine.setSpeakerphone(handsFree);
          if (ended) return;
        }
        if (call && !_background) await _unmute();
      } else if (_grant!.role != g.role) {
        await _engine!.changeRole(g);
      } else if (_engine case final RenewableRtcEngine engine) {
        await engine.renewGrant(g);
      }
      if (ended) return;
      _renewRequested = false;
      _grant = g;
      if (!call) await _engine!.setPlayback(playback);
    }
    if (ended) return;
    if (_grant == null) throw const RtcFailure('缺少语音凭证');
    count = data['count'] as int? ?? 0;
    seats = {
      for (final row in (data['seats'] as List? ?? const []).cast<Json>())
        row['position'] as int: RtcSeat.fromJson(row),
    };
    status = RtcStatus.active;
  }

  void _onEvent(RtcEvent event) {
    if (ended) return;
    switch (event) {
      case RtcEvent.renewGrant:
        _renewRequested = true;
        return;
      case RtcEvent.failed:
        unawaited(close('实时语音连接失败'));
        return;
      case RtcEvent.reconnecting:
        reconnecting = true;
      case RtcEvent.recovered:
        reconnecting = false;
      case RtcEvent.peerJoined:
        peerOnline = true;
      case RtcEvent.peerLeft:
        peerOnline = false;
    }
    notifyListeners();
  }

  Future<void> _run(
    Future<void> Function() action, {
    bool polling = false,
    bool seat = false,
  }) async {
    if (ended) return;
    if (_busy) {
      if (polling) return;
      await _pending;
      if (ended || _busy) return;
    }
    _busy = true;
    final done = Completer<void>();
    _pending = done.future;
    if (!polling) error = null;
    try {
      await action();
      _failures = 0;
    } on DioException catch (e) {
      final code = e.response?.statusCode;
      if (seat && (code == 409 || code == 422)) {
        error = '该麦位暂不可用';
      } else if (polling &&
          (code == null || code >= 500 && code != 503) &&
          ++_failures < 3) {
        // Short network interruptions should not hang up a healthy media channel.
      } else {
        unawaited(
          close(switch (code) {
            503 => '服务端尚未配置实时语音',
            404 => call ? '通话已结束或邀请已超时' : '房间会话已失效',
            409 => call ? '对方忙线或订单状态已变化' : '请先退出其他语音会话',
            401 => '登录已失效',
            _ => '无法连接语音服务',
          }),
        );
      }
    } catch (e) {
      unawaited(close(e is RtcFailure ? e.message : '语音连接失败，请稍后重试'));
    } finally {
      _busy = false;
      done.complete();
      if (!ended) notifyListeners();
    }
  }

  Future<void> close([String? reason]) => _closing ??= _shutdown(reason);

  Future<void> _shutdown(String? reason) async {
    final decline = status == RtcStatus.incoming;
    status = RtcStatus.ended;
    error = reason;
    _timer?.cancel();
    // Stop capture before waiting for any outstanding HTTP heartbeat.
    try {
      await _mute();
    } catch (_) {
      // Dispose below also tears down the native audio device.
    }
    await _pending;
    muted = true;
    seats = {};
    _grant = null;
    // End the server lease while the SDK is draining its exit callbacks.
    final release = _release(decline);
    final cancelled = _subscription?.cancel();
    try {
      await _engine?.dispose();
      await cancelled;
    } catch (_) {
      // The SDK may already have torn down the channel after a fatal error.
    }
    _engine = null;
    notifyListeners();
    await release;
  }

  Future<void> _release(bool decline) async {
    if (_sessionId != null) {
      try {
        await _command(
          !call
              ? 'leave'
              : decline
              ? 'decline'
              : 'end',
        );
      } catch (_) {
        // Server leases expire automatically after a dropped connection.
      }
    }
  }
}
