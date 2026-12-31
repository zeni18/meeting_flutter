// flutter test --no-pub --dart-define=RTC_ENABLED=true test/rtc_preview.dart
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:metting_flutter/app/app.dart';
import 'package:metting_flutter/core/network/preview_client.dart';
import 'package:metting_flutter/core/rtc/engine.dart';
import 'package:metting_flutter/features/chat/media_device.dart';
import 'package:metting_flutter/features/discovery/room_gifts.dart';
import 'package:metting_flutter/features/operations/ledger.dart';
import 'package:metting_flutter/features/rtc/order_call.dart';
import 'package:metting_flutter/features/rtc/voice.dart';
import 'package:metting_flutter/shared/models.dart';
import 'package:metting_flutter/shared/providers.dart';

import 'rtc_fake.dart';
import 'widget_test.dart' show MemoryStore;

class _Mic extends Fake implements ChatCapture {
  @override
  Future<bool> hasPermission({required bool request}) async => true;
  @override
  Future<void> dispose() async {}
}

class _Media extends MediaDevice {
  @override
  ChatCapture createCapture() => _Mic();
}

class _Server extends Fake implements PreviewClient {
  int seat = 0;
  bool incoming = false, accepted = false;
  bool slide = false;
  String orderId = 'example';
  int joins = 0;
  @override
  Future<Json> get(String path) async => incoming
      ? {
          'status': 'ringing',
          'orderId': orderId,
          'sessionId': 'call',
          if (slide) 'answerMode': 'slide',
        }
      : {'status': 'idle'};
  @override
  Future<Json> command(String path, Json data) async {
    final call = path.contains('orders');
    if (data['action'] == 'join') joins++;
    if (data['action'] == 'accept') accepted = true;
    if (data['action'] == 'end' || data['action'] == 'decline') {
      incoming = false;
      accepted = false;
    }
    if (call && !accepted) return {'sessionId': 'call', 'status': 'ringing'};
    if (data['action'] == 'seat') seat = data['seat'];
    return {
      'sessionId': call ? 'call' : 'live',
      'status': 'active',
      'count': 2,
      'seats': [
        if (!call) {'userId': 'peer', 'position': 1, 'muted': false},
        if (!call && seat != 0)
          {'userId': 'self', 'position': seat, 'muted': true},
      ],
      if (data['grant'] == true ||
          data['action'] == 'seat' ||
          data['action'] == 'accept')
        'grant': {
          'provider': 'mock',
          'channel': call ? 'call' : 'live',
          'userId': 'self',
          'scene': call ? 'call' : 'live',
          'role': call || seat > 0 ? 'speaker' : 'listener',
          'expiresAt': DateTime.now()
              .add(const Duration(minutes: 5))
              .toIso8601String(),
          'credentials': <String, dynamic>{},
        },
    };
  }
}

void main() {
  testWidgets('实时语音房上麦、小窗恢复、释放设备，前台接听和挂断', (t) async {
    expect(rtcEnabled, true);
    t.view.physicalSize = const Size(1080, 2340);
    t.view.devicePixelRatio = 2.75;
    t.view.padding = FakeViewPadding(top: 66);
    addTearDown(t.view.reset);
    final server = _Server();
    final engines = <MockRtcEngine>[];
    final voice = Voice(
      server,
      _Media(),
      factory: (_) {
        final engine = MockRtcEngine();
        engines.add(engine);
        return engine;
      },
    );
    addTearDown(voice.dispose);
    final layer = GlobalKey();
    final output = Directory('build/rtc-preview');
    await t.runAsync(() async {
      await output.create(recursive: true);
      final fonts = FontLoader('Roboto');
      final android = File('build/call-reference/NotoSansCJK-Regular.ttc');
      for (final file
          in android.existsSync()
              ? [android]
              : [
                  File('C:/Windows/Fonts/msyh.ttc'),
                  File('C:/Windows/Fonts/msyhbd.ttc'),
                ]) {
        if (await file.exists()) {
          final bytes = await file.readAsBytes();
          fonts.addFont(Future.value(ByteData.sublistView(bytes)));
        }
      }
      await fonts.load();
      final digits = File('build/call-reference/Roboto-Regular.ttf');
      await (FontLoader('BadgeDigits')..addFont(
            digits.existsSync()
                ? digits.readAsBytes().then(ByteData.sublistView)
                : rootBundle.load('assets/fonts/Roboto-Regular.ttf'),
          ))
          .load();
      await (FontLoader(
        'MaterialIcons',
      )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
    });
    Future<void> snap(String name) async {
      // Give the image codec real time to decode the bundled WebP assets.
      for (int frame = 0; frame < 2; frame++) {
        await t.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 350)),
        );
        await t.pump(const Duration(milliseconds: 100));
      }
      await t.runAsync(() async {
        final boundary =
            layer.currentContext!.findRenderObject() as RenderRepaintBoundary;
        final image = await boundary.toImage(pixelRatio: 2.75);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        await File('${output.path}/$name.png')
            .writeAsBytes(bytes!.buffer.asUint8List());
        image.dispose();
      });
    }

    await t.pumpWidget(
      RepaintBoundary(
        key: layer,
        child: ProviderScope(
          overrides: [
            localProvider.overrideWithValue(
              MemoryStore()..token = 'local-demo-only',
            ),
            voiceProvider.overrideWithValue(voice),
          ],
          child: const VoiceApp(),
        ),
      ),
    );
    Future<void> settle() async {
      for (int i = 0; i < 12; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
    }

    Future<void> tap(Finder finder) async {
      await t.tap(finder.last);
      await settle();
    }

    // Physical bounds from the APK XML rendered by the Android constraint solver.
    void bounds(Finder item, int x, int y, int w, int h) {
      final r = t.getRect(item);
      expect(
        [
          r.left,
          r.top,
          r.width,
          r.height,
        ].map((v) => (v * 2.75).round()).toList(),
        [x, y, w, h],
      );
    }

    await settle();
    await tap(find.text('房间'));
    await tap(find.text('云朵电台'));
    expect(engines.single.capturing, false);
    await tap(find.byKey(const Key('seat-3')));
    await tap(find.text('申请上麦'));
    expect(engines.single.capturing, false);
    await tap(find.byKey(const Key('麦克风')));
    expect(engines.single.capturing, true);
    await snap('room');
    await t.binding.handlePopRoute();
    await settle();
    await tap(find.text('最小化'));
    await tap(find.byTooltip('回到房间'));
    expect(server.joins, 1);
    await t.binding.handlePopRoute();
    await settle();
    await tap(find.text('最小化'));
    await tap(find.byTooltip('关闭小窗'));
    expect(find.byTooltip('关闭小窗'), findsNothing);
    expect(voice.current!.ended, true);
    expect(engines.single.capturing, false);
    expect(engines.single.disposed, 1);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await t.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await settle();
    final app = t.element(find.byType(VoiceApp)) as WidgetRef;
    final row = app
        .read(ledgerProvider.notifier)
        .add('order', '语音聊天', '南音 · 20币/分钟 × 5', status: '待服务');
    server.orderId = row.id;
    server.incoming = true;
    await t.pump(const Duration(seconds: 4));
    await settle();
    expect(find.text('南音'), findsOneWidget);
    expect(find.text('拒绝'), findsOneWidget);
    expect(find.text('接听'), findsOneWidget);
    await snap('incoming');
    bounds(find.byKey(const ValueKey('btn_answer')), 673, 1918, 171, 171);
    bounds(find.byKey(const ValueKey('btn_hang_up')), 236, 1918, 171, 171);
    await t.binding.handlePopRoute();
    await settle();
    expect(find.text('去接听'), findsOneWidget);
    await snap('reminder');
    await tap(find.byKey(const Key('call-restore')));
    expect(server.accepted, false);
    await tap(find.byKey(const Key('call-接听')));
    expect(engines.length, 2);
    engines.last.signals.add(RtcEvent.peerJoined);
    await settle();
    await snap('connected');
    bounds(find.byKey(const ValueKey('btn_hang_up')), 940, 85, 95, 95);
    for (final (key, x) in const [
      ('ic_calling_msg', 44),
      ('ic_calling_face', 168),
      ('ic_calling_gift', 292),
      ('ic_calling_game', 416),
      ('ic_mic_open', 692),
      ('ic_route_earphone', 816),
      ('ic_call_zoom_out', 940),
    ]) {
      bounds(find.byKey(ValueKey(key)), x, 2222, 96, 96);
    }
    t.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    await settle();
    await snap('connected-static');
    t.platformDispatcher.clearAccessibilityFeaturesTestValue();
    await settle();
    expect(find.text('听风的人'), findsOneWidget);
    expect(find.byKey(const Key('call-游戏')), findsOneWidget);
    for (final (name, content) in [
      ('消息', find.byKey(const Key('room-input'))),
      ('表情', find.byKey(const Key('room-input'))),
      ('游戏', find.text('选择游戏')),
      ('礼物', find.byType(RoomGiftPanel)),
    ]) {
      await tap(find.byKey(Key('call-$name')));
      expect(content, findsOneWidget);
      await t.binding.handlePopRoute();
      await settle();
      expect(content, findsNothing);
      expect(engines.last.disposed, 0);
    }
    await tap(find.byKey(const Key('call-免提')));
    expect(engines.last.speakerphone, true);
    await tap(find.byKey(const Key('call-缩小通话')));
    expect(engines.last.disposed, 0);
    await tap(find.byKey(const Key('call-restore')));
    expect(engines.length, 2);
    await tap(find.byKey(const Key('call-静音')));
    expect(engines.last.capturing, false);
    await tap(find.byKey(const Key('call-挂断')));
    expect(engines.last.disposed, 1);
    expect(server.incoming, false);
    await snap('result');
    expect(find.text('通话已结束'), findsOneWidget);
    await tap(find.text('提交'));
    await t.pump(const Duration(seconds: 5));
    await settle();
    callOrder(t.element(find.text('云朵电台').last), app, row);
    await settle();
    expect(find.text('取消通话'), findsOneWidget);
    await snap('outgoing');
    bounds(find.byKey(const ValueKey('btn_hang_up')), 455, 1918, 171, 171);
    await tap(find.byKey(const Key('call-取消通话')));
    server.slide = true;
    server.incoming = true;
    await t.pump(const Duration(seconds: 4));
    await settle();
    await snap('slide');
    final slider = find.byKey(const Key('call-slider'));
    bounds(slider, 128, 1648, 165, 165);
    await t.drag(slider, const Offset(90, 0));
    await settle();
    expect(server.accepted, false);
    await t.drag(slider, const Offset(245, 0));
    await settle();
    expect(server.accepted, true);
    await tap(find.byKey(const Key('call-挂断')));
    server.incoming = true;
    await t.pump(const Duration(seconds: 4));
    await settle();
    await t.binding.handlePopRoute();
    await settle();
    expect(find.text('去接听'), findsOneWidget);
    server.incoming = false;
    await voice.current!.close('对方已取消');
    await settle();
    expect(find.byKey(const Key('call-restore')), findsNothing);
    expect(voice.busy, false);
    await t.pumpWidget(const SizedBox());
  });
}
