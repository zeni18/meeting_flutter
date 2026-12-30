import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:metting_flutter/app/theme.dart';
import 'package:metting_flutter/features/account/menu_art.dart';
import 'package:metting_flutter/features/account/mine_page.dart';
import 'package:metting_flutter/features/operations/hub.dart';
import 'package:metting_flutter/features/operations/ledger.dart';
import 'package:metting_flutter/features/discovery/gift_stage.dart';
import 'package:metting_flutter/shared/providers.dart';

import 'widget_test.dart' show MemoryStore;

void main() {
  late ProviderContainer c;
  late Ledger a;
  Book book() => c.read(ledgerProvider);
  setUp(() {
    c = ProviderContainer(
      overrides: [
        localProvider.overrideWithValue(
          MemoryStore()..token = 'local-demo-only',
        ),
      ],
    );
    a = c.read(ledgerProvider.notifier);
  });
  tearDown(() => c.dispose());
  Future<void> openMine(WidgetTester t) async {
    t.view.physicalSize = const Size(360, 690);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    c.read(sessionProvider);
    await t.pump(const Duration(seconds: 1));
    await t.pumpWidget(
      UncontrolledProviderScope(
        container: c,
        child: MaterialApp(
          theme: voiceTheme,
          home: const Scaffold(body: MinePage()),
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(find.text('我的钱包'), findsOneWidget);
  }

  testWidgets('我的头像框可摘戴，等级开关和访客已读立即生效', (t) async {
    await openMine(t);
    String frame() => t.widget<MinePortrait>(find.byType(MinePortrait)).frame;
    expect(frame(), '皇冠头像框');
    final initial = book().coins;
    await t.tap(find.text('装扮商城'));
    await t.pumpAndSettle();
    await t.tap(find.text('皇冠头像框'));
    await t.pumpAndSettle();
    expect(book().activeDecoration, isEmpty);
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(frame(), isEmpty);
    await t.tap(find.text('装扮商城'));
    await t.pumpAndSettle();
    await t.tap(find.text('皇冠头像框'));
    await t.pumpAndSettle();
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(frame(), '皇冠头像框');
    expect(book().coins, initial);
    expect(book().rows, isEmpty);

    a.flag('实名认证', true);
    await t.pump();
    expect(find.byType(MineMedal), findsNWidgets(3));
    a.flag('隐藏豪气等级', true);
    a.flag('隐藏贵族等级', true);
    await t.pump();
    expect(find.byType(MineMedal), findsOneWidget);
    expect(t.widget<MineMedal>(find.byType(MineMedal)).label, '实名');

    await t.tap(find.text('+128'));
    await t.pumpAndSettle();
    expect(book().on('已读访客'), isTrue);
    expect(find.text('我的关系'), findsOneWidget);
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(find.text('+128'), findsNothing);
    await t.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('轮播自动翻页，按住暂停，可滑动和打开指南，编辑入口固定', (t) async {
    await openMine(t);
    final edit = find.byKey(const Key('mine-edit'));
    final editBounds = t.getRect(edit);
    final guide = find.byKey(const Key('mine-guides'));
    await t.drag(find.text('我的订单'), const Offset(0, -300));
    await t.pumpAndSettle();
    expect(t.getRect(edit), editBounds);
    expect(find.text('防骗指南').hitTestable(), findsOneWidget);
    final held = await t.startGesture(t.getCenter(guide));
    await t.pump(const Duration(seconds: 6));
    expect(find.text('防骗指南').hitTestable(), findsOneWidget);
    await held.cancel();
    await t.pump(const Duration(seconds: 5));
    await t.pumpAndSettle();
    expect(find.text('帮助&教程').hitTestable(), findsOneWidget);
    await t.drag(guide, const Offset(-275, 0));
    await t.pumpAndSettle();
    expect(find.text('违规管理条例').hitTestable(), findsOneWidget);
    await t.tap(find.text('违规管理条例'));
    await t.pumpAndSettle();
    expect(find.text('举报与申诉'), findsOneWidget);
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    await t.tap(edit);
    await t.pumpAndSettle();
    expect(find.text('编辑资料'), findsOneWidget);
    await t.pumpWidget(const SizedBox.shrink());
  });

  test('任务奖励、消费提醒、资料保存与恢复', () {
    expect(a.claimDaily('每日签到', 2, checkInDay: 18), isTrue);
    expect(book().vip, isTrue);
    expect(a.claimDaily('每日签到', 2, checkInDay: 18), isFalse);
    expect(a.claimDaily('发布1条动态', 2), isTrue);
    expect(a.claimDaily('发布1条动态', 2), isFalse);
    expect(book().coins, 2028);
    a.setValues({'相册': '1,3,7', '昵称': '小鹿', '打赏提醒': '100', '提醒方式': '系统通知'});
    expect(a.gift(99, '小花', '私聊'), isTrue);
    expect(book().value('系统提醒'), isEmpty);
    expect(a.gift(1, '小花', '语音房'), isTrue);
    expect(book().value('系统提醒'), contains('100'));
    expect(book().remind(1), isFalse);
    final restored = Book.decode(book().encode());
    expect(restored.coins, 1928);
    expect(restored.photos, [1, 3, 7]);
    expect(restored.value('昵称'), '小鹿');
  });
  testWidgets('1080 × 2340 原版设置分组、充值和支付按钮位置', (t) async {
    t.view.physicalSize = const Size(1080, 2340);
    t.view.devicePixelRatio = 2.75;
    t.view.padding = FakeViewPadding(top: 66);
    addTearDown(t.view.reset);
    c.read(sessionProvider);
    await t.pump(const Duration(seconds: 1));
    Future<void> show(String name) async {
      await t.pumpWidget(
        UncontrolledProviderScope(
          container: c,
          child: MaterialApp(
            key: ValueKey(name),
            theme: voiceTheme,
            home: CenterPage(name),
          ),
        ),
      );
      await t.pumpAndSettle();
    }

    await show('设置');
    for (final (label, y) in [
      ('账号安全', 332),
      ('消息通知', 503),
      ('隐私设置', 674),
      ('消费设置', 813),
      ('权限设置', 952),
      ('清除缓存', 1123),
      ('退出登录', 2037),
    ]) {
      expect(
        t.getCenter(find.text(label)).dy * 2.75,
        closeTo(y, 3),
        reason: label,
      );
    }
    await show('我的钱包');
    final first = t.getRect(find.byKey(const ValueKey('pack-0')));
    expect(first.top * 2.75, closeTo(483, 1));
    expect(first.left * 2.75, closeTo(46, 1));
    expect(first.height * 2.75, closeTo(276, 1));
    expect(t.getCenter(find.text('微信充值')).dy * 2.75, closeTo(1655, 4));
  });
  test('入驻条件、驳回冷却、技能审核和接单开关', () {
    expect(a.apply(), isFalse);
    a.flag('实名认证', true);
    a.flag('声音鉴定', true);
    expect(a.apply(), isTrue);
    expect(a.apply(), isFalse);
    final form = book().last('apply')!;
    expect(a.simulate(form, true), isTrue);
    expect(a.simulate(form, false), isFalse);
    expect(book().joined, isTrue);
    expect(book().availableForWork, isFalse);
    expect(a.certify('聊天', '示例介绍', 46), isTrue);
    expect(a.certify('聊天', '示例介绍', 46), isFalse);
    expect(a.simulate(book().last('skill')!, true), isTrue);
    a.flag('接单', true);
    expect(book().availableForWork, isTrue);
    a.flag('青少年模式', true);
    expect(book().availableForWork, isFalse);
    expect(Book.decode(book().encode()).skill!.amount, 46);
  });
  test('入驻失败后 15 天内不可重复提交', () {
    a.flag('实名认证', true);
    a.flag('声音鉴定', true);
    a.apply();
    a.simulate(book().last('apply')!, false);
    expect(book().cooldown, 15);
    expect(a.apply(), isFalse);
  });
  test('钱包、限额、冻结解冻、拒单及退款不重复入账', () {
    expect(c.read(directGifts).coins, 2026);
    expect(a.recharge(0, '支付宝'), isTrue);
    expect(c.read(directGifts).coins, 2242);
    expect(a.exchange(101), isFalse);
    expect(a.exchange(100), isTrue);
    expect(book().coins, 2332);
    expect(book().available, 1400);
    expect(a.withdraw(500, '银行卡'), isFalse);
    a.flag('实名认证', true);
    expect(a.withdraw(500, '银行卡'), isTrue);
    expect(book().available, 900);
    expect(book().frozen, 500);
    a.simulate(book().last('withdraw')!, false);
    expect(book().available, 1400);
    expect(book().frozen, 0);
    a.withdraw(100, '支付宝');
    a.simulate(book().last('withdraw')!, true);
    expect(book().available, 1300);
    expect(book().frozen, 0);
    a.setValues({'单次限额': '100', '单日限额': '120', '打赏提醒': '50'});
    expect(a.gift(150, '超限', '房间'), isFalse);
    expect(book().remind(60), isTrue);
    expect(a.gift(60, '小花', '主页'), isTrue);
    expect(a.gift(80, '皇冠', '房间'), isFalse);
    final pre = book().coins;
    final order = a.add(
      'order',
      '服务',
      '示例',
      amount: 200,
      unit: '金币',
      status: '待接单',
    );
    expect(book().reserved, 200);
    expect(a.transition(order, '已完成'), isFalse);
    expect(a.transition(order, '已拒绝'), isTrue);
    expect(book().coins, pre);
    expect(book().reserved, 0);
    a.add('order', '服务', '示例', amount: 250, unit: '金币', status: '待接单');
    for (final status in ['待服务', '服务中', '已完成', '申诉中']) {
      expect(a.transition(book().last('order')!, status), isTrue);
    }
    expect(book().coins, pre - 250);
    final appeal = book().last('order')!;
    expect(a.simulate(appeal, true), isTrue);
    expect(a.simulate(appeal, true), isFalse);
    expect(book().coins, pre);
    a.flag('青少年模式', true);
    expect(a.gift(1, '花', '私聊'), isFalse);
    expect(a.recharge(1, '微信'), isFalse);
  });
  test('接单后只有完成服务才发放钻石', () {
    final job = a.add(
      'income',
      '唱歌',
      '10 分钟',
      amount: 100,
      unit: '钻石',
      status: '待接单',
    );
    expect(a.transition(job, '待服务'), isTrue);
    expect(book().available, 1500);
    a.transition(book().last('income')!, '服务中');
    expect(book().available, 1500);
    a.transition(book().last('income')!, '已完成');
    expect(book().available, 1600);
    expect(a.transition(job, '已完成'), isFalse);
    expect(book().available, 1600);
  });
  testWidgets('小屏个人中心的所有入口均可渲染', (t) async {
    t.view.physicalSize = const Size(320, 640);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    c.read(sessionProvider);
    await t.pump(const Duration(seconds: 1));
    for (final name in [
      '我的钱包',
      '钻石',
      '设置',
      '隐私设置',
      '消费设置',
      '账号安全',
      '消息通知',
      '权限设置',
      '声音鉴定',
      '实名认证',
      '编辑资料',
      '陪伴师中心',
      '技能认证',
      '我的订单',
      '在线客服',
      '我的黑名单',
      '快捷回复',
      '会员中心',
      '贵族中心',
      '我的等级',
      '福利中心',
      '任务中心',
      '邀请好友',
      '我的花园',
      '装扮商城',
      '我的守护',
      '社交礼仪分',
      '仙盟对决',
      '亲密榜单',
      '青少年模式',
    ]) {
      await t.pumpWidget(
        UncontrolledProviderScope(
          container: c,
          child: MaterialApp(
            key: ValueKey(name),
            theme: voiceTheme,
            home: CenterPage(name),
          ),
        ),
      );
      await t.pump(const Duration(milliseconds: 300));
      expect(t.takeException(), isNull, reason: name);
    }
  });
  testWidgets('充值要求勾选协议并二次确认，取消不扣款', (t) async {
    t.view.physicalSize = const Size(393, 852);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      UncontrolledProviderScope(
        container: c,
        child: MaterialApp(theme: voiceTheme, home: const CenterPage('我的钱包')),
      ),
    );
    Future<void> tap(String label) async {
      await t.tap(find.text(label));
      await t.pumpAndSettle();
    }

    await tap('支付宝充值');
    expect(book().coins, 2026);
    await t.tap(find.byKey(const Key('recharge-agree')));
    await t.pumpAndSettle();
    await tap('支付宝充值');
    await tap('取消');
    expect(book().coins, 2026);
    await tap('支付宝充值');
    await tap('确认模拟充值');
    expect(book().coins, 2242);
    await tap('钻石');
    expect(find.text('确认兑换'), findsOneWidget);
    await t.enterText(find.byType(TextField), '100');
    await t.pumpAndSettle();
    await tap('确认兑换');
    await tap('确认');
    expect(book().available, 1400);
    expect(book().coins, 2332);
    await tap('背包');
    expect(find.byKey(const Key('wallet-balance')), findsOneWidget);
    expect(find.text('确认兑换'), findsNothing);
  });
  testWidgets('陪伴师提交须同意协议，审核通过后才可进入技能认证', (t) async {
    t.view.physicalSize = const Size(393, 852);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    c.read(sessionProvider);
    a.flag('实名认证', true);
    a.flag('声音鉴定', true);
    await t.pump(const Duration(seconds: 1));
    await t.pumpWidget(
      UncontrolledProviderScope(
        container: c,
        child: MaterialApp(theme: voiceTheme, home: const CenterPage('陪伴师中心')),
      ),
    );
    await t.pumpAndSettle();
    await t.tap(find.text('立即申请'));
    await t.pumpAndSettle();
    expect(book().last('apply'), isNull);
    await t.tap(find.byKey(const Key('onboard-agree')));
    await t.pumpAndSettle();
    await t.tap(find.text('立即申请'));
    await t.pumpAndSettle();
    expect(book().last('apply')!.status, '待审核');
    await t.ensureVisible(find.text('模拟通过'));
    await t.tap(find.text('模拟通过'));
    await t.pumpAndSettle();
    await t.tap(find.text('开启技能'));
    await t.pumpAndSettle();
    expect(find.text('选择技能'), findsOneWidget);
    expect(find.text('接单资费'), findsOneWidget);
  });
}
