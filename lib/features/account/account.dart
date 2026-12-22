import 'dart:async';

import 'package:flutter/services.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../core/network/api.dart';
import '../../core/network/mock_server.dart';
import '../../shared/providers.dart';
import '../../shared/widgets.dart';
import 'menu_art.dart';
import 'sms_digits.dart';

class LoginPage extends ConsumerStatefulWidget {
  const LoginPage({super.key});
  @override
  ConsumerState<LoginPage> createState() => _LoginState();
}

class _LoginState extends ConsumerState<LoginPage> {
  final phone = TextEditingController();
  final code = TextEditingController();
  final codeFocus = FocusNode();
  Timer? timer;
  int remaining = 0;
  bool agreed = false;
  String? phoneError;
  bool busy = false;
  bool passwordMode = false;
  bool sampleFilled = false;
  bool revealSample = false;
  int step = 0;
  String? sentTo;
  String? codeError;

  bool get waiting => remaining > 0 && sentTo == phone.text;
  bool get validPhone => RegExp(r'^1[0-9]{10}$').hasMatch(phone.text);

  @override
  void dispose() {
    timer?.cancel();
    phone.dispose();
    code.dispose();
    codeFocus.dispose();
    super.dispose();
  }

  Future<void> requestCode() async {
    if (busy || !validPhone) return;
    if (!agreed) {
      setState(() => phoneError = '请先阅读并同意用户协议和隐私政策');
      return;
    }
    if (useMock && phone.text != demoPhone) {
      setState(() => phoneError = '请使用演示号码 $demoPhone');
      return;
    }
    final number = phone.text;
    setState(() => busy = true);
    try {
      if (!waiting) {
        final seconds = await ref.read(repositoryProvider).sms(number);
        if (!mounted) return;
        sentTo = number;
        remaining = seconds;
        timer?.cancel();
        if (seconds > 0) {
          timer = Timer.periodic(const Duration(seconds: 1), (t) {
            setState(() => remaining--);
            if (remaining <= 0) t.cancel();
          });
        }
      }
      code.clear();
      codeError = null;
      step = 2;
      codeFocus.requestFocus();
    } catch (e) {
      if (mounted) notice(context, errorText(e));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> verify(String value) async {
    if (busy || step != 2 || sentTo != phone.text) return;
    setState(() => codeError = null);
    if (value.length != 4) return;
    setState(() => busy = true);
    try {
      await ref.read(sessionProvider).login(phone.text, value);
    } catch (e) {
      if (!mounted) return;
      code.clear();
      codeError = errorText(e);
      codeFocus.requestFocus();
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  void back() {
    if (busy || step == 0) return;
    FocusScope.of(context).unfocus();
    code.clear();
    setState(() {
      step--;
      if (step == 0) {
        passwordMode = false;
        revealSample = false;
        sampleFilled = false;
        phoneError = null;
      }
    });
  }

  void switchMethod() {
    if (busy) return;
    if (!useMock) {
      notice(context, '尚未接入密码登录');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      step = 1;
      passwordMode = !passwordMode;
      revealSample = false;
      sampleFilled = false;
      phoneError = null;
      phone.clear();
    });
  }

  // The password view is a local demonstration. It never reads a real password.
  Future<void> signInSample() async {
    if (!useMock || !passwordMode || !sampleFilled || busy) return;
    if (!agreed) {
      setState(() => phoneError = '请先阅读并同意用户协议和隐私政策');
      return;
    }
    setState(() => busy = true);
    try {
      await ref.read(repositoryProvider).sms(demoPhone);
      if (mounted) await ref.read(sessionProvider).login(demoPhone, demoCode);
    } catch (e) {
      if (mounted) notice(context, errorText(e));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  void showTerms(String title) {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(
          useMock
              ? '本地演示说明\n仅使用示例号码和验证码，不发送短信，不注册真实账号。勾选仅对本次演示生效。'
              : '正式协议文本尚未接入。',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('关闭'),
          ),
        ],
      ),
    );
  }

  static const _loginLink = Color(0xffee60f8);
  static const _loginMuted = Color(0xff7b788c);

  // Login dimensions use a 375-wide design. Android rounds sp to physical pixels.
  double loginSize(double size) {
    final ratio = MediaQuery.devicePixelRatioOf(context);
    final scale = (MediaQuery.sizeOf(context).width / 375).clamp(.94, 1.12);
    return (size * scale * ratio).round() / ratio;
  }

  TextStyle loginText(double size, Color color) => TextStyle(
    fontSize: loginSize(size),
    fontWeight: FontWeight.w400,
    letterSpacing: 0,
    height: 1.2,
    color: color,
  );

  Widget agreement() => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Semantics(
            label: '同意协议',
            checked: agreed,
            button: true,
            child: GestureDetector(
              key: const Key('agreement'),
              behavior: HitTestBehavior.opaque,
              onTap: busy
                  ? null
                  : () => setState(() {
                      agreed = !agreed;
                      phoneError = null;
                    }),
              child: SizedBox(
                width: loginSize(40),
                height: 40,
                child: Padding(
                  padding: EdgeInsets.only(
                    left: loginSize(12.5),
                    right: loginSize(4.5),
                  ),
                  child: Image.asset(
                    agreed
                        ? 'assets/ui/ic_selected_login.webp'
                        : 'assets/ui/ic_unselect_login.webp',
                    fit: BoxFit.contain,
                    filterQuality: FilterQuality.high,
                  ),
                ),
              ),
            ),
          ),
          Text('阅读并同意', style: loginText(12, _loginMuted)),
          for (final label in ['花选用户协议', '隐私政策']) ...[
            if (label == '隐私政策') Text('、', style: loginText(12, _loginMuted)),
            GestureDetector(
              onTap: () => showTerms(label),
              child: Text(label, style: loginText(12, _loginLink)),
            ),
          ],
        ],
      ),
    ),
  );

  Widget form() => Padding(
    padding: step == 2
        ? const EdgeInsets.fromLTRB(38, 3, 38, 0)
        : const EdgeInsets.fromLTRB(39.25, 3, 39.25, 0),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          passwordMode
              ? '账号密码登录'
              : step == 1
              ? '手机验证码登录'
              : '输入验证码',
          style: loginText(25, const Color(0xffeeeeee)),
        ),
        const SizedBox(height: 6),
        if (passwordMode)
          SizedBox(height: loginSize(12) * 1.2)
        else
          Text(
            step == 1
                ? useMock
                      ? '未注册的手机号验证后自动创建账号'
                      : '请输入已注册的手机号'
                : useMock
                ? '模拟发送至 $sentTo'
                : '验证码已发送至 $sentTo',
            style: loginText(12, _loginMuted),
          ),
        if (step == 1) ...[
          const SizedBox(height: 29.5),
          Container(
            height: 46,
            decoration: BoxDecoration(
              color: Colors.white10,
              borderRadius: BorderRadius.circular(32),
            ),
            padding: EdgeInsets.symmetric(horizontal: loginSize(16)),
            child: Row(
              children: [
                Padding(
                  padding: const EdgeInsets.only(bottom: 2),
                  child: Text(
                    '+86',
                    style: loginText(16, const Color(0xe6ffffff)),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 9),
                  child: RotatedBox(
                    quarterTurns: 1,
                    child: Image.asset(
                      'assets/ui/ic_more_purple.webp',
                      width: 7,
                      height: 13,
                      color: const Color(0xe6ffffff),
                    ),
                  ),
                ),
                Expanded(
                  child: TextField(
                    key: const Key('phone'),
                    controller: phone,
                    readOnly: busy || useMock,
                    onTap: useMock ? fillSample : null,
                    keyboardType: TextInputType.phone,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(11),
                    ],
                    onChanged: (_) => setState(() => phoneError = null),
                    style: loginText(16, Colors.white),
                    decoration:
                        InputDecoration.collapsed(
                          hintText: '请输入手机号码',
                          hintStyle: loginText(16, Colors.white30),
                        ).copyWith(
                          filled: false,
                          contentPadding: const EdgeInsets.only(bottom: 4),
                        ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 21.25),
          if (passwordMode) ...[
            Material(
              borderRadius: BorderRadius.circular(32),
              color: Colors.white10,
              child: InkWell(
                onTap: fillSample,
                borderRadius: BorderRadius.circular(32),
                child: SizedBox(
                  height: 46,
                  child: Row(
                    children: [
                      SizedBox(width: loginSize(18)),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.only(bottom: 3),
                          child: Text(
                            sampleFilled
                                ? (revealSample ? 'DEMO-ONLY' : '•••••••••')
                                : '请输入密码',
                            style: loginText(
                              14,
                              sampleFilled ? Colors.white : Colors.white30,
                            ),
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: revealSample ? '隐藏示例密码' : '显示示例密码',
                        onPressed: sampleFilled
                            ? () => setState(() => revealSample = !revealSample)
                            : null,
                        icon: Image.asset(
                          revealSample
                              ? 'assets/ui/ic_show_password.webp'
                              : 'assets/ui/ic_hide_password.webp',
                          width: 20,
                          color: const Color(0xff979797),
                        ),
                      ),
                      const SizedBox(width: 5),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 21.25),
            button('登 录', sampleFilled && !busy ? signInSample : null),
          ] else
            button(
              waiting ? '继续输入验证码' : '获取验证码',
              !validPhone || busy ? null : requestCode,
            ),
          const SizedBox(height: 8.25),
          TextButton(
            style: TextButton.styleFrom(
              padding: EdgeInsets.zero,
              foregroundColor: _loginLink,
            ),
            onPressed: switchMethod,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  passwordMode ? '手机验证码登录' : '账号密码登录',
                  style: loginText(14, _loginLink),
                ),
                SizedBox(width: loginSize(5)),
                Image.asset(
                  'assets/ui/ic_more_purple.webp',
                  height: 12,
                  width: 8,
                ),
              ],
            ),
          ),
        ] else ...[
          const SizedBox(height: 40),
          SmsDigits(
            controller: code,
            focusNode: codeFocus,
            busy: busy,
            onChanged: verify,
            error: codeError != null,
          ),
          const SizedBox(height: 16),
          if (codeError != null)
            Text(
              codeError!,
              style: const TextStyle(color: Color(0xffff8497), fontSize: 13),
            ),
          Row(
            children: [
              TextButton(
                onPressed: waiting || busy ? null : requestCode,
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  disabledForegroundColor: Colors.white60,
                  foregroundColor: accent,
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: Text(
                  waiting ? '${remaining}s 后重新获取' : '重新获取验证码',
                  style: const TextStyle(fontSize: 12),
                ),
              ),
              if (busy)
                const Padding(
                  padding: EdgeInsets.only(left: 16),
                  child: SizedBox.square(
                    dimension: 14,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                ),
            ],
          ),
        ],
      ],
    ),
  );

  void fillSample() {
    if (!useMock || busy) return;
    setState(() {
      phone.text = demoPhone;
      sampleFilled = passwordMode;
      phoneError = null;
    });
  }

  Widget demoCodeShortcut() => TextButton(
    onPressed: busy
        ? null
        : () {
            code.text = demoCode;
            verify(demoCode);
          },
    style: TextButton.styleFrom(foregroundColor: Colors.white60),
    child: Text('本地演示 · 填入 $demoCode', style: const TextStyle(fontSize: 12)),
  );

  Widget button(String title, VoidCallback? action, {bool secondary = false}) {
    return Container(
      height: 46,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(30),
        gradient: secondary || action == null
            ? null
            : step == 1
            ? const LinearGradient(
                colors: [Color(0xfff431ff), Color(0xff7746ff)],
              )
            : brand,
        color: secondary
            ? const Color(0xff402d4e)
            : action == null
            ? Colors.white10
            : null,
      ),
      child: TextButton(
        onPressed: action,
        style: TextButton.styleFrom(
          foregroundColor: Colors.white,
          disabledForegroundColor: Colors.white,
          padding: const EdgeInsets.only(bottom: 3),
          minimumSize: const Size.fromHeight(46),
        ),
        child: Text(
          title,
          style: loginText(
            16,
            Colors.white,
          ).copyWith(fontWeight: FontWeight.bold),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final guide = step == 0;
    return PopScope(
      canPop: guide,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) back();
      },
      child: Scaffold(
        body: DecoratedBox(
          decoration: BoxDecoration(
            image: DecorationImage(
              image: AssetImage(
                guide
                    ? 'assets/ui/biz_bg_login_guide.webp'
                    : 'assets/ui/bg_home_screen.webp',
              ),
              fit: BoxFit.cover,
            ),
          ),
          child: SafeArea(
            child: LayoutBuilder(
              builder: (context, box) {
                final width = box.maxWidth.clamp(280.0, 520.0);
                return Center(
                  child: SizedBox(
                    width: width,
                    child: SingleChildScrollView(
                      child: ConstrainedBox(
                        constraints: BoxConstraints(minHeight: box.maxHeight),
                        child: IntrinsicHeight(
                          child: Column(
                            children: [
                              Padding(
                                padding: const EdgeInsets.only(
                                  right: 5,
                                  left: 4,
                                ),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    if (!guide)
                                      Padding(
                                        padding: const EdgeInsets.only(
                                          top: 6.5,
                                        ),
                                        child: IconButton(
                                          onPressed: back,
                                          icon: const Icon(
                                            Icons.arrow_back_ios_new,
                                            size: 22,
                                            color: Colors.white,
                                          ),
                                        ),
                                      ),
                                    const Spacer(),
                                    Padding(
                                      padding: EdgeInsets.only(
                                        top: guide ? 8 : 23,
                                      ),
                                      child: TextButton(
                                        onPressed: () => notice(
                                          context,
                                          useMock
                                              ? '本地演示，点击输入框填入示例账号，无需真实短信'
                                              : '请确认手机号和网络状态后重试',
                                        ),
                                        style: TextButton.styleFrom(
                                          foregroundColor: const Color(
                                            0xccffffff,
                                          ),
                                        ),
                                        child: const Text(
                                          '登录遇到问题？',
                                          style: TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w400,
                                            letterSpacing: 0,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              if (guide) ...[
                                SizedBox(height: width * .012),
                                Image.asset(
                                  'assets/ui/biz_ic_app_name_with_slogan.webp',
                                  width: width * .46,
                                  semanticLabel: '花选',
                                ),
                                const Spacer(flex: 10),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(18),
                                    gradient: const LinearGradient(
                                      colors: [
                                        Color(0xffff9221),
                                        Color(0xffff234d),
                                      ],
                                    ),
                                  ),
                                  child: const Text(
                                    '🎁  新人登录，免费领取专属大礼包',
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 14),
                                Padding(
                                  padding: EdgeInsets.symmetric(
                                    horizontal: width * .12,
                                  ),
                                  child: Column(
                                    children: [
                                      button(
                                        '手机号验证码登录',
                                        () => setState(() => step = 1),
                                      ),
                                      const SizedBox(height: 16),
                                      button(
                                        '账号密码登录',
                                        switchMethod,
                                        secondary: true,
                                      ),
                                    ],
                                  ),
                                ),
                              ] else
                                form(),
                              const Spacer(flex: 3),
                              if (step == 2 && useMock) demoCodeShortcut(),
                              if (step == 1 && phoneError != null)
                                Text(
                                  phoneError!,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: Color(0xffff8497),
                                  ),
                                ),
                              if (step == 1) agreement(),
                              if (guide && useMock)
                                const Padding(
                                  padding: EdgeInsets.symmetric(vertical: 15),
                                  child: Text(
                                    '本地演示 · 仅使用模拟账号',
                                    style: TextStyle(
                                      color: Colors.white54,
                                      fontSize: 12,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

const _menuGroups = [
  [
    ('我的钱包', MenuArt.wallet),
    ('会员中心', MenuArt.member),
    ('贵族中心', MenuArt.crown),
    ('任务中心', MenuArt.tasks),
    ('陪伴师中心', MenuArt.microphone),
    ('邀请好友', MenuArt.invite),
    ('装扮商城', MenuArt.shirt),
    ('福利中心', MenuArt.gift),
  ],
  [
    ('我的等级', MenuArt.level),
    ('亲密榜单', MenuArt.bond),
    ('我的守护', MenuArt.guard),
    ('我的房间', MenuArt.room),
    ('我的动态', MenuArt.feed),
    ('我的花园', MenuArt.garden),
    ('我的订单', MenuArt.orders),
    ('快捷回复', MenuArt.reply),
    ('声音鉴定', MenuArt.sound),
    ('我的黑名单', MenuArt.blocked),
    ('仙盟对决', MenuArt.duel),
  ],
  [
    ('社交礼仪分', MenuArt.score),
    ('青少年模式', MenuArt.youth),
    ('在线客服', MenuArt.support),
    ('设置', MenuArt.settings),
  ],
];

class MinePage extends ConsumerWidget {
  const MinePage({super.key});
  Future<void> settings(BuildContext context, Session session) async {
    final exit = await showModalBottomSheet<bool>(
      context: context,
      useRootNavigator: true,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                '设置',
                style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold),
              ),
              ListTile(
                title: const Text('个性签名'),
                subtitle: Text(session.user?.bio ?? ''),
              ),
              ListTile(
                title: const Text('兴趣'),
                subtitle: Text(session.user?.tags.join(' · ') ?? ''),
              ),
              if (useMock)
                const ListTile(
                  title: Text('演示账号'),
                  subtitle: Text('消息和匹配数据仅保留到应用重启。'),
                ),
              PrimaryButton('退出登录', () => Navigator.pop(context, true)),
            ],
          ),
        ),
      ),
    );
    if (exit == true) {
      try {
        await session.logout();
      } catch (_) {
        if (context.mounted) notice(context, '退出时发生错误');
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);
    final me = session.user;
    if (me == null) return const SizedBox.shrink();
    void open(String label) {
      switch (label) {
        case '设置':
          settings(context, session);
        case '我的房间':
          context.push('/mine/rooms');
        case '我的动态':
          context.push('/mine/posts');
        default:
          notice(context, '$label暂未接入');
      }
    }

    return LayoutBuilder(
      builder: (context, c) {
        final scale = (c.maxWidth / 392.73).clamp(.8, 1.25);
        return Stack(
          children: [
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: Image.asset(
                'assets/ui/biz_bg_tab_me_header.webp',
                fit: BoxFit.fitWidth,
              ),
            ),
            SafeArea(
              bottom: false,
              child: ListView(
                padding: EdgeInsets.fromLTRB(16 * scale, 0, 16 * scale, 24),
                children: [
                  Align(
                    alignment: Alignment.centerRight,
                    child: SizedBox(
                      height: 40 * scale,
                      child: TextButton.icon(
                        onPressed: () => context.push('/user/${me.id}'),
                        icon: const Icon(Icons.edit_outlined, size: 15),
                        label: const Text('个人资料'),
                        style: TextButton.styleFrom(
                          foregroundColor: Colors.white,
                        ),
                      ),
                    ),
                  ),
                  SizedBox(
                    height: 99 * scale,
                    child: Row(
                      children: [
                        Avatar(me, size: 84 * scale, showOnline: false),
                        SizedBox(width: 16 * scale),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                me.name,
                                style: TextStyle(
                                  fontSize: 24 * scale,
                                  fontWeight: FontWeight.bold,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              SizedBox(height: 6 * scale),
                              Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 5,
                                      vertical: 1,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.white12,
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Text(
                                      '${me.gender == "女生" ? "♀" : "♂"}${me.age}',
                                      style: const TextStyle(
                                        fontSize: 11,
                                        color: Color(0xffbfeeff),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Flexible(
                                    child: Text(
                                      'ID ${me.id}',
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: Colors.white70,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Text(
                                    me.online ? '● 在线' : '离线',
                                    style: const TextStyle(
                                      fontSize: 11,
                                      color: Colors.white70,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Text(
                                useMock
                                    ? '12 粉丝     3 关注     86 访客'
                                    : '粉丝     关注     访客',
                                style: TextStyle(fontSize: 13 * scale),
                                maxLines: 1,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(height: 13 * scale),
                  for (final group in _menuGroups)
                    Container(
                      margin: EdgeInsets.only(bottom: 12 * scale),
                      padding: EdgeInsets.symmetric(vertical: 5 * scale),
                      decoration: BoxDecoration(
                        color: const Color(0xff300f47),
                        borderRadius: BorderRadius.circular(11),
                      ),
                      child: GridView.count(
                        shrinkWrap: true,
                        primary: false,
                        physics: const NeverScrollableScrollPhysics(),
                        padding: EdgeInsets.zero,
                        crossAxisCount: 4,
                        childAspectRatio:
                            (c.maxWidth - 32 * scale) / (4 * 87 * scale),
                        children: [
                          for (final entry in group)
                            InkWell(
                              onTap: () => open(entry.$1),
                              child: Stack(
                                alignment: Alignment.center,
                                children: [
                                  Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      SizedBox.square(
                                        dimension: 42 * scale,
                                        child: Center(
                                          child: CustomPaint(
                                            size: Size.square(33 * scale),
                                            painter: MenuPainter(entry.$2),
                                          ),
                                        ),
                                      ),
                                      SizedBox(height: 7 * scale),
                                      FittedBox(
                                        fit: BoxFit.scaleDown,
                                        child: Text(
                                          entry.$1,
                                          style: TextStyle(
                                            fontSize: 13.2 * scale,
                                            color: const Color(0xffede0f5),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  if (useMock &&
                                      (entry.$1 == '陪伴师中心' ||
                                          entry.$1 == '仙盟对决'))
                                    Positioned(
                                      top: 11 * scale,
                                      right: 1,
                                      child: DecoratedBox(
                                        decoration: BoxDecoration(
                                          color: const Color(0xffda25d9),
                                          borderRadius: BorderRadius.circular(
                                            10,
                                          ),
                                        ),
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 4,
                                            vertical: 1,
                                          ),
                                          child: Text(
                                            entry.$1 == '仙盟对决'
                                                ? '正式开服'
                                                : '赚取收益',
                                            style: TextStyle(
                                              fontSize: 9 * scale,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}
