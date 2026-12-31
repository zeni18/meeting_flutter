import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:metting_flutter/core/rtc/engine.dart';
import 'package:metting_flutter/core/rtc/session.dart';
import 'package:metting_flutter/shared/models.dart';

import 'rtc_fake.dart';

Json state({
  bool call = false,
  bool speaker = false,
  String provider = 'fake',
}) => {
  'sessionId': 'a',
  'status': 'active',
  'grant': {
    'userId': 'u',
    'channel': 'room',
    'provider': provider,
    'scene': call ? 'call' : 'live',
    'role': speaker ? 'speaker' : 'listener',
    'expiresAt': DateTime.now()
        .add(const Duration(minutes: 5))
        .toIso8601String(),
    'credentials': <String, dynamic>{},
  },
  if (speaker && !call)
    'seats': [
      {'position': 2, 'userId': 'u', 'muted': true},
    ],
};

void main() {
  test('听众不请求权限，抢麦冲突不升级，换麦、后台和退出都关闭采集', () async {
    final adapter = MockRtcEngine();
    bool allowed = false;
    int requests = 0;
    final actions = <String>[];
    final voice = RtcSession(
      scene: RtcScene.live,
      id: 'room1',
      factory: (name) {
        expect(name, 'fake');
        return adapter;
      },
      requestMicrophone: () async {
        requests++;
        return allowed;
      },
      send: (path, data) async {
        expect(path, '/rtc/rooms/room1');
        actions.add(data['action']);
        if (data['action'] == 'join') return state();
        expect(data['sessionId'], 'a');
        if (data['seat'] == 3) {
          final req = RequestOptions(path: path);
          throw DioException(
            requestOptions: req,
            response: Response(requestOptions: req, statusCode: 409),
          );
        }
        if (data['action'] == 'seat') return state(speaker: data['seat'] != 0);
        return {'sessionId': 'a', 'status': 'active'};
      },
    );
    await voice.start();
    await voice.toggleMicrophone();
    expect(requests, 0);
    expect(voice.active, true);
    await voice.moveTo(3);
    expect(voice.canPublish, false);
    expect(voice.ended, false);
    await voice.moveTo(2);
    expect(voice.seats[2]?.userId, 'u');
    expect(voice.canPublish, true);
    expect(adapter.capturing, false);
    expect(requests, 0);
    await voice.toggleMicrophone();
    expect(adapter.capturing, false);
    allowed = true;
    await voice.toggleMicrophone();
    expect(adapter.capturing, true);
    voice.background(true);
    await Future<void>.delayed(Duration.zero);
    expect(adapter.capturing, false);
    voice.background(false);
    await voice.toggleOutput();
    expect(adapter.listening, false);
    await voice.toggleMicrophone();
    await voice.moveTo(0);
    expect(adapter.capturing, false);
    expect(voice.canPublish, false);
    expect(adapter.listening, false);
    await voice.close();
    await voice.close();
    expect(actions.last, 'leave');
    expect(adapter.disposed, 1);
  });

  test('来电在接听前不启动引擎，接听、免提、重连、挂断与 IM 独立', () async {
    final adapter = MockRtcEngine();
    final actions = <String>[];
    final voice = RtcSession(
      scene: RtcScene.call,
      id: 'order',
      invitation: 'a',
      send: (path, data) async {
        actions.add(data['action']);
        if (data['action'] == 'accept') return state(call: true, speaker: true);
        return {'status': 'ringing', 'sessionId': 'a'};
      },
      requestMicrophone: () async => true,
      factory: (_) => adapter,
    );
    await voice.start();
    expect(voice.status, RtcStatus.incoming);
    expect(adapter.grant, isNull);
    await voice.answer();
    expect(adapter.capturing, true);
    adapter.signals.add(RtcEvent.peerJoined);
    expect(voice.peerOnline, true);
    adapter.signals.add(RtcEvent.reconnecting);
    expect(voice.reconnecting, true);
    adapter.signals.add(RtcEvent.recovered);
    expect(voice.reconnecting, false);
    await voice.toggleOutput();
    expect(adapter.speakerphone, true);
    await voice.close();
    expect(adapter.capturing, false);
    expect(actions, ['heartbeat', 'accept', 'end']);
  });

  test('未知厂商拒绝连接并释放房间，不伪装接通', () async {
    final actions = <String>[];
    final voice = RtcSession(
      scene: RtcScene.live,
      id: 'room2',
      send: (_, data) async {
        actions.add(data['action']);
        return state(provider: 'unsupported');
      },
      requestMicrophone: () async => true,
    );
    await voice.start();
    expect(voice.ended, true);
    expect(voice.error, isNotNull);
    await voice.close();
    expect(actions, ['join', 'leave']);
  });

  test('等待进房回包时退出，不创建引擎且释放刚收到的会话', () async {
    final pending = Completer<Json>();
    final actions = <String>[];
    final voice = RtcSession(
      scene: RtcScene.live,
      id: 'room1',
      send: (_, data) async {
        actions.add(data['action']);
        return pending.future;
      },
      requestMicrophone: () async => true,
      factory: (_) => throw StateError('unexpected'),
    );
    final entering = voice.start();
    final closing = voice.close();
    pending.complete(state());
    await entering;
    await closing;
    expect(actions, ['join', 'leave']);
    expect(voice.ended, true);
    expect(voice.error, isNull);
  });
}
