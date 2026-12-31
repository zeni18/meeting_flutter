import 'dart:async';

import 'package:agora_rtc_engine/agora_rtc_engine.dart' as sdk;

import 'engine.dart';

/// One voice channel per session. The account is the one signed by the server.
class AgoraEngine implements RenewableRtcEngine {
  AgoraEngine({sdk.RtcEngine Function()? create})
    : _create = create ?? sdk.createAgoraRtcEngine;

  final sdk.RtcEngine Function() _create;
  final _events = StreamController<RtcEvent>.broadcast();
  @override
  Stream<RtcEvent> get events => _events.stream;
  sdk.RtcEngine? _rtc;
  Completer<bool>? _joining;
  RtcGrant? _grant;
  bool _disposed = false, _capturing = false;

  void _emit(RtcEvent event) {
    if (!_disposed) _events.add(event);
  }

  void _failed() {
    final joining = _joining;
    if (joining != null && !joining.isCompleted) {
      joining.complete(false);
    } else {
      _emit(RtcEvent.failed);
    }
  }

  late final _handler = sdk.RtcEngineEventHandler(
    onJoinChannelSuccess: (_, _) {
      final joining = _joining;
      if (joining != null && !joining.isCompleted) joining.complete(true);
    },
    onConnectionStateChanged: (_, state, _) {
      switch (state) {
        case sdk.ConnectionStateType.connectionStateReconnecting:
          _emit(RtcEvent.reconnecting);
        case sdk.ConnectionStateType.connectionStateConnected:
          _emit(RtcEvent.recovered);
        case sdk.ConnectionStateType.connectionStateFailed:
        case sdk.ConnectionStateType.connectionStateDisconnected:
          _failed();
        default:
          break;
      }
    },
    onRejoinChannelSuccess: (_, _) => _emit(RtcEvent.recovered),
    onConnectionLost: (_) => _emit(RtcEvent.reconnecting),
    onUserJoined: (_, _, _) => _emit(RtcEvent.peerJoined),
    onUserOffline: (_, _, _) => _emit(RtcEvent.peerLeft),
    onTokenPrivilegeWillExpire: (_, _) => _emit(RtcEvent.renewGrant),
    onRequestToken: (_) => _emit(RtcEvent.renewGrant),
    onError: (code, _) {
      if (code == sdk.ErrorCodeType.errTokenExpired && _grant != null) {
        _emit(RtcEvent.renewGrant);
      } else if (_joining != null ||
          code == sdk.ErrorCodeType.errInvalidToken ||
          code == sdk.ErrorCodeType.errNoPermission) {
        _failed();
      }
    },
  );

  ({String appId, String token}) _credentials(RtcGrant grant) {
    final appId = grant.credentials['appId'];
    final token = grant.credentials['token'];
    final previous = _grant;
    if (grant.provider != 'agora' ||
        grant.channel.isEmpty ||
        grant.userId.isEmpty ||
        grant.scene == RtcScene.call && grant.role != RtcRole.speaker ||
        appId is! String ||
        !RegExp(r'^[0-9a-fA-F]{32}$').hasMatch(appId) ||
        token is! String ||
        token.isEmpty ||
        previous != null &&
            (previous.credentials['appId'] != appId ||
                previous.channel != grant.channel ||
                previous.userId != grant.userId ||
                previous.scene != grant.scene)) {
      throw const RtcFailure('声网语音凭证无效');
    }
    return (appId: appId, token: token);
  }

  sdk.ClientRoleType _role(RtcGrant grant) => grant.role == RtcRole.speaker
      ? sdk.ClientRoleType.clientRoleBroadcaster
      : sdk.ClientRoleType.clientRoleAudience;

  @override
  Future<void> join(RtcGrant grant) async {
    if (_disposed || _rtc != null) throw const RtcFailure('语音连接状态已改变');
    final auth = _credentials(grant);
    final rtc = _rtc = _create();
    final profile = grant.scene == RtcScene.call
        ? sdk.ChannelProfileType.channelProfileCommunication
        : sdk.ChannelProfileType.channelProfileLiveBroadcasting;
    await rtc.initialize(
      sdk.RtcEngineContext(appId: auth.appId, channelProfile: profile),
    );
    rtc.registerEventHandler(_handler);
    // Suppressing publication alone would still leave the device capturing.
    await rtc.enableLocalAudio(false);
    final joining = _joining = Completer<bool>();
    try {
      await rtc.joinChannelWithUserAccount(
        token: auth.token,
        channelId: grant.channel,
        userAccount: grant.userId,
        options: sdk.ChannelMediaOptions(
          channelProfile: profile,
          clientRoleType: _role(grant),
          publishMicrophoneTrack: false,
          publishCameraTrack: false,
          autoSubscribeAudio: true,
          autoSubscribeVideo: false,
        ),
      );
      if (!await joining.future.timeout(
        const Duration(seconds: 12),
        onTimeout: () => false,
      )) {
        throw const RtcFailure('声网连接失败，请检查进房凭证及网络');
      }
      _grant = grant;
    } finally {
      _joining = null;
    }
  }

  @override
  Future<void> changeRole(RtcGrant grant) async {
    final auth = _credentials(grant);
    await setMicrophone(false);
    await _rtc!.updateChannelMediaOptions(
      sdk.ChannelMediaOptions(
        token: auth.token,
        clientRoleType: _role(grant),
        publishMicrophoneTrack: false,
      ),
    );
    _grant = grant;
  }

  @override
  Future<void> renewGrant(RtcGrant grant) async {
    final auth = _credentials(grant);
    if (_grant?.role != grant.role) throw const RtcFailure('语音角色已改变');
    await _rtc!.renewToken(auth.token);
    _grant = grant;
  }

  @override
  Future<void> setMicrophone(bool enabled) async {
    if (_capturing == enabled) return;
    if (enabled && (_disposed || _grant?.role != RtcRole.speaker)) {
      throw const RtcFailure('请先上麦');
    }
    final rtc = _rtc!;
    if (enabled) await rtc.enableLocalAudio(true);
    try {
      await rtc.updateChannelMediaOptions(
        sdk.ChannelMediaOptions(publishMicrophoneTrack: enabled),
      );
    } catch (_) {
      if (enabled) await rtc.enableLocalAudio(false);
      rethrow;
    } finally {
      if (!enabled) await rtc.enableLocalAudio(false);
    }
    _capturing = enabled;
  }

  @override
  Future<void> setPlayback(bool enabled) =>
      _rtc!.muteAllRemoteAudioStreams(!enabled);

  @override
  Future<void> setSpeakerphone(bool enabled) async {
    try {
      await _rtc!.setEnableSpeakerphone(enabled);
    } on sdk.AgoraRtcException {
      throw const RtcFailure('无法切换音频输出');
    }
  }

  @override
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    _failed();
    final rtc = _rtc;
    try {
      if (rtc != null) {
        try {
          rtc.unregisterEventHandler(_handler);
          if (_capturing) await rtc.enableLocalAudio(false);
          if (_grant != null) await rtc.leaveChannel();
        } finally {
          await rtc.release(sync: true);
        }
      }
    } finally {
      _rtc = null;
      _grant = null;
      await _events.close();
    }
  }
}
