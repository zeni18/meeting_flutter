import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:metting_flutter/app/app.dart';
import 'package:metting_flutter/features/discovery/gift_stage.dart';
import 'package:metting_flutter/features/discovery/room_gifts.dart';
import 'package:metting_flutter/shared/providers.dart';
import 'package:metting_flutter/shared/widgets.dart';
import 'package:svga_next/svga_next.dart';

import 'widget_test.dart' show MemoryStore;

Finder key(String name) => find.byKey(Key(name));

Future<ProviderContainer> launch(WidgetTester t, String path) async {
  t.view.physicalSize = const Size(360, 740);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(
    ProviderScope(
      overrides: [
        localProvider.overrideWithValue(
          MemoryStore()..token = 'local-demo-only',
        ),
      ],
      child: const VoiceApp(),
    ),
  );
  await t.pumpAndSettle();
  final container = ProviderScope.containerOf(
    t.element(find.byType(VoiceApp)),
    listen: false,
  );
  if (path == 'room') {
    await t.tap(find.text('房间'));
    await t.pumpAndSettle();
    await t.tap(find.text('云朵电台'));
  } else if (path != '/home') {
    container.read(routerProvider).push(path);
  }
  await t.pumpAndSettle();
  return container;
}

Future<void> tap(WidgetTester t, Finder finder) async {
  await t.tap(finder.last);
  await t.pump();
  await t.pump(const Duration(milliseconds: 350));
}

void main() {
  testWidgets('16 个独立 SVGA 都能解码并包含动画帧和位图', (t) async {
    final signatures = <int>{};
    expect(giftCatalog, hasLength(16));
    await t.runAsync(() async {
      for (int i = 0; i < giftCatalog.length; i++) {
        final bytes = await File('assets/gifts/$i.svga').readAsBytes();
        signatures.add(Object.hashAll(bytes));
        final movie = await SvgaLoader.load(SvgaSource.memory(bytes));
        try {
          expect(movie.frameCount, 72);
          expect(movie.sprites.length, greaterThan(20));
          expect(movie.imageFor('p0'), isNotNull);
          expect(movie.audios, isEmpty);
        } finally {
          movie.release();
        }
      }
    });
    expect(signatures, hasLength(16));
  });
  testWidgets('全麦从头像坐标收礼，连送累加并二次校验金币', (t) async {
    await launch(t, 'room');
    await tap(t, key('礼物'));
    await tap(t, find.text('全麦'));
    await tap(t, find.text('经典'));
    await tap(t, key('gift-10'));
    await tap(t, find.text('赠送'));
    expect(key('gift-hero-10'), findsOneWidget);
    expect(key('gift-headline'), findsOneWidget);
    final portraits = [
      for (var i = 0; i < 9; i++)
        ...find
            .descendant(of: key('seat-$i'), matching: find.byType(Portrait))
            .evaluate(),
    ];
    expect(portraits.length, greaterThanOrEqualTo(4));
    final times = 2026 ~/ (188 * portraits.length);
    for (int i = 1; i < times; i++) {
      await tap(t, key('gift-repeat'));
    }
    await tap(t, key('gift-repeat'));
    expect(find.text('模拟金币不足'), findsOneWidget);
    expect(t.widget<Text>(key('gift-combo-count')).data, '×$times');
    await t.pump(const Duration(milliseconds: 1960));
    for (final (i, portrait) in portraits.indexed) {
      final avatar = portrait.findRenderObject()! as RenderBox;
      final position = avatar.localToGlobal(avatar.size.center(Offset.zero));
      expect(
        (t.getCenter(key('gift-flight-$i')) - position).distance,
        lessThan(1),
      );
    }
    expect(key('gift-flight-${portraits.length}'), findsNothing);
    await t.pump(const Duration(seconds: 4));
    expect(key('gift-repeat'), findsNothing);
    expect(key('gift-headline'), findsNothing);
  });

  testWidgets('模拟多人送礼顺序播放，关闭飘屏不打断房间动画', (t) async {
    final container = await launch(t, 'room');
    await t.longPress(key('礼物'));
    await t.pump();
    expect(key('gift-hero-8'), findsOneWidget);
    expect(t.widget<Text>(key('gift-combo-count')).data, '×2');
    expect(key('gift-headline'), findsOneWidget);
    expect(key('gift-repeat'), findsNothing);
    container.read(giftBroadcasts.notifier).toggle();
    await t.pump();
    expect(key('gift-headline'), findsNothing);
    await t.pump(const Duration(seconds: 3));
    expect(key('gift-hero-10'), findsOneWidget);
    await t.pump(const Duration(seconds: 3));
    expect(key('gift-hero-15'), findsOneWidget);
    await t.pump(const Duration(seconds: 3));
    expect(key('gift-combo-count'), findsNothing);
    await tap(t, key('礼物'));
    expect(find.textContaining('2026', findRichText: true), findsOneWidget);
  });

  testWidgets('首页送花和用户动态共享余额及收礼计数', (t) async {
    final container = await launch(t, '/home');
    final flower = key('send-flower-u1');
    await t.ensureVisible(flower);
    await t.pumpAndSettle();
    await tap(t, flower);
    await tap(t, key('gift-0'));
    await tap(t, find.text('赠送'));
    expect(key('gift-hero-0'), findsOneWidget);
    expect(container.read(directGifts).coins, 1974);
    await t.pumpAndSettle();
    container.read(routerProvider).push('/user/u1');
    await t.pumpAndSettle();
    final gift = find.byTooltip('礼物').first;
    await t.scrollUntilVisible(
      gift,
      280,
      scrollable: find
          .descendant(
            of: key('profile-scroll'),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await t.pumpAndSettle();
    await tap(t, gift);
    await tap(t, key('gift-0'));
    await tap(t, find.text('赠送'));
    expect(key('gift-hero-0'), findsOneWidget);
    final wallet = container.read(directGifts);
    expect(wallet.coins, 1922);
    expect(wallet.received['u1'], 2);
    expect(wallet.posts['p0'], 1);
    expect(key('gift-headline'), findsNothing);
    await t.pumpAndSettle();
  });

  testWidgets('系统减少动态效果时显示静态回执并跳过飞行动画', (t) async {
    final dispatcher = t.binding.platformDispatcher;
    dispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(
      disableAnimations: true,
    );
    addTearDown(dispatcher.clearAccessibilityFeaturesTestValue);
    await launch(t, 'room');
    await tap(t, key('礼物'));
    await tap(t, key('gift-0'));
    await tap(t, find.text('赠送'));
    await t.pump(const Duration(milliseconds: 2100));
    expect(key('gift-hero-0'), findsOneWidget);
    expect(key('gift-flight-0'), findsNothing);
    await t.pump(const Duration(seconds: 1));
    expect(key('gift-hero-0'), findsNothing);
  });

  testWidgets('私聊以消息成功为准，连送扣款，私密礼物不飘屏', (t) async {
    final container = await launch(t, '/chat/u1');
    await tap(t, key('chat-gift'));
    await tap(t, find.text('经典'));
    await tap(t, key('gift-8'));
    await tap(t, find.text('赠送'));
    await t.pump(const Duration(milliseconds: 400));
    expect(key('gift-hero-8'), findsOneWidget);
    expect(key('gift-headline'), findsNothing);
    await tap(t, key('gift-repeat'));
    await t.pump(const Duration(milliseconds: 400));
    expect(t.widget<Text>(key('gift-combo-count')).data, '×2');
    expect(container.read(directGifts).coins, 2008);
    expect(container.read(directGifts).received['u1'], 2);
    expect(find.text('送出礼物「玫瑰」×1'), findsNWidgets(2));
    final peer = container.read(profileProvider('u1')).requireValue;
    expect(
      await container
          .read(directGifts.notifier)
          .send(peer, giftOrder(8, 1, 1), null, (_) async => false),
      isFalse,
    );
    expect(container.read(directGifts).coins, 2008);
    await t.pumpAndSettle();
    expect(key('gift-hero-8'), findsNothing);
  });
}
