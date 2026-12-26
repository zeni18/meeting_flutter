import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:metting_flutter/app/app.dart';
import 'package:metting_flutter/shared/providers.dart';
import 'package:svga_next/svga_next.dart';

import 'widget_test.dart' show MemoryStore;

void main() {
  testWidgets('capture gift effects in the mock room', (t) async {
    t.view.physicalSize = const Size(750, 1500);
    t.view.devicePixelRatio = 2;
    t.view.padding = FakeViewPadding(top: 40);
    addTearDown(t.view.reset);
    final dest = Directory('build/gift-check/frames');
    await t.runAsync(() async {
      await dest.create(recursive: true);
      final font = FontLoader('Roboto');
      for (final weight in ['msyh.ttc', 'msyhbd.ttc']) {
        font.addFont(
          File('C:/Windows/Fonts/$weight')
              .readAsBytes()
              .then(ByteData.sublistView),
        );
      }
      await font.load();
      await (FontLoader(
        'BadgeDigits',
      )..addFont(rootBundle.load('assets/fonts/Roboto-Regular.ttf'))).load();
      await (FontLoader(
        'MaterialIcons',
      )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
      for (final i in [8, 9, 10, 15]) {
        await SvgaLoader.preload(SvgaSource.asset('assets/gifts/$i.svga'));
      }
    });
    final root = GlobalKey();
    await t.pumpWidget(
      RepaintBoundary(
        key: root,
        child: ProviderScope(
          overrides: [
            localProvider.overrideWithValue(
              MemoryStore()..token = 'local-demo-only',
            ),
          ],
          child: const VoiceApp(),
        ),
      ),
    );
    await t.pumpAndSettle();
    Future<void> press(Finder finder) async {
      await t.tap(finder.last);
      await t.pump();
      await t.pump(const Duration(milliseconds: 360));
      await t.pump();
    }

    Finder key(String n) => find.byKey(Key(n));
    await press(find.text('房间'));
    await t.pumpAndSettle();
    await press(find.text('云朵电台'));
    await t.pumpAndSettle();
    await press(key('礼物'));
    await press(find.text('全麦'));
    await press(find.text('经典'));
    await press(key('gift-8'));
    await t.runAsync(
      () async => Future<void>.delayed(const Duration(milliseconds: 450)),
    );
    await t.pump();
    Future<void> capture(String name) async {
      final layer =
          root.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      await t.runAsync(() async {
        final image = await layer.toImage(pixelRatio: 1.2);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        await File('${dest.path}/$name.png')
            .writeAsBytes(bytes!.buffer.asUint8List());
        image.dispose();
      });
    }

    await t.tap(find.text('赠送'));
    await t.pump();
    for (var i = 0; i < 57; i++) {
      await t.pump(const Duration(milliseconds: 60));
      if (i == 16) await t.tap(key('gift-repeat'));
      await capture('rose-$i');
    }
    await t.pump(const Duration(seconds: 1));
    await press(key('礼物'));
    await press(find.text('经典'));
    await press(key('gift-9'));
    await press(find.text('赠送'));
    await t.pump(const Duration(milliseconds: 1050));
    await capture('heart');
    await t.pump(const Duration(seconds: 3));
    await t.longPress(key('礼物'));
    await t.pump();
    for (final name in ['rose', 'crown', 'meteor']) {
      await t.pump(const Duration(milliseconds: 1170));
      await capture(name);
      await t.pump(const Duration(milliseconds: 1740));
    }
  });
}
