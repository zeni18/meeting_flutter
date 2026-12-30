import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:metting_flutter/app/app.dart';
import 'package:metting_flutter/shared/widgets.dart';
import 'package:metting_flutter/shared/providers.dart';
import 'package:metting_flutter/core/storage/local_store.dart';

class MemoryStore implements LocalStore {
  String? token, type;
  final terms = <String>[];
  @override
  Future<String?> readToken() async => token;
  @override
  Future<void> saveToken(String? v) async {
    token = v;
  }

  @override
  Future<String?> lastType() async => type;
  @override
  Future<void> saveType(String v) async {
    type = v;
  }

  @override
  Future<void> remember(String user, String s) async {
    terms.add(s);
  }

  @override
  Future<List<String>> recent(String user) async => terms;
  @override
  Future<void> close() async {}
}

void main() {
  testWidgets('语音房小屏上麦、公屏、送礼、最小化恢复和收藏', (t) async {
    t.view.physicalSize = const Size(320, 640);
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
    Future<void> settle() async {
      for (int i = 0; i < 12; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
    }

    Future<void> tap(Finder finder) async {
      await t.tap(finder.last);
      await settle();
    }

    Finder key(String label) => find.byKey(Key(label));
    await settle();
    await tap(find.text('房间'));
    await tap(find.text('云朵电台'));
    await tap(find.text('收藏'));
    expect(find.text('已收藏'), findsOneWidget);
    await tap(key('seat-3'));
    await tap(find.text('申请上麦'));
    expect(key('speaking-rings'), findsNothing);
    await tap(key('麦克风'));
    expect(key('speaking-rings'), findsOneWidget);
    await tap(key('麦克风'));
    expect(key('speaking-rings'), findsNothing);
    await tap(key('seat-3'));
    await tap(find.text('下麦'));
    expect(key('麦克风'), findsNothing);
    await tap(key('公屏发言'));
    await t.enterText(key('room-input'), '周末好');
    await tap(find.text('发送'));
    expect(find.textContaining('周末好', findRichText: true), findsOneWidget);
    await tap(key('礼物'));
    await tap(key('gift-0'));
    await tap(find.text('赠送'));
    expect(
      find.textContaining('送给小满 圣诞福袋 ×1', findRichText: true),
      findsOneWidget,
    );
    expect(key('gift-hero-0'), findsOneWidget);
    await tap(key('礼物'));
    await tap(find.text('全麦'));
    await tap(key('gift-2'));
    await tap(find.text('赠送'));
    expect(find.textContaining('模拟金币不足', findRichText: true), findsOneWidget);
    await tap(key('gift-0'));
    await tap(find.text('赠送'));
    expect(find.textContaining('送给全麦', findRichText: true), findsOneWidget);
    await tap(key('seat-0'));
    expect(find.text('心意墙  '), findsOneWidget);
    await tap(find.text('取消'));
    await t.binding.handlePopRoute();
    await settle();
    await tap(find.text('最小化'));
    await tap(find.byTooltip('回到房间'));
    expect(find.textContaining('周末好', findRichText: true), findsOneWidget);
    await tap(key('room-menu'));
    await tap(find.text('退出房间'));
    await tap(find.text('退出房间'));
    await tap(find.text('收藏'));
    expect(find.text('云朵电台'), findsOneWidget);
    expect(find.byTooltip('回到房间'), findsNothing);
  });

  testWidgets('密码页只演示本地账号，勾选后可进入首页', (t) async {
    t.view.physicalSize = const Size(360, 740);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final store = MemoryStore();
    await t.pumpWidget(
      ProviderScope(
        overrides: [localProvider.overrideWithValue(store)],
        child: const VoiceApp(),
      ),
    );
    Future<void> settle() async {
      for (var i = 0; i < 12; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
    }

    Future<void> tap(String text) async {
      await t.tap(find.text(text).last);
      await settle();
    }

    await settle();
    await tap('账号密码登录');
    expect(
      t.widget<TextField>(find.byKey(const Key('phone'))).readOnly,
      isTrue,
    );
    expect(find.text('请输入密码'), findsOneWidget);
    await tap('请输入密码');
    await t.tap(find.byTooltip('显示示例密码'));
    await settle();
    expect(find.text('DEMO-ONLY'), findsOneWidget);
    await tap('登 录');
    expect(store.token, isNull);
    await t.tap(find.byKey(const Key('agreement')));
    await settle();
    await tap('登 录');
    expect(store.token, isNotNull);
    expect(find.text('精选'), findsOneWidget);
  });

  testWidgets('皇冠位于头像上方，照片与金圈同心并压在描边下', (t) async {
    for (final diameter in [86.0, 79.0]) {
      await t.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Center(child: CrownedPortrait(2, diameter: diameter)),
        ),
      );
      final frame = t.getRect(
        find.image(const AssetImage('assets/ui/biz_ic_rank_avatar_1.webp')),
      );
      final photo = t.getRect(find.byType(Portrait));
      final ring = Rect.fromLTWH(
        frame.left,
        frame.bottom - diameter,
        diameter,
        diameter,
      );
      expect(frame.size, Size(diameter, diameter * 1.25));
      expect((photo.center - ring.center).distance, lessThan(.01));
      expect(photo.width, photo.height);
      expect(photo.width, inExclusiveRange(diameter * 224 / 240, diameter));
    }
  });

  testWidgets('本地会话恢复与失效后重新登录', (t) async {
    final store = MemoryStore()..token = 'local-demo-only';
    Future<void> start() async {
      await t.pumpWidget(
        ProviderScope(
          key: UniqueKey(),
          overrides: [localProvider.overrideWithValue(store)],
          child: const VoiceApp(),
        ),
      );
      for (var i = 0; i < 12; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
    }

    await start();
    expect(find.text('精选'), findsOneWidget);
    store.token = 'expired';
    await start();
    expect(store.token, isNull);
    expect(find.text('手机号验证码登录'), findsOneWidget);
  });
  testWidgets('相册翻页、消息已读、发布动态和个人菜单', (t) async {
    t.view.physicalSize = const Size(360, 800);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    final store = MemoryStore()..token = 'local-demo-only';
    await t.pumpWidget(
      ProviderScope(
        overrides: [localProvider.overrideWithValue(store)],
        child: const VoiceApp(),
      ),
    );
    Future<void> waitForUi() async {
      for (var i = 0; i < 12; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
    }

    Future<void> tap(String title) async {
      await t.tap(find.text(title).last);
      await waitForUi();
    }

    Future<void> back() async {
      await t.binding.handlePopRoute();
      await waitForUi();
    }

    await waitForUi();
    await t.tap(find.bySemanticsLabel('查看照片 1').first);
    await waitForUi();
    expect(find.text('1 / 4'), findsOneWidget);
    await t.drag(find.byType(PageView).last, const Offset(-320, 0));
    await waitForUi();
    expect(find.text('2 / 4'), findsOneWidget);
    await back();
    await tap('南音');
    final cover = find.byKey(const Key('profile-cover'));
    expect(t.getSize(cover).height, closeTo(360 * 320 / 375, .01));
    expect(find.text('关于她').hitTestable(), findsOneWidget);
    expect(find.text('个性签名').hitTestable(), findsOneWidget);
    await t.drag(cover, const Offset(-310, 0));
    await waitForUi();
    await t.tapAt(const Offset(140, 105));
    await waitForUi();
    expect(find.text('2 / 5'), findsOneWidget);
    await back();
    await t.tap(find.byTooltip('更多'));
    await waitForUi();
    await tap('查看相册');
    await waitForUi();
    expect(find.text('1 / 4'), findsOneWidget);
    await back();
    expect(find.text('亲友'), findsOneWidget);
    expect(find.text('收到的礼物'), findsOneWidget);
    expect(find.text('相册'), findsNothing);
    await tap('已关注');
    expect(find.text('关注'), findsOneWidget);
    await tap('关注');
    await tap('欣赏');
    expect(find.text('已欣赏'), findsOneWidget);
    await back();
    await tap('消息');
    await t.tap(find.byTooltip('关闭通知提示'));
    await waitForUi();
    Finder unread(String value) => find.descendant(
      of: find.byKey(const ValueKey('unread/message')),
      matching: find.text(value),
    );
    expect(unread('46'), findsOneWidget);
    await tap('小满');
    expect(find.text('今天想听什么歌？'), findsOneWidget);
    expect(find.text('今晚有空吗？'), findsOneWidget);
    await back();
    expect(unread('45'), findsOneWidget);
    await tap('晚星');
    expect(find.text('灵感回复推荐'), findsOneWidget);
    await tap('早上好呀，朋友！');
    expect(find.text('灵感回复推荐'), findsNothing);
    await back();
    expect(unread('44'), findsOneWidget);
    expect(find.text('早上好呀，朋友！'), findsOneWidget);
    expect(
      t.getTopLeft(find.text('晚星')).dy,
      lessThan(t.getTopLeft(find.text('小满')).dy),
    );
    await tap('联系人');
    expect(find.text('系统通知'), findsNothing);
    await tap('广场');
    await tap('发布');
    await t.enterText(find.byType(TextField), '这是一条本地动态');
    await tap('发布');
    expect(find.textContaining('这是一条本地动态', findRichText: true), findsWidgets);
    await tap('我的');
    await tap('我的动态');
    expect(find.text('这是一条本地动态'), findsOneWidget);
    await back();
    await tap('我的房间');
    expect(find.text('热门'), findsNothing);
    await back();
    await t.tap(find.byKey(const Key('mine-profile')));
    await waitForUi();
    expect(find.text('听风的人'), findsOneWidget);
    expect(find.text('欣赏'), findsNothing);
  });
  testWidgets('四位验证码：未同意、错误重试、返回、倒计时、重发和粘贴', (t) async {
    t.view.physicalSize = const Size(360, 740);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    final store = MemoryStore();
    await t.pumpWidget(
      ProviderScope(
        overrides: [localProvider.overrideWithValue(store)],
        child: const VoiceApp(),
      ),
    );
    Future<void> settle() async {
      for (var i = 0; i < 10; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
    }

    Future<void> tap(String text) async {
      await t.tap(find.text(text));
      await settle();
    }

    await settle();
    await tap('手机号验证码登录');
    await t.tap(find.byKey(const Key('phone')));
    await t.pump();
    await tap('获取验证码');
    expect(find.text('输入验证码'), findsNothing);
    await t.tap(find.byKey(const Key('agreement')));
    await settle();
    await tap('获取验证码');
    final field = find.byKey(const Key('sms-code'));
    expect(field, findsOneWidget);
    expect(find.text('登录'), findsNothing);
    final slots = [
      for (int i = 0; i < 4; i++) t.getRect(find.byKey(ValueKey('digit-$i'))),
    ];
    expect(slots.first.left, 38);
    expect(slots.last.right, 322);
    for (int i = 1; i < 4; i++) {
      expect(slots[i].left - slots[i - 1].right, 32);
    }
    await t.enterText(field, '0000');
    await settle();
    expect(store.token, isNull);
    expect(t.widget<TextField>(field).controller!.text, isEmpty);
    await t.binding.handlePopRoute();
    await settle();
    await tap('继续输入验证码');
    await t.pump(const Duration(seconds: 61));
    await tap('重新获取验证码');
    expect(find.textContaining('后重新获取'), findsOneWidget);
    await t.enterText(field, '12x3');
    await settle();
    expect(t.widget<TextField>(field).controller!.text, '123');
    expect(store.token, isNull);
    await t.enterText(field, '12 34');
    await settle();
    expect(store.token, isNotNull);
  });

  testWidgets('登录、搜索、私聊、会话列表、匹配与登出', (t) async {
    t.view.physicalSize = const Size(375, 812);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    final store = MemoryStore();
    await t.pumpWidget(
      ProviderScope(
        overrides: [localProvider.overrideWithValue(store)],
        child: const VoiceApp(),
      ),
    );
    Future<void> settle() async {
      for (var i = 0; i < 12; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
    }

    Future<void> tap(String label) async {
      await t.tap(find.text(label).last);
      await settle();
    }

    await settle();
    await tap('手机号验证码登录');
    await t.tap(find.byKey(const Key('phone')));
    await t.pump();
    await t.tap(find.byKey(const Key('agreement')));
    await settle();
    await tap('获取验证码');
    expect(find.text('输入验证码'), findsOneWidget);
    await tap('本地演示 · 填入 1234');
    expect(store.token, isNotNull);
    expect(find.text('小满'), findsOneWidget);
    await tap('房间');
    expect(find.text('云朵电台'), findsOneWidget);
    await tap('游戏');
    expect(find.text('云朵电台'), findsNothing);
    await tap('陪伴');
    await tap('筛选');
    await tap('26-30岁');
    await tap('确定');
    expect(find.text('晚星'), findsNothing);
    await tap('用户ID/昵称/房间ID');
    await t.enterText(find.byType(TextField), '小满');
    await t.testTextInput.receiveAction(TextInputAction.search);
    await settle();
    expect(store.terms, ['小满']);
    await tap('小满');
    await tap('聊天');
    await tap('添加快捷回复');
    await tap('添加快捷文字');
    await t.enterText(find.byType(TextFormField), '聊点什么');
    await tap('确定');
    await t.binding.handlePopRoute();
    await settle();
    await tap('聊点什么');
    final draft = t.widget<TextField>(find.byType(TextField)).controller!;
    expect(draft.text, '聊点什么');
    Future<void> control(String key) async {
      await t.tap(find.byKey(Key(key)));
      await settle();
    }

    await control('chat-face');
    await control('face-0');
    expect(draft.text, '聊点什么😁');
    await control('chat-delete');
    expect(draft.text, '聊点什么');
    await t.binding.handlePopRoute();
    await settle();
    await control('chat-voice');
    expect(find.text('按住说话'), findsOneWidget);
    await control('chat-keyboard');
    expect(draft.text, '聊点什么');
    await t.enterText(find.byType(TextField), '晚上好');
    await t.pump();
    await t.tap(find.byKey(const Key('chat-send')));
    await settle();
    expect(find.text('晚上好'), findsOneWidget);
    await t.binding.handlePopRoute();
    await settle();
    await t.binding.handlePopRoute();
    await settle();
    await tap('取消');
    await tap('消息');
    await t.tap(find.byTooltip('关闭通知提示'));
    await settle();
    expect(find.text('晚上好'), findsOneWidget);
    await tap('广场');
    expect(find.text('推荐'), findsOneWidget);
    await tap('关注');
    expect(find.text('南音'), findsOneWidget);
    await tap('陪伴');
    await tap('滴个陪伴');
    await tap('听歌');
    await tap('立即滴个陪伴');
    await tap('取消匹配');
    await tap('立即滴个陪伴');
    await settle();
    await settle();
    expect(find.text('为你找到 2 位陪伴者'), findsOneWidget);
    await t.binding.handlePopRoute();
    await settle();
    await tap('我的');
    await tap('设置');
    await tap('退出登录');
    expect(store.token, isNull);
    expect(find.text('手机号验证码登录'), findsOneWidget);
  });
}
