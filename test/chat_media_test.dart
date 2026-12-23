import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:metting_flutter/app/app.dart';
import 'package:metting_flutter/core/network/api.dart';
import 'package:metting_flutter/core/network/mock_server.dart';
import 'package:metting_flutter/features/chat/media_device.dart';
import 'package:metting_flutter/shared/providers.dart';
import 'package:metting_flutter/shared/repository.dart';
import 'package:metting_flutter/shared/widgets.dart';

import 'fake_media.dart';
import 'widget_test.dart' show MemoryStore;

class _PlaybackProbe extends VoicePlayback {
  @override
  Future<void> toggle(String url) async {
    state = state == url ? null : url;
  }
}

void main() {
  test('本地附件保留类型和时长，拒绝越界录音与真实网络提交', () async {
    final api = ApiClient(server: MockServer(latency: Duration.zero))
      ..token = 'local-demo-only';
    addTearDown(() => api.dio.close());
    final repo = VoiceRepository(api);
    await repo.sendLocalMedia('u4', 'file:///example.jpg');
    await repo.sendLocalMedia('u4', 'file:///example.m4a', voiceSeconds: 7);
    for (final duration in [0, 61]) {
      await expectLater(
        repo.sendLocalMedia(
          'u4',
          'file:///example.m4a',
          voiceSeconds: duration,
        ),
        throwsException,
      );
    }
    final messages = await repo.messages('u4');
    expect(messages.map((m) => m.type), ['image', 'voice']);
    expect(messages.last.durationSeconds, 7);
    expect((await repo.conversations()).single.lastMessage.text, '[语音]');
    final online = ApiClient(mock: false, base: 'https://example.invalid');
    addTearDown(() => online.dio.close());
    await expectLater(
      VoiceRepository(online).sendLocalMedia('u4', 'file:///test.jpg'),
      throwsStateError,
    );
  });
  testWidgets('语音播放、权限拒绝、短按、上滑撤销、切后台、时长上限及快捷语音', (t) async {
    t.view.physicalSize = const Size(375, 812);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final device = TestMediaDevice();
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          localProvider.overrideWithValue(
            MemoryStore()..token = 'local-demo-only',
          ),
          mediaDeviceProvider.overrideWithValue(device),
          playingProvider.overrideWith(_PlaybackProbe.new),
        ],
        child: const VoiceApp(),
      ),
    );
    Future<void> settle() async {
      for (int i = 0; i < 10; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
    }

    Future<void> tap(Finder f) async {
      await t.tap(f.last);
      await settle();
    }

    Future<TestGesture> hold() async {
      final press = await t.startGesture(
        t.getCenter(find.byKey(const Key('hold-record'))),
      );
      await t.pump(const Duration(milliseconds: 600));
      await t.pump();
      return press;
    }

    await settle();
    await tap(find.text('消息'));
    await tap(find.byTooltip('关闭通知提示'));
    await tap(find.text('可可'));
    await tap(find.text('3″'));
    expect(find.byIcon(Icons.stop_circle_outlined), findsOneWidget);
    await tap(find.text('3″'));
    expect(find.byIcon(Icons.stop_circle_outlined), findsNothing);
    await tap(find.byKey(const Key('chat-voice')));
    device.granted = false;
    await (await hold()).up();
    await settle();
    expect(device.started, 0);
    device.granted = true;
    await (await hold()).up();
    await settle();
    expect(device.cancelled, 1);
    final cancel = await hold();
    await settle();
    await cancel.moveBy(const Offset(0, -80));
    await t.pump();
    expect(find.text('松开手指，取消发送'), findsOneWidget);
    await cancel.up();
    await settle();
    expect(device.cancelled, 2);
    final background = await hold();
    await settle();
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await background.up();
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await settle();
    expect(device.cancelled, 3);
    expect(device.saved, 0);
    final timeout = await hold();
    await t.pump(const Duration(seconds: 60));
    await timeout.up();
    await settle();
    expect(device.saved, 1);
    expect(find.text('60″'), findsOneWidget);
    await tap(find.text('添加快捷回复'));
    await tap(find.text('快捷语音'));
    await tap(find.text('添加快捷语音'));
    final clip = await hold();
    await t.pump(const Duration(milliseconds: 2100));
    await clip.up();
    await settle();
    expect(device.saved, 2);
    expect(find.text('2″'), findsOneWidget);
  });
}
