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

import 'fake_media.dart';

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

// Check painted digit bounds independently of the Text widget's line box.
Future<void> checkUnreadInk(ui.Image image) async {
  final data = (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!;
  void check(String label, Rect pill, int color) {
    var x0 = image.width, y0 = image.height, x1 = 0, y1 = 0;
    var fill = 0;
    for (var y = pill.top.toInt(); y < pill.bottom; y++) {
      for (var x = pill.left.toInt(); x < pill.right; x++) {
        final pixel = data.getUint32((y * image.width + x) * 4) >>> 8;
        if (pixel == color) fill++;
        if (((pixel >> 8) & 255) < 165) continue;
        if (x < x0) x0 = x;
        if (x > x1) x1 = x;
        if (y < y0) y0 = y;
        if (y > y1) y1 = y;
      }
    }
    expect(
      fill,
      greaterThan(pill.width * pill.height * .4),
      reason: '$label 底色',
    );
    expect(y1 - y0, greaterThan(10), reason: '$label 数字可见');
    final ink = Rect.fromLTRB(x0.toDouble(), y0.toDouble(), x1 + 1.0, y1 + 1.0);
    expect(ink.center.dx, closeTo(pill.center.dx, 1), reason: '$label 水平居中');
    expect(ink.center.dy, closeTo(pill.center.dy, 1), reason: '$label 垂直居中');
  }

  check('晚星', const Rect.fromLTWH(994, 936, 40, 34), 0xf74c31);
  check('可可', const Rect.fromLTWH(994, 1162, 40, 34), 0xf74c31);
  check('系统通知', const Rect.fromLTWH(978, 1388, 56, 34), 0xf74c31);
  check('广场', const Rect.fromLTWH(351, 2208, 25, 33), 0xee60f8);
  check('消息', const Rect.fromLTWH(777, 2208, 38, 33), 0xee60f8);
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
            localProvider.overrideWithValue(MemoryStore()),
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
        try {
          if (name == 'password' || name == 'phone') {
            await checkLoginInk(img, password: name == 'password');
          }
          if (name == 'inbox') await checkUnreadInk(img);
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
    Future<void> back() async {
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
    }

    Future<void> control(String id) async {
      await t.tap(find.byKey(Key('chat-$id')));
      await t.pumpAndSettle();
    }

    await back();
    await tap('聊天');
    await capture('chat');
    // Coordinates measured on the 1080 x 2340 Android reference.
    final intro = t.getRect(find.byKey(const Key('chat-intro')));
    expect(intro.bottom * 2.75, closeTo(702, 5));
    void checkCenter(String key, double x, double y) {
      final point = t.getCenter(find.byKey(Key('chat-$key'))) * 2.75;
      expect(point.dx, closeTo(x, 6), reason: '$key center x');
      expect(point.dy, closeTo(y, 6), reason: '$key center y');
    }

    checkCenter('send', 942, 2150);
    checkCenter('gift', 737, 2270);
    checkCenter('face', 954, 2270);
    final pill = find.byKey(const Key('chat-input-pill'));
    final editor = find.descendant(
      of: pill,
      matching: find.byType(EditableText),
    );
    await t.tap(pill);
    for (final draft in ['你好呀', '']) {
      await t.enterText(editor, draft);
      await t.pump();
      final field = t.state<EditableTextState>(editor).renderEditable;
      final caret = field.getLocalRectForCaret(field.selection!.extent);
      final offset =
          field.localToGlobal(caret.center).dy - t.getCenter(pill).dy;
      expect(
        offset * t.view.devicePixelRatio,
        closeTo(0, 1),
        reason: '私聊光标垂直居中',
      );
    }
    FocusManager.instance.primaryFocus?.unfocus();
    await t.pumpAndSettle();
    await control('face');
    await capture('chat-faces');
    checkCenter('keyboard', 954, 1623);
    await back();
    await control('voice');
    await capture('chat-voice');
    await control('keyboard');
    await control('gift');
    await capture('chat-gift');
    await back();
    await t.tap(find.byTooltip('聊天菜单'));
    await capture('chat-options');
    await back();
    await tap('添加快捷回复');
    await capture('chat-quick');
    await tap('添加快捷文字');
    await capture('chat-quick-edit');
    await back();
    await back();
    await tap('小姐姐聊会');
    await capture('chat-thread');
    expect(
      t.getRect(find.byKey(const Key('chat-intro'))).bottom,
      closeTo(intro.bottom, 1),
    );
    t.view.physicalSize = const Size(880, 1760);
    t.view.viewInsets = FakeViewPadding(bottom: 660);
    await capture('chat-small');
    t.view.resetViewInsets();
    t.view.physicalSize = const Size(1080, 2340);
    await back();
    await back();
    await tap('消息');
    await capture('notification');
    await t.tap(find.byTooltip('关闭通知提示'));
    await capture('inbox');
    Future<void> menu(String tooltip) async {
      await t.tap(find.byTooltip(tooltip));
      await t.pumpAndSettle();
    }

    await menu('消息管理');
    await capture('inbox-manage');
    await tap('设置通知');
    await capture('notification-settings');
    await back();
    await t.longPress(find.text('小满'));
    await capture('conversation-menu');
    await back();
    await menu('消息管理');
    await tap('批量删除');
    await capture('batch');
    await tap('我知道了');
    await t.tap(find.byKey(const ValueKey('select-u1')));
    await capture('batch-selected');
    await tap('取消');
    expect(find.text('小姐姐聊会'), findsOneWidget);
    await tap('小满');
    await capture('conversation');
    expect(find.text('今晚有空吗？'), findsOneWidget);
    await tap('好呀，八点见！');
    await capture('conversation-reply');
    expect(find.text('灵感回复推荐'), findsNothing);
    await t.enterText(find.byType(TextField), '我去准备耳机');
    await t.pump();
    await control('send');
    await capture('conversation-long');
    expect(find.text('我去准备耳机').hitTestable(), findsOneWidget);
    await back();
    await tap('晚星');
    await capture('received');
    await t.longPress(find.text('早上好呀'));
    await capture('bubble-menu');
    await back();
    await control('warmth');
    await capture('warmth');
    await tap('亲密规则');
    await capture('warmth-rules');
    await t.scrollUntilVisible(
      find.text('100℃'),
      300,
      scrollable: find.byType(Scrollable).last,
    );
    await capture('warmth-levels');
    await back();
    await back();
    await tap('加好友');
    await capture('friend');
    await back();
    await control('call');
    await capture('call-modal');
    await back();
    for (final action in ['备注', '举报', '拉黑']) {
      await menu('聊天菜单');
      await tap(action);
      await capture(
        const {'备注': 'note', '举报': 'report', '拉黑': 'block'}[action]!,
      );
      if (action == '举报') {
        await tap('举报须知');
        await capture('report-rules');
        await back();
      }
      await back();
    }
    final incoming = t.getRect(find.byKey(const ValueKey('bubble-welcome-u3')));
    expect(incoming.left * 2.75, closeTo(178, 3));
    expect(incoming.top * 2.75, closeTo(817, 5));
    expect(incoming.height * 2.75, closeTo(109, 4));
    expect(find.text('灵感回复推荐'), findsOneWidget);
    await tap('早上好呀，朋友！');
    await capture('answered');
    expect(find.text('灵感回复推荐'), findsNothing);
    await back();
    await capture('after-reply');
    expect(
      t.getTopLeft(find.text('晚星')).dy,
      lessThan(t.getTopLeft(find.text('南音')).dy),
    );

    await tap('可可');
    await capture('media-thread');
    await t.tap(find.bySemanticsLabel('查看聊天图片'));
    await capture('media-enlarged');
    expect(find.byType(InteractiveViewer), findsOneWidget);
    expect(find.byKey(const Key('confirm-photo')), findsNothing);
    await back();
    await control('camera');
    await capture('camera-confirm');
    expect(media.camera, isTrue);
    await tap('取消');
    expect(find.bySemanticsLabel('查看聊天图片'), findsOneWidget);
    await control('photo');
    await capture('media-photo');
    expect(media.camera, isFalse);
    await tap('发送图片');
    await capture('media-sent-photo');
    await control('voice');
    final press = await t.startGesture(
      t.getCenter(find.byKey(const Key('hold-record'))),
    );
    await t.pump(const Duration(milliseconds: 600));
    await capture('recording');
    await press.moveBy(const Offset(0, -95));
    await capture('record-cancel');
    await press.up();
    await t.pumpAndSettle();
    expect(media.cancelled, 1);
    expect(media.saved, 0);
    final again = await t.startGesture(
      t.getCenter(find.byKey(const Key('hold-record'))),
    );
    await t.pump(const Duration(milliseconds: 600));
    await t.pump(const Duration(milliseconds: 4100));
    await again.up();
    await capture('sent-media');
    expect(media.saved, 1);
    await back();
    await capture('media-inbox');
    expect(find.text('[语音]'), findsOneWidget);
    await t.pumpWidget(const SizedBox.shrink());
    final emptyStore = MemoryStore()..token = 'local-demo-only';
    await t.pumpWidget(
      RepaintBoundary(
        key: key,
        child: ProviderScope(
          overrides: [
            localProvider.overrideWithValue(emptyStore),
            conversationsProvider.overrideWith((_) async => []),
          ],
          child: const VoiceApp(),
        ),
      ),
    );
    for (int i = 0; i < 10; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    await tap('消息');
    await t.tap(find.byTooltip('关闭通知提示'));
    await t.pumpAndSettle();
    ProviderScope.containerOf(
      t.element(find.text('联系人')),
      listen: false,
    ).read(unreadProvider.notifier).clearMessages();
    await capture('inbox-empty');
    expect(find.text('去首页'), findsOneWidget);
  });
}
