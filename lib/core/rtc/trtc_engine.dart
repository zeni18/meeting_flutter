import 'dart:async';

import 'package:tencent_rtc_sdk/trtc_cloud.dart';
import 'package:tencent_rtc_sdk/trtc_cloud_def.dart';
import 'package:tencent_rtc_sdk/trtc_cloud_listener.dart';
import 'package:tencent_rtc_sdk/tx_device_manager.dart';

import 'engine.dart';

class TrtcEngine implements RtcEngine {
  final _events = StreamController<RtcEvent>.broadcast();
  @override
  Stream<RtcEvent> get events => _events.stream;
  TRTCCloud? _cloud;
  Completer<void>? _entering, _exiting;
  bool _inRoom = false, _capturing = false, _disposed = false;
  RtcRole _role = RtcRole.listener;
  RtcScene _scene = RtcScene.live;

  void _emit(RtcEvent event) {
    if (!_disposed && _exiting == null) _events.add(event);
  }

  void _failed() {
    final pending = _entering;
    if (pending != null && !pending.isCompleted) {
      pending.completeError(const RtcFailure('语音连接失败，请检查签名及进房权限'));
    } else {
      _emit(RtcEvent.failed);
    }
  }

  late final _listener = TRTCCloudListener(
    onEnterRoom: (result) {
      final pending = _entering;
      if (pending == null || pending.isCompleted) return;
      if (result <= 0) return _failed();
      _inRoom = true;
      pending.complete();
    },
    onExitRoom: (_) {
      _inRoom = false;
      final pending = _exiting;
      if (pending != null) {
        if (!pending.isCompleted) pending.complete();
      } else {
        _failed();
      }
    },
    onError: (_, _) => _failed(),
    onConnectionLost: () => _emit(RtcEvent.reconnecting),
    onTryToReconnect: () => _emit(RtcEvent.reconnecting),
    onConnectionRecovery: () => _emit(RtcEvent.recovered),
    onRemoteUserEnterRoom: (_) => _emit(RtcEvent.peerJoined),
    onRemoteUserLeaveRoom: (_, _) => _emit(RtcEvent.peerLeft),
  );

  @override
  Future<void> join(RtcGrant grant) async {
    if (_disposed || _inRoom || _entering != null) {
      throw const RtcFailure('语音连接状态已改变');
    }
    final data = grant.credentials;
    final appId = data['sdkAppId'] as int;
    final sig = data['userSig'] as String;
    final key = data['privateMapKey'] as String;
    if (grant.provider != 'trtc' || appId <= 0 || sig.isEmpty || key.isEmpty) {
      throw const RtcFailure('语音凭证无效');
    }
    if (_cloud == null) {
      _cloud = await TRTCCloud.sharedInstance();
      _cloud!.registerListener(_listener);
    }
    _role = grant.role;
    _scene = grant.scene;
    final ready = _entering = Completer<void>();
    try {
      _cloud!.enterRoom(
        TRTCParams(
          sdkAppId: appId,
          userId: grant.userId,
          userSig: sig,
          strRoomId: grant.channel,
          privateMapKey: key,
          role: _role == RtcRole.speaker
              ? TRTCRoleType.anchor
              : TRTCRoleType.audience,
        ),
        _scene == RtcScene.live
            ? TRTCAppScene.voiceChatRoom
            : TRTCAppScene.audioCall,
      );
      await ready.future.timeout(const Duration(seconds: 12));
    } finally {
      _entering = null;
    }
  }

  @override
  Future<void> changeRole(RtcGrant grant) async {
    if (_role == grant.role) return;
    // The Flutter switchRole API has no privateMapKey parameter.
    await _exit();
    await join(grant);
  }

  @override
  Future<void> setMicrophone(bool enabled) async {
    if (enabled == _capturing) return;
    if (enabled) {
      if (!_inRoom || _role != RtcRole.speaker) {
        throw const RtcFailure('请先上麦');
      }
      _cloud!.startLocalAudio(
        _scene == RtcScene.call
            ? TRTCAudioQuality.speech
            : TRTCAudioQuality.defaultMode,
      );
    } else {
      _cloud?.stopLocalAudio();
    }
    _capturing = enabled;
  }

  @override
  Future<void> setPlayback(bool enabled) async {
    _cloud!.muteAllRemoteAudio(!enabled);
  }

  @override
  Future<void> setSpeakerphone(bool enabled) async {
    final result = _cloud!.getDeviceManager().setAudioRoute(
      enabled ? TXAudioRoute.speakerPhone : TXAudioRoute.earpiece,
    );
    if (result < 0) throw const RtcFailure('无法切换音频输出');
  }

  Future<void> _exit() async {
    await setMicrophone(false);
    final done = _exiting = Completer<void>();
    try {
      _cloud!.exitRoom();
      if (_inRoom) await done.future.timeout(const Duration(seconds: 3));
    } finally {
      _exiting = null;
    }
  }

  @override
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    try {
      if (_cloud != null) await _exit();
    } finally {
      _cloud?.unRegisterListener(_listener);
      if (_cloud != null) TRTCCloud.destroySharedInstance();
      _cloud = null;
      await _events.close();
    }
  }
}
