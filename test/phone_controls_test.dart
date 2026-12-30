import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/gestures.dart' show PointerScrollEvent;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:metting_flutter/app/app.dart';
import 'package:metting_flutter/features/chat/media_device.dart';
import 'package:metting_flutter/features/operations/hub.dart';
import 'package:metting_flutter/shared/providers.dart';
import 'package:metting_flutter/shared/widgets.dart' show Portrait;

import 'fake_media.dart';
import 'widget_test.dart' show MemoryStore;

const _output = String.fromEnvironment('CONTROLS_PREVIEW');

Future<Uint8List?> _capture(
  WidgetTester tester,
  GlobalKey key,
  String name,
  Rect rect,
) async {
  if (_output.isEmpty) return null;
  return tester.runAsync(() async {
    final root =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final layer = root.debugLayer! as OffsetLayer;
    final image = await layer.toImage(
      rect,
      pixelRatio: tester.view.devicePixelRatio,
    );
    try {
      final file = File('build/$_output/$name.png');
      await file.parent.create(recursive: true);
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      final bytes = png!.buffer.asUint8List();
      await file.writeAsBytes(bytes);
      return bytes;
    } finally {
      image.dispose();
    }
  });
}

Future<(GlobalKey, ProviderContainer)> _pumpPhone(WidgetTester t) async {
  addTearDown(t.view.reset);
  final oldCursor = EditableText.debugDeterministicCursor;
  EditableText.debugDeterministicCursor = true;
  addTearDown(() => EditableText.debugDeterministicCursor = oldCursor);
  if (_output.isNotEmpty) {
    await t.runAsync(() async {
      const font = String.fromEnvironment('PREVIEW_FONT');
      if (font.isNotEmpty) {
        final loader = FontLoader('Segoe UI');
        loader.addFont(File(font).readAsBytes().then(ByteData.sublistView));
        await loader.load();
      }
      await (FontLoader(
        'BadgeDigits',
      )..addFont(rootBundle.load('assets/fonts/Roboto-Regular.ttf'))).load();
      await (FontLoader(
        'MaterialIcons',
      )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
    });
  }
  t.view.devicePixelRatio = 1.25;
  t.view.physicalSize = const Size(491, 1064);
  final root = GlobalKey();
  final app = ProviderContainer(
    overrides: [
      localProvider.overrideWithValue(MemoryStore()..token = 'local-demo-only'),
      mediaDeviceProvider.overrideWithValue(TestMediaDevice()),
    ],
  );
  addTearDown(app.dispose);
  await t.pumpWidget(
    RepaintBoundary(
      key: root,
      child: UncontrolledProviderScope(container: app, child: const VoiceApp()),
    ),
  );
  await _settle(t);
  return (root, app);
}

Future<void> _settle(WidgetTester t) async {
  for (var i = 0; i < 12; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
  if (_output.isNotEmpty) {
    await t.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
    await t.pump();
  }
}

void main() {
  testWidgets('鼠标在手机界面移入、按下、移出时不遮住头像和公告', (t) async {
    final (root, app) = await _pumpPhone(t);
    final router = app.read(routerProvider);
    final mouse = await t.createGesture(kind: ui.PointerDeviceKind.mouse);
    await mouse.addPointer(location: const Offset(4, 600));
    addTearDown(mouse.removePointer);
    final failures = <String>[];
    final view = t.view.physicalSize / t.view.devicePixelRatio;
    final header = Rect.fromLTWH(0, 0, view.width, 116);
    router.go('/chat/u1');
    await _settle(t);
    final resting = await _capture(t, root, 'chat-header', header);
    Future<void> unchanged(String name) async {
      final bytes = await _capture(t, root, name, header);
      if (!listEquals(bytes, resting)) failures.add('$name 改变了顶栏画面');
    }

    Finder button(String label) => find
        .byWidgetPredicate(
          (widget) => widget is IconButton && widget.tooltip == label,
        )
        .first;
    Future<void> hover(String label, {String? capture}) async {
      final target = button(label);
      expect(find.bySemanticsLabel(label), findsWidgets, reason: '$label 读屏名称');
      final point = t.getCenter(target);
      await mouse.moveTo(point);
      await _settle(t);
      if (find.text(label, findRichText: true).evaluate().isNotEmpty) {
        failures.add('$label 出现桌面提示框');
      }
      final ink = find.descendant(of: target, matching: find.byType(InkWell));
      expect(ink, findsWidgets);
      final action = t.widget<InkWell>(ink.first);
      final color =
          action.overlayColor?.resolve({WidgetState.hovered}) ??
          action.hoverColor ??
          Theme.of(t.element(ink.first)).hoverColor;
      if (color.a != 0) failures.add('$label 出现悬停底色');
      if (capture != null) {
        await unchanged(capture);
        await mouse.down(point);
        await t.pump(const Duration(milliseconds: 180));
        await _capture(t, root, '$capture-pressed', header);
        await mouse.cancel();
        await _settle(t);
      }
      await mouse.moveTo(const Offset(4, 600));
      await _settle(t);
    }

    await hover('返回', capture: 'chat-hover');
    await hover('聊天菜单', capture: 'chat-menu-hover');
    await unchanged('chat-exit');
    final avatar = find.byType(Portrait).first;
    final photo = t.getRect(avatar);
    final back = t.getRect(button('返回'));
    final scale = view.width / 375;
    expect(photo.left, closeTo(48 * scale, .01));
    expect(photo.width, closeTo(28 * scale, .01));
    expect(back.right, lessThanOrEqualTo(photo.left + .01));
    // Opposite sides of the shared edge must open different destinations.
    await t.tapAt(photo.centerLeft + const Offset(1, 0));
    await _settle(t);
    await hover('返回');
    await hover('更多');
    await t.tap(button('返回'));
    await _settle(t);
    final dots = find.descendant(
      of: button('聊天菜单'),
      matching: find.byType(Icon),
    );
    Focus.of(t.element(dots.first)).requestFocus();
    await t.pump();
    await t.sendKeyEvent(LogicalKeyboardKey.enter);
    await _settle(t);
    expect(find.text('备注'), findsOneWidget);
    await t.binding.handlePopRoute();
    await _settle(t);
    await t.tapAt(back.centerRight - const Offset(1, 0));
    await _settle(t);
    await hover('关闭通知提示');
    await t.tap(find.byKey(const Key('close-notification')));
    await _settle(t);
    await hover('消息管理');
    await hover('关闭提醒');
    expect(failures, isEmpty, reason: failures.join('\n'));
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets('桌面预览保持手机公屏滚动和单行输入框居中', (t) async {
    final (root, app) = await _pumpPhone(t);
    final router = app.read(routerProvider);
    final errors = <String>[];
    void checkList(String page) {
      final bars = find.byType(Scrollbar).evaluate().length;
      if (bars != 0) errors.add('$page 屏幕出现 $bars 个桌面滚动条');
    }

    Future<void> measure(String label, Finder box, {String text = ''}) async {
      final edit = find
          .descendant(of: box, matching: find.byType(EditableText))
          .first;
      await t.enterText(edit, text);
      await t.pump();
      await t.pump(const Duration(milliseconds: 150));
      if (_output.isNotEmpty) await _settle(t);
      final field = t.state<EditableTextState>(edit).renderEditable;
      final caret = field.getLocalRectForCaret(field.selection!.extent);
      final bounds = t.getRect(box);
      final dy =
          (field.localToGlobal(caret.center).dy - bounds.center.dy) *
          t.view.devicePixelRatio;
      if (_output.isNotEmpty) {
        debugPrint(
          '$label dy=$dy px, h=${bounds.height * t.view.devicePixelRatio}, line=${field.size.height * t.view.devicePixelRatio}',
        );
        final view = t.view.physicalSize / t.view.devicePixelRatio;
        final clip = Rect.fromLTRB(
          0,
          (bounds.center.dy - 81).clamp(0, view.height),
          view.width,
          (bounds.center.dy + 75).clamp(0, view.height),
        );
        await _capture(t, root, label, clip);
      }
      if (dy.abs() > 1) errors.add('$label 光标偏移 $dy 像素');
    }

    checkList('首页');
    router.go('/rooms/room1');
    await _settle(t);
    final feed = find.byKey(const Key('room-feed'));
    final list = t.widget<ListView>(feed);
    final position = list.controller!.position;
    expect(position.maxScrollExtent, greaterThan(0));
    await t.drag(feed, const Offset(0, 58));
    await t.pump(const Duration(milliseconds: 120));
    expect(position.pixels, greaterThan(0));
    position.jumpTo(0);
    await t.pump();
    await t.sendEventToBinding(
      PointerScrollEvent(
        position: t.getCenter(feed),
        scrollDelta: const Offset(0, -40),
      ),
    );
    await t.pump();
    expect(position.pixels, greaterThan(0));
    checkList('语音房');
    position.jumpTo(0);
    await t.pump(const Duration(milliseconds: 50));
    final view = t.view.physicalSize / t.view.devicePixelRatio;
    await _capture(
      t,
      root,
      'room',
      Rect.fromLTWH(0, view.height - 600, view.width, 600),
    );
    await t.tap(find.byKey(const Key('公屏发言')));
    await _settle(t);
    await measure('room-field', find.byKey(const Key('room-input')));
    await t.binding.handlePopRoute();
    await _settle(t);
    router.go('/search');
    await _settle(t);
    await measure(
      'search',
      find.byKey(const Key('search-input-pill')),
      text: '海',
    );
    openCenter(t.element(find.byKey(const Key('search-input-pill'))), '钻石');
    await _settle(t);
    final exchange = find.byType(TextField).last;
    await t.ensureVisible(exchange);
    await _settle(t);
    await measure('exchange', exchange, text: '100');
    await t.binding.handlePopRoute();
    await _settle(t);
    router.go('/chat/u2');
    await _settle(t);
    checkList('私聊');
    final pill = find.byKey(const Key('chat-input-pill'));
    final button = find.byKey(const Key('chat-send'));
    await measure('chat-empty', pill);
    expect(t.widget<GestureDetector>(button).onTap, isNull);
    await measure('chat-chinese', pill, text: '你好呀');
    expect(t.widget<GestureDetector>(button).onTap, isNotNull);
    await measure('chat-latin', pill, text: 'Hello 123');
    await measure('chat-emoji', pill, text: '你好 🌷');
    final originalHeight = t.getSize(pill).height;
    final send = t.getCenter(button);
    await t.enterText(
      find.byType(EditableText).last,
      '段落一\n段落二\n段落三\n段落四\n段落五',
    );
    await _settle(t);
    checkList('私聊多行输入');
    final expanded = t.getRect(pill);
    expect(expanded.height, greaterThan(originalHeight));
    expect(expanded.height, lessThanOrEqualTo(originalHeight * 2.5 + 0.01));
    expect(t.getCenter(button).dy, closeTo(send.dy, 0.5));
    await _capture(
      t,
      root,
      'chat-expanded',
      Rect.fromLTRB(0, expanded.top - 20, view.width, view.height),
    );
    await t.enterText(find.byType(EditableText).last, '');
    await _settle(t);
    expect(t.getSize(pill).height, closeTo(originalHeight, 0.01));
    t.view.devicePixelRatio = 2.75;
    t.view.physicalSize = const Size(1080, 2340);
    t.view.padding = const FakeViewPadding(top: 66);
    await _settle(t);
    await measure('chat-1080', pill, text: '你好呀');
    t.view.physicalSize = const Size(880, 1760);
    t.view.viewInsets = const FakeViewPadding(bottom: 660);
    await _settle(t);
    await measure('chat-keyboard', pill, text: '测试');
    t.view.resetViewInsets();
    t.view.physicalSize = const Size(1080, 2340);
    await _settle(t);
    await t.tap(find.bySemanticsLabel('聊天菜单').first);
    await _settle(t);
    await t.tap(find.text('备注').last);
    await _settle(t);
    await measure(
      'contact-note',
      find
          .ancestor(
            of: find.byType(TextFormField).first,
            matching: find.byType(Container),
          )
          .first,
      text: '测试备注',
    );
    expect(errors, isEmpty, reason: errors.join('\n'));
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));
}
