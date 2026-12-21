import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../core/network/api.dart';
import '../../core/network/mock_server.dart';
import '../../shared/providers.dart';
import '../../shared/widgets.dart';

class LoginPage extends ConsumerStatefulWidget {
  const LoginPage({super.key});
  @override
  ConsumerState<LoginPage> createState() => _LoginState();
}

class _LoginState extends ConsumerState<LoginPage> {
  final phone = TextEditingController(text: useMock ? demoPhone : '');
  final code = TextEditingController();
  Timer? timer;
  int remaining = 0;
  bool busy = false;
  @override
  void dispose() {
    phone.dispose();
    code.dispose();
    timer?.cancel();
    super.dispose();
  }

  Future<void> submit(bool sms) async {
    if (!RegExp(r'^1[0-9]{10}$').hasMatch(phone.text)) {
      notice(context, '请填写正确的手机号');
      return;
    }
    setState(() => busy = true);
    try {
      if (sms) {
        final seconds = await ref.read(repositoryProvider).sms(phone.text);
        if (!mounted) return;
        remaining = seconds;
        if (useMock) code.text = demoCode;
        timer = Timer.periodic(const Duration(seconds: 1), (t) {
          setState(() => remaining--);
          if (remaining <= 0) t.cancel();
        });
      } else {
        await ref.read(sessionProvider).login(phone.text, code.text);
      }
    } catch (e) {
      if (mounted) notice(context, errorText(e));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Container(
      decoration: const BoxDecoration(
        gradient: RadialGradient(
          center: Alignment(0, -.5),
          radius: .84,
          colors: [Color(0xff482550), background],
        ),
      ),
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(28),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 385),
            child: Column(
              children: [
                const Icon(
                  Icons.multitrack_audio_rounded,
                  size: 84,
                  color: accent,
                  shadows: [Shadow(color: Colors.purpleAccent, blurRadius: 30)],
                ),
                const Text(
                  '花选',
                  style: TextStyle(
                    fontSize: 38,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 5,
                  ),
                ),
                const Text(
                  '听见合拍的声音',
                  style: TextStyle(color: muted, letterSpacing: 3),
                ),
                const SizedBox(height: 44),
                TextField(
                  controller: phone,
                  readOnly: useMock,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(
                    prefixIcon: Icon(Icons.phone_android),
                    hintText: '手机号',
                  ),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: code,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    prefixIcon: const Icon(Icons.lock_outline),
                    hintText: '验证码',
                    suffixIcon: TextButton(
                      onPressed: remaining > 0 || busy
                          ? null
                          : () => submit(true),
                      child: Text(remaining > 0 ? '${remaining}s' : '获取验证码'),
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                PrimaryButton('登录', busy ? null : () => submit(false)),
                if (useMock)
                  const Padding(
                    padding: EdgeInsets.only(top: 20),
                    child: Text(
                      '演示模式 · 点击获取验证码后自动填入\n不会发送短信或产生费用',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: muted, fontSize: 13),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class MinePage extends ConsumerWidget {
  const MinePage({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);
    final me = session.user;
    if (me == null) return const SizedBox.shrink();
    return Scaffold(
      appBar: AppBar(title: const Text('我的')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Center(child: Avatar(me, size: 100)),
          const SizedBox(height: 14),
          Center(
            child: Text(
              me.name,
              style: Theme.of(context).textTheme.headlineSmall,
            ),
          ),
          Center(
            child: Text('ID ${me.id}', style: const TextStyle(color: muted)),
          ),
          const SizedBox(height: 25),
          ListTile(title: const Text('个性签名'), subtitle: Text(me.bio)),
          ListTile(
            title: const Text('兴趣'),
            subtitle: Text(me.tags.join(' · ')),
          ),
          if (useMock)
            const ListTile(
              title: Text('演示账号'),
              subtitle: Text('消息和匹配数据仅保留到应用重启。'),
            ),
          const SizedBox(height: 24),
          OutlinedButton(
            onPressed: () async {
              try {
                await session.logout();
              } catch (_) {
                if (context.mounted) notice(context, '退出时发生错误，请重试');
              }
            },
            child: const Text('退出登录'),
          ),
        ],
      ),
    );
  }
}
