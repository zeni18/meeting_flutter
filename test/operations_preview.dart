import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:metting_flutter/app/theme.dart';
import 'package:metting_flutter/features/operations/hub.dart';
import 'package:metting_flutter/features/operations/ledger.dart';
import 'package:metting_flutter/shared/providers.dart';

import 'widget_test.dart' show MemoryStore;

void main() {
  testWidgets('运营页面 1080 × 2340 对照图', (t) async {
    final output = Directory('build/operations-preview');
    t.view.physicalSize = const Size(1080, 2340);
    t.view.devicePixelRatio = 2.75;
    t.view.padding = FakeViewPadding(top: 66);
    addTearDown(t.view.reset);
    await t.runAsync(() async {
      await output.create(recursive: true);
      final loader = FontLoader('Roboto');
      final windows = Platform.environment['WINDIR'] ?? 'C:/Windows';
      for (final file in ['msyh.ttc', 'msyhbd.ttc']) {
        loader.addFont(
          File('$windows/Fonts/$file').readAsBytes().then(ByteData.sublistView),
        );
      }
      await loader.load();
      await (FontLoader(
        'MaterialIcons',
      )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
    });
    final container = ProviderContainer(
      overrides: [
        localProvider.overrideWithValue(
          MemoryStore()..token = 'local-demo-only',
        ),
      ],
    );
    addTearDown(container.dispose);
    container.read(sessionProvider);
    await t.pump(const Duration(seconds: 1));
    final ledger = container.read(ledgerProvider.notifier);
    ledger.flag('开启勿扰', true);
    ledger.flag('开启全服特效', false);
    ledger.flag('实名认证', true);
    ledger.flag('声音鉴定', true);
    ledger.add(
      'order',
      '王者荣耀',
      '小满 · 320币/局（15分钟） × 1',
      status: '已完成',
      unit: '金币',
      amount: 320,
    );
    for (final (file, page) in [
      ('config', '设置'),
      ('security', '账号安全'),
      ('wallet', '我的钱包'),
      ('payment', '我的钱包'),
      ('diamonds', '钻石'),
      ('bag', '背包'),
      ('privacy', '隐私设置'),
      ('notifications', '消息通知'),
      ('permissions', '权限设置'),
      ('spending', '消费设置'),
      ('center', '陪伴师中心'),
      ('orders', '我的订单'),
      ('tasks', '任务中心'),
      ('member', '会员中心'),
      ('edit', '编辑资料'),
    ]) {
      final key = GlobalKey();
      await t.pumpWidget(
        RepaintBoundary(
          key: key,
          child: UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              theme: voiceTheme,
              debugShowCheckedModeBanner: false,
              home: page == '背包' ? const WalletPage(tab: 2) : CenterPage(page),
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      if (file == 'payment') {
        await t.tap(find.byKey(const Key('recharge-agree')));
        await t.pumpAndSettle();
        await t.tap(find.text('微信充值'));
        await t.pumpAndSettle();
      }
      await t.runAsync(() async {
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await t.pump(const Duration(milliseconds: 300));
      await t.runAsync(() async {
        final layer =
            key.currentContext!.findRenderObject() as RenderRepaintBoundary;
        final img = await layer.toImage(pixelRatio: 2.75);
        final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
        await File('${output.path}/$file.png')
            .writeAsBytes(bytes!.buffer.asUint8List());
        img.dispose();
      });
    }
  });
}
