import 'dart:io';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:metting_flutter/app/app.dart';
import 'package:metting_flutter/core/network/api.dart' show useMock;
import 'package:metting_flutter/shared/providers.dart';

import 'widget_test.dart' show MemoryStore;

// Measure painted glyphs, including the chevron, rather than the tap target.
// These rectangles use physical pixels from the two 1080x2340 login captures.
Future<void> checkLoginInk(ui.Image image, {required bool password}) async {
  final rgba = (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!;
  void check(String name, Rect region, Rect expected, int rgb) {
    var left = image.width, top = image.height, right = 0, bottom = 0;
    var solid = 0;
    for (int y = region.top.toInt(); y < region.bottom; y++) {
      for (int x = region.left.toInt(); x < region.right; x++) {
        final pixel = rgba.getUint32((y * image.width + x) * 4) >>> 8;
        if (pixel >> 16 <= 72) continue;
        if (pixel == rgb) solid++;
        if (x < left) left = x;
        if (x > right) right = x;
        if (y < top) top = y;
        if (y > bottom) bottom = y;
      }
    }
    expect(solid, greaterThan(100), reason: '$name foreground color');
    expect(left, closeTo(expected.left, 3), reason: '$name left');
    expect(top, closeTo(expected.top, 3), reason: '$name top');
    expect(right + 1, closeTo(expected.right, 3), reason: '$name right');
    expect(bottom + 1, closeTo(expected.bottom, 3), reason: '$name bottom');
  }

  final link = password
      ? const Rect.fromLTWH(110, 1063, 313, 38)
      : const Rect.fromLTWH(110, 878, 273, 38);
  check('切换登录方式', link.inflate(30), link, 0xee60f8);
  check(
    '阅读并同意',
    const Rect.fromLTRB(303, 2220, 493, 2320),
    const Rect.fromLTWH(321, 2254, 171, 33),
    0x7b788c,
  );
  check(
    '协议链接',
    const Rect.fromLTRB(493, 2220, 935, 2320),
    const Rect.fromLTWH(495, 2254, 381, 33),
    0xee60f8,
  );
}

void main() {
  testWidgets('capture verification flow', (t) async {
    expect(useMock, isTrue, reason: '界面预览只能使用本地 Mock 数据');
    final output = Directory('build/ui-preview');
    addTearDown(t.view.reset);
    t.view.physicalSize = const Size(1080, 2340);
    t.view.devicePixelRatio = 2.75;
    t.view.padding = FakeViewPadding(top: 66);
    await t.runAsync(() async {
      await output.create(recursive: true);
      const custom = String.fromEnvironment('PREVIEW_FONT');
      final windows = Platform.environment['WINDIR'] ?? 'C:/Windows';
      final fonts = custom.isNotEmpty
          ? [custom]
          : ['$windows/Fonts/msyh.ttc', '$windows/Fonts/msyhbd.ttc'];
      final loader = FontLoader('Roboto');
      for (final font in fonts) {
        if (!File(font).existsSync()) {
          throw StateError('请用 --dart-define=PREVIEW_FONT=文件路径 指定中文字体');
        }
        loader.addFont(File(font).readAsBytes().then(ByteData.sublistView));
      }
      await loader.load();
      await (FontLoader(
        'MaterialIcons',
      )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
    });
    final key = GlobalKey();
    await t.pumpWidget(
      RepaintBoundary(
        key: key,
        child: ProviderScope(
          overrides: [localProvider.overrideWithValue(MemoryStore())],
          child: const VoiceApp(),
        ),
      ),
    );
    Future<void> capture(String name) async {
      for (int i = 0; i < 14; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
      await t.runAsync(() async {
        await Future<void>.delayed(const Duration(milliseconds: 500));
      });
      await t.pump(const Duration(milliseconds: 250));
      await t.runAsync(() async {
        final layer =
            key.currentContext!.findRenderObject() as RenderRepaintBoundary;
        final img = await layer.toImage(pixelRatio: 2.75);
        final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
        await File('${output.path}/$name.png')
            .writeAsBytes(bytes!.buffer.asUint8List());
        try {
          if (name == 'password' || name == 'phone') {
            await checkLoginInk(img, password: name == 'password');
          }
        } finally {
          img.dispose();
        }
      });
    }

    Future<void> tap(String name) async {
      await t.tap(find.text(name).last);
      for (int i = 0; i < 10; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
    }

    await capture('guide');
    await tap('账号密码登录');
    await capture('password');
    await tap('手机验证码登录');
    await capture('phone');
    await t.tap(find.byKey(const Key('phone')));
    await t.pump();
    await t.tap(find.byKey(const Key('agreement')));
    await t.pump();
    await tap('获取验证码');
    await capture('otp');
    await t.enterText(find.byKey(const Key('sms-code')), '123');
    await capture('digits');
    t.view.physicalSize = const Size(880, 1760);
    t.view.viewInsets = FakeViewPadding(bottom: 660);
    await capture('otp-small');
    t.view.resetViewInsets();
    t.view.physicalSize = const Size(1080, 2340);
    await t.pump();
    await tap('本地演示 · 填入 1234');
    await tap('房间');
    await tap('云朵电台');
    await capture('live');
    final audience = t.getRect(find.byKey(const Key('audience-strip')));
    expect(audience.top * 2.75, closeTo(1109, 4));
    expect(audience.height * 2.75, closeTo(115, 3));
    expect(
      t.getCenter(find.byKey(const Key('room-menu'))).dx * 2.75,
      closeTo(1008, 4),
    );
    expect(find.text('豪气初显'), findsWidgets);
    for (final (seat, x, y) in [(0, 540, 323), (1, 135, 618), (8, 945, 914)]) {
      final bounds = t.getRect(find.byKey(Key('seat-$seat')));
      expect(bounds.center.dx * 2.75, closeTo(x, 3));
      expect(bounds.top * 2.75 + 35 * 2.88, closeTo(y, 5));
    }
    expect(
      t.getCenter(find.byKey(const Key('礼物'))).dy * 2.75,
      closeTo(2250, 6),
    );
    await t.tap(find.byKey(const Key('礼物')));
    await capture('live-gifts');
    expect(t.getCenter(find.text('全麦')).dy * 2.75, closeTo(1251, 6));
    expect(t.getCenter(find.text('赠送')).dy * 2.75, closeTo(2248, 5));
    expect(find.text('福袋'), findsOneWidget);
    await t.tapAt(const Offset(20, 150));
    await t.pumpAndSettle();
    await t.tap(find.text('19人\n围观'));
    await capture('live-members');
    await t.tapAt(const Offset(20, 60));
    await t.pumpAndSettle();
    t.view.physicalSize = const Size(880, 1760);
    await capture('live-small');
    t.view.physicalSize = const Size(1080, 2340);
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('room-menu')));
    await capture('live-menu');
    await tap('退出房间');
    await capture('live-exit');
    await tap('退出房间');
    await tap('陪伴');
    await tap('南音');
    expect(find.text('关于她').hitTestable(), findsOneWidget);
    await capture('profile');
    // Original LDPlayer bounds for a one-line bio, one row of tags, no medals.
    // The skill container includes its top margin, so measure its visible part.
    for (final (key, top, bottom) in [
      ('about-card', 903, 1226),
      ('skills-card', 1255, 1399),
      ('profile-counters', 1428, 1563),
    ]) {
      final bounds = t.getRect(find.byKey(Key(key)));
      final y = bounds.top * 2.75 + (key == 'skills-card' ? 28.8 : 0);
      expect(y, closeTo(top, 3), reason: '$key top');
      expect(bounds.bottom * 2.75, closeTo(bottom, 3), reason: '$key bottom');
    }
    expect(t.getCenter(find.text('欣赏')).dy * 2.75, closeTo(2225.5, 2));
    expect(
      t.getRect(find.byKey(const Key('relatives-card'))).bottom * 2.75,
      closeTo(1903, 4),
    );
    t.view.physicalSize = const Size(880, 1760);
    await capture('profile-small');
    expect(find.text('个性签名').hitTestable(), findsOneWidget);
    t.view.physicalSize = const Size(1080, 2340);
    await t.pump();
    await t.pumpAndSettle();
    // Stop when the heading pins so the first post is still completely visible.
    final scroll = t
        .state<ScrollableState>(
          find
              .descendant(
                of: find.byKey(const Key('profile-scroll')),
                matching: find.byType(Scrollable),
              )
              .first,
        )
        .position;
    scroll.jumpTo(scroll.pixels + t.getCenter(find.text('动态')).dy - 277 / 2.75);
    await capture('details');
    expect(t.getCenter(find.text('动态')).dy * 2.75, closeTo(278, 5));
    expect(find.text('南音').hitTestable(), findsOneWidget);
    expect(
      find.textContaining('来听歌吧', findRichText: true).hitTestable(),
      findsWidgets,
    );
    await t.tap(find.byTooltip('更多'));
    await t.pumpAndSettle();
    await tap('查看相册');
    await capture('album');
  });
}
