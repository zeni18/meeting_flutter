import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:metting_flutter/app/app.dart';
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
    expect(find.text('登录'), findsOneWidget);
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
    await tap('获取验证码');
    await tap('登录');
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
    await tap('发消息');
    await t.enterText(find.byType(TextField), '晚上好');
    await tap('发送');
    expect(find.text('晚上好'), findsOneWidget);
    await t.binding.handlePopRoute();
    await settle();
    await t.binding.handlePopRoute();
    await settle();
    await tap('取消');
    await tap('消息');
    expect(find.text('晚上好'), findsOneWidget);
    await tap('广场');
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
    await tap('退出登录');
    expect(store.token, isNull);
    expect(find.text('登录'), findsOneWidget);
  });
}
