import 'dart:async';

import 'package:agora_rtc_engine/agora_rtc_engine.dart' as sdk;
import 'package:flutter_test/flutter_test.dart';
import 'package:metting_flutter/core/rtc/agora_engine.dart';
import 'package:metting_flutter/core/rtc/engine.dart';
import 'package:metting_flutter/core/rtc/session.dart';
import 'package:metting_flutter/shared/models.dart';

const _id = 'abababababababababababababababab';
const _conn = sdk.RtcConnection(channelId: 'test');

/// Only replace the SDK boundary. The adapter and RtcSession run normally.
class _Sdk extends Fake implements sdk.RtcEngine {
  late sdk.RtcEngineEventHandler handler;
  late sdk.ChannelMediaOptions options;
  int joins = 0, releases = 0, leaves = 0;
  bool reject = false, handsFree = false, mutedRemote = false;
  final capture = <bool>[];
  final renewals = <String>[];
  Completer<void>? startAudio;
  @override
  Future<void> initialize(sdk.RtcEngineContext context) async {
    expect(context.appId, _id);
  }

  @override
  void registerEventHandler(sdk.RtcEngineEventHandler eventHandler) {
    handler = eventHandler;
  }

  @override
  void unregisterEventHandler(sdk.RtcEngineEventHandler eventHandler) {
    expect(eventHandler, same(handler));
  }

  @override
  Future<void> joinChannelWithUserAccount({
    required String token,
    required String channelId,
    required String userAccount,
    sdk.ChannelMediaOptions? options,
  }) async {
    joins++;
    expect(capture, [false]);
    expect(channelId, 'test');
    expect(userAccount, 'alice');
    expect(token, 'first');
    this.options = options!;
    if (reject) {
      handler.onError!(sdk.ErrorCodeType.errInvalidToken, '');
    } else {
      handler.onJoinChannelSuccess!(_conn, 0);
    }
  }

  @override
  Future<void> updateChannelMediaOptions(
    sdk.ChannelMediaOptions options,
  ) async {
    this.options = options;
  }

  @override
  Future<void> enableLocalAudio(bool enabled) async {
    capture.add(enabled);
    if (enabled) await startAudio?.future;
  }

  @override
  Future<void> renewToken(String token) async => renewals.add(token);
  @override
  Future<void> muteAllRemoteAudioStreams(bool mute) async => mutedRemote = mute;
  @override
  Future<void> setEnableSpeakerphone(bool speakerOn) async =>
      handsFree = speakerOn;
  @override
  Future<void> leaveChannel({sdk.LeaveChannelOptions? options}) async =>
      leaves++;
  @override
  Future<void> release({bool sync = false}) async => releases++;
}

Json _grant({
  String token = 'first',
  bool call = false,
  bool speaker = false,
  int seconds = 300,
}) => {
  'provider': 'agora',
  'channel': 'test',
  'userId': 'alice',
  'role': call || speaker ? 'speaker' : 'listener',
  'scene': call ? 'call' : 'live',
  'expiresAt': DateTime.now().add(Duration(seconds: seconds)).toIso8601String(),
  'credentials': <String, dynamic>{'appId': _id, 'token': token},
};

void main() {
  test('声网听众进房不采集，上下麦同时更换权限和凭证', () async {
    final native = _Sdk();
    final engine = AgoraEngine(create: () => native);
    await engine.join(RtcGrant.fromJson(_grant()));
    expect(
      native.options.channelProfile,
      sdk.ChannelProfileType.channelProfileLiveBroadcasting,
    );
    expect(
      native.options.clientRoleType,
      sdk.ClientRoleType.clientRoleAudience,
    );
    expect(native.options.autoSubscribeAudio, true);
    expect(native.options.autoSubscribeVideo, false);
    expect(native.options.publishCameraTrack, false);
    expect(native.options.publishMicrophoneTrack, false);
    await expectLater(engine.setMicrophone(true), throwsA(isA<RtcFailure>()));
    await engine.changeRole(
      RtcGrant.fromJson(_grant(speaker: true, token: 'seat')),
    );
    expect(
      native.options.clientRoleType,
      sdk.ClientRoleType.clientRoleBroadcaster,
    );
    expect(native.options.token, 'seat');
    expect(native.capture, [false]);
    await engine.setMicrophone(true);
    expect(native.options.publishMicrophoneTrack, true);
    await engine.setPlayback(false);
    expect(native.mutedRemote, true);
    await engine.changeRole(RtcGrant.fromJson(_grant(token: 'listen')));
    expect(native.capture, [false, true, false]);
    expect(native.options.token, 'listen');
    expect(
      native.options.clientRoleType,
      sdk.ClientRoleType.clientRoleAudience,
    );
    expect(native.options.publishMicrophoneTrack, false);
    await engine.dispose();
    await engine.dispose();
    expect(native.leaves, 1);
    expect(native.releases, 1);
  });

  test('一对一通话用心跳提前续期，处理 SDK 续签通知和免提，不中断采集', () async {
    final native = _Sdk();
    var count = 0;
    final voice = RtcSession(
      scene: RtcScene.call,
      id: 'order',
      requestMicrophone: () async => true,
      factory: (name) {
        expect(name, 'agora');
        return AgoraEngine(create: () => native);
      },
      send: (_, body) async {
        final request = body['grant'] == true;
        final token = count++ == 0 ? 'first' : 'token$count';
        return {
          'sessionId': 'session',
          'status': 'active',
          if (request)
            'grant': _grant(
              call: true,
              token: token,
              seconds: count == 1 ? 32 : 300,
            ),
        };
      },
    );
    addTearDown(voice.close);
    await voice.start();
    expect(voice.active, true, reason: voice.error);
    await voice.poll();
    await voice.poll();
    expect(native.renewals, ['token2']);
    native.handler.onTokenPrivilegeWillExpire!(_conn, 'token2');
    native.handler.onUserJoined!(_conn, 23, 0);
    await Future<void>.delayed(Duration.zero);
    await voice.poll();
    expect(native.renewals, ['token2', 'token4']);
    expect(native.joins, 1);
    expect(native.capture, [false, true]);
    expect(voice.peerOnline, true);
    await voice.toggleOutput();
    expect(native.handsFree, true);
    await voice.close();
    expect(native.capture.last, false);
    expect(native.releases, 1);
  });

  test('声网拒绝错误凭证，不能把入会请求成功当成已进房', () async {
    final native = _Sdk()..reject = true;
    final engine = AgoraEngine(create: () => native);
    await expectLater(
      engine.join(RtcGrant.fromJson(_grant())),
      throwsA(isA<RtcFailure>()),
    );
    await engine.dispose();
    expect(native.capture, [false]);
    expect(native.releases, 1);
  });

  test('开麦等待系统响应期间进入后台，完成后立即关闭采集', () async {
    final native = _Sdk()..startAudio = Completer<void>();
    final voice = RtcSession(
      scene: RtcScene.call,
      id: 'order',
      requestMicrophone: () async => true,
      factory: (_) => AgoraEngine(create: () => native),
      send: (_, _) async => {
        'sessionId': 'session',
        'status': 'active',
        'grant': _grant(call: true),
      },
    );
    addTearDown(voice.close);
    final joining = voice.start();
    await Future<void>.delayed(Duration.zero);
    expect(native.capture, [false, true]);
    voice.background(true);
    native.startAudio!.complete();
    await joining;
    expect(native.capture, [false, true, false]);
    expect(voice.muted, true);
  });
}
