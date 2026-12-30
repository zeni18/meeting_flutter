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
import 'package:metting_flutter/shared/social.dart' show unreadProvider;
import 'package:metting_flutter/features/chat/media_device.dart';
import 'package:metting_flutter/features/operations/ledger.dart';

import 'fake_media.dart';
import 'widget_test.dart' show MemoryStore;

void main() {
  testWidgets('核对我的页面实际渲染布局', (t) async {
    expect(useMock, isTrue, reason: '界面预览只能使用本地 Mock 数据');
    final output = Directory('build/operations-preview');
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
        'BadgeDigits',
      )..addFont(rootBundle.load('assets/fonts/Roboto-Regular.ttf'))).load();
      await (FontLoader(
        'MaterialIcons',
      )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
    });
    final key = GlobalKey();
    final media = TestMediaDevice();
    await t.pumpWidget(
      RepaintBoundary(
        key: key,
        child: ProviderScope(
          overrides: [
            localProvider.overrideWithValue(
              MemoryStore()..token = 'local-demo-only',
            ),
            mediaDeviceProvider.overrideWithValue(media),
          ],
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
        img.dispose();
      });
    }

    for (int i = 0; i < 16; i++) {
      await t.pump(const Duration(milliseconds: 150));
    }
    final container = ProviderScope.containerOf(
      t.element(find.byType(VoiceApp)),
      listen: false,
    );
    container.read(ledgerProvider.notifier).flag('实名认证', true);
    container.read(unreadProvider.notifier).read('square');
    await t.tap(find.text('我的').last);
    void measure(double offset) {
      Rect pixels(Finder finder) => MatrixUtils.transformRect(
        Matrix4.diagonal3Values(2.75, 2.75, 1),
        t.getRect(finder),
      );
      for (final (key, y, height) in const [
        ('mine-group-0', 483, 504),
        ('mine-group-1', 1021, 743),
        ('mine-group-2', 1798, 265),
        ('mine-guides', 2103, 216),
      ]) {
        final rect = pixels(find.byKey(Key(key)));
        expect(rect.left, closeTo(46, .01), reason: key);
        expect(rect.top, closeTo(y - offset, .01), reason: key);
        expect(rect.width, closeTo(988, .01), reason: key);
        expect(rect.height, closeTo(height, .01), reason: key);
      }
      expect(
        pixels(find.byKey(const Key('mine-edit'))).center.dy,
        closeTo(138, 0.1),
      );
    }

    await capture('mine');
    measure(0);
    await t.drag(find.text('我的订单'), const Offset(0, -225));
    await capture('mine-bottom');
    measure(146);
    expect(find.text('防骗指南').hitTestable(), findsOneWidget);
    for (final (name, title) in const [
      ('mine-help', '帮助&教程'),
      ('mine-rules', '违规管理条例'),
    ]) {
      await t.drag(find.byKey(const Key('mine-guides')), const Offset(-306, 0));
      await capture(name);
      expect(find.text(title).hitTestable(), findsOneWidget);
      measure(146);
    }
    await t.pumpWidget(const SizedBox.shrink());
  });
}
