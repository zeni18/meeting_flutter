import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:metting_flutter/app/app.dart';
import 'package:metting_flutter/shared/providers.dart';
import 'package:metting_flutter/shared/social.dart';

import 'widget_test.dart' show MemoryStore;

void main() {
  Future<void> launch(WidgetTester t) async {
    t.view.physicalSize = const Size(375, 812);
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
    await t.tap(find.text('消息'));
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('关闭通知提示'));
    await t.pumpAndSettle();
  }

  testWidgets('会话按条数累计未读，阅读和清除操作保留广场角标', (t) async {
    await launch(t);
    Finder badge(String key, String label) => find.descendant(
      of: find.byKey(ValueKey(key)),
      matching: find.text(label),
    );
    expect(badge('inbox-system', '40'), findsOneWidget);
    expect(badge('inbox-u4', '2'), findsOneWidget);
    expect(badge('unread/message', '46'), findsOneWidget);
    await t.pressLabel('可可');
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(badge('inbox-u4', '2'), findsNothing);
    expect(badge('unread/message', '44'), findsOneWidget);
    await t.pressLabel('系统通知');
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(badge('unread/message', '4'), findsOneWidget);
    await t.openMenu('消息管理');
    await t.pressLabel('清除未读');
    await t.pressLabel('确定');
    expect(find.byKey(const ValueKey('unread/message')), findsNothing);
    expect(badge('unread/square', '1'), findsOneWidget);
  });

  testWidgets('未读为零不占空间，超过两位显示 99+ 并保留完整语义', (t) async {
    await t.pumpWidget(const MaterialApp(home: Center(child: CountBadge(0))));
    expect(t.getSize(find.byType(CountBadge)), Size.zero);
    await t.pumpWidget(const MaterialApp(home: Center(child: CountBadge(108))));
    expect(find.text('99+'), findsOneWidget);
    expect(find.bySemanticsLabel('108 条未读'), findsOneWidget);
  });

  testWidgets('批量删除二次确认可取消，置顶后可恢复排序', (t) async {
    await launch(t);
    double top(String name) => t.getTopLeft(find.text(name)).dy;
    final before = top('晚星');
    await t.longPress(find.text('晚星'));
    await t.pumpAndSettle();
    await t.pressLabel('置顶');
    expect(top('晚星'), lessThan(before));
    await t.longPress(find.text('晚星'));
    await t.pumpAndSettle();
    await t.pressLabel('取消置顶');
    expect(top('晚星'), before);
    await t.openMenu('消息管理');
    await t.pressLabel('批量删除');
    await t.pressLabel('我知道了');
    await t.tap(find.byKey(const ValueKey('select-u1')));
    await t.pumpAndSettle();
    await t.pressLabel('删除(1)');
    expect(find.text('删除会话'), findsOneWidget);
    await t.pressLabel('取消');
    expect(find.text('删除(1)'), findsOneWidget);
    await t.pressLabel('取消');
    expect(find.text('删除(1)'), findsNothing);
    await t.pressLabel('小满');
    expect(find.text('今晚有空吗？'), findsOneWidget);
  });

  testWidgets('备注回显到列表，拉黑和解禁切换输入栏', (t) async {
    await launch(t);
    await t.pressLabel('晚星');
    await t.openMenu('聊天菜单');
    await t.pressLabel('备注');
    await t.enterText(find.byType(TextFormField).first, '测试备注');
    await t.pressLabel('确认');
    expect(find.text('测试备注'), findsOneWidget);
    await t.openMenu('聊天菜单');
    await t.pressLabel('拉黑');
    await t.pressLabel('拉黑');
    expect(find.byKey(const Key('chat-voice')), findsNothing);
    await t.pressLabel('已拉黑，点击管理');
    await t.pressLabel('解除拉黑');
    await t.pressLabel('解除拉黑');
    expect(find.byKey(const Key('chat-voice')), findsOneWidget);
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(find.text('测试备注'), findsOneWidget);
  });

  testWidgets('气泡长按删除须确认，保留同一会话的其他消息', (t) async {
    await launch(t);
    await t.pressLabel('小满');
    const body = '今晚有空吗？';
    for (final action in ['取消', '删除']) {
      await t.longPress(find.text(body));
      await t.pumpAndSettle();
      await t.pressLabel('删除');
      expect(find.text('删除消息'), findsOneWidget);
      await t.pressLabel(action);
      // Allow both the Mock DELETE and the refreshed history request to finish.
      await t.pump(const Duration(milliseconds: 250));
      await t.pump(const Duration(milliseconds: 250));
      await t.pumpAndSettle();
      expect(find.text(body), action == '取消' ? findsOneWidget : findsNothing);
      expect(find.text('今天想听什么歌？'), findsOneWidget);
    }
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(find.text(body), findsNothing);
    expect(find.text('小满'), findsOneWidget);
  });
}

extension on WidgetTester {
  Future<void> pressLabel(String label) async {
    await tap(find.text(label).last);
    await pumpAndSettle();
  }

  Future<void> openMenu(String tooltip) async {
    await tap(find.byTooltip(tooltip));
    await pumpAndSettle();
  }
}
