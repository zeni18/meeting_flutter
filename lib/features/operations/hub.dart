import 'dart:async';

import 'package:flutter/gestures.dart' show TapGestureRecognizer;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart' show phoneOverlay;
import '../../core/network/api.dart';
import '../../shared/models.dart';
import '../../shared/providers.dart';
import '../../shared/widgets.dart';
import '../chat/chat.dart'
    show quickRepliesPage, notificationsPage, blackListPage;
import '../discovery/room_gifts.dart';
import '../rtc/order_call.dart';
import '../rtc/voice.dart' show rtcEnabled;
import 'ledger.dart';

part 'wallet.dart';
part 'services.dart';
part 'preferences.dart';
part 'benefits.dart';

const _pink = Color(0xffff72ee);
const _surface = Color(0xff281f3e);
const _sub = Color(0xffb7a5c7);
const _gradient = LinearGradient(
  colors: [Color(0xfff529fa), Color(0xff8241ff)],
);
String _date(DateTime time) => time.toString().substring(0, 16);
String _amount(int n) => n > 0 ? '+$n' : '$n';

Future<void> openCenter(BuildContext context, String name) {
  return Navigator.of(
    context,
    rootNavigator: true,
  ).push<void>(MaterialPageRoute(builder: (_) => CenterPage(name)));
}

Future<bool> _ask(
  BuildContext context,
  String title,
  String message, {
  String yes = '确认',
}) async =>
    await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: _surface,
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(yes),
          ),
        ],
      ),
    ) ??
    false;

Future<String?> _input(
  BuildContext context,
  String label, {
  String value = '',
  int limit = 80,
  bool digits = false,
  String? help,
  bool optional = false,
}) async {
  var result = value;
  return showDialog<String>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, change) => AlertDialog(
        backgroundColor: _surface,
        title: Text(label),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (help != null) _hint(help),
              TextFormField(
                initialValue: value,
                autofocus: true,
                maxLength: limit,
                keyboardType: digits
                    ? TextInputType.number
                    : TextInputType.text,
                inputFormatters: digits
                    ? [FilteringTextInputFormatter.digitsOnly]
                    : null,
                onChanged: (v) => change(() => result = v.trim()),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: result.isEmpty && !optional
                ? null
                : () => Navigator.pop(ctx, result),
            child: const Text('确定'),
          ),
        ],
      ),
    ),
  );
}

Future<String?> _pick(
  BuildContext context,
  String title,
  List<String> values,
) => showModalBottomSheet<String>(
  context: context,
  backgroundColor: _surface,
  isScrollControlled: true,
  builder: (ctx) => SafeArea(
    child: ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * .75,
      ),
      child: ListView(
        shrinkWrap: true,
        children: [
          _heading(title),
          for (final s in values)
            ListTile(
              title: Text(s),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.pop(ctx, s),
            ),
        ],
      ),
    ),
  ),
);

Widget _heading(String title) => Padding(
  padding: const EdgeInsets.fromLTRB(8, 16, 8, 10),
  child: Text(
    title,
    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
  ),
);
Widget _hint(String value) => Padding(
  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 9),
  child: Text(
    value,
    style: const TextStyle(color: _sub, fontSize: 13, height: 1.55),
  ),
);
Widget _card(List<Widget> children, {bool shine = false}) => Container(
  margin: const EdgeInsets.only(bottom: 12),
  decoration: BoxDecoration(
    color: shine ? null : _surface,
    gradient: shine
        ? const LinearGradient(colors: [Color(0xff54295f), Color(0xff37226e)])
        : null,
    borderRadius: BorderRadius.circular(14),
  ),
  clipBehavior: Clip.antiAlias,
  child: Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: children,
  ),
);
Widget _row(
  String title, {
  String? value,
  String? sub,
  VoidCallback? tap,
  IconData? icon,
  Widget? trailing,
}) => Material(
  color: Colors.transparent,
  child: ListTile(
    minTileHeight: 54,
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
    leading: icon == null ? null : Icon(icon, color: _pink),
    title: Text(title, style: const TextStyle(fontSize: 15)),
    subtitle: sub == null
        ? null
        : Text(
            sub,
            style: const TextStyle(color: _sub, fontSize: 12, height: 1.55),
          ),
    trailing:
        trailing ??
        (value != null || tap != null
            ? Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (value != null)
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 120),
                      child: Text(
                        value,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: _sub, fontSize: 13),
                      ),
                    ),
                  if (tap != null)
                    const Icon(
                      Icons.chevron_right,
                      color: Colors.white38,
                      size: 19,
                    ),
                ],
              )
            : null),
    onTap: tap,
  ),
);
Widget _cta(String text, VoidCallback? tap, {double? scale}) => Padding(
  padding: EdgeInsets.symmetric(vertical: scale == null ? 6 : 12 * scale),
  child: Opacity(
    opacity: tap == null ? 0.48 : 1.0,
    child: Material(
      color: Colors.transparent,
      child: Ink(
        decoration: BoxDecoration(
          gradient: _gradient,
          borderRadius: BorderRadius.circular(26),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(26),
          onTap: tap,
          child: Container(
            alignment: Alignment.center,
            height: scale == null ? 46 : 126 * scale,
            child: Text(
              text,
              style: TextStyle(
                fontSize: scale == null ? 16 : 46 * scale,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ),
      ),
    ),
  ),
);
double _pageScale(BuildContext context) =>
    (MediaQuery.sizeOf(context).width / 1080).clamp(.24, .50);

Widget _webPage(
  BuildContext context,
  String title,
  List<Widget> children, {
  double side = 46,
  double start = 228,
  double titleY = 134,
}) {
  final u = _pageScale(context);
  return Scaffold(
    backgroundColor: const Color(0xff140023),
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 540),
          child: Column(
            children: [
              SizedBox(
                height: (start - 66) * u,
                child: Stack(
                  alignment: Alignment.topCenter,
                  children: [
                    Positioned(
                      top: (titleY - 66 - 34) * u,
                      child: SizedBox(
                        height: 68 * u,
                        child: Center(
                          child: Text(
                            title,
                            style: TextStyle(
                              fontSize: 50 * u,
                              color: Colors.white,
                              fontWeight: FontWeight.w400,
                            ),
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      left: 0,
                      top: 0,
                      width: 150 * u,
                      height: 158 * u,
                      child: IconButton(
                        tooltip: '返回',
                        padding: EdgeInsets.zero,
                        onPressed: () => Navigator.maybePop(context),
                        icon: _art('ic_nav_back_22', 65 * u),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ListView(
                  padding: EdgeInsets.fromLTRB(side * u, 0, side * u, 42 * u),
                  children: children,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

Widget _shell(
  String title,
  List<Widget> children, {
  List<Widget>? actions,
  Widget? bottom,
}) => Scaffold(
  appBar: AppBar(
    leading: Builder(
      builder: (context) => IconButton(
        tooltip: '返回',
        onPressed: () => Navigator.maybePop(context),
        icon: _art('ic_nav_back_22', 23),
      ),
    ),
    title: Text(
      title,
      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
    ),
    centerTitle: true,
    actions: actions,
  ),
  body: Center(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 600),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 36),
        children: children,
      ),
    ),
  ),
  bottomNavigationBar: bottom == null
      ? null
      : SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
            child: bottom,
          ),
        ),
);
Widget _review(BuildContext context, WidgetRef ref, FlowItem item) {
  final actions = ref.read(ledgerProvider.notifier);
  return _card([
    _row(
      item.title,
      sub: '${item.detail}\n${_date(item.date)}',
      value: item.status,
    ),
    if (item.note.isNotEmpty) _hint('${item.operatorName} · ${item.note}'),
    if (item.pending)
      if (actions.connected)
        _row(
          ref.watch(syncStatus),
          sub: '请在本地管理后台处理',
          trailing: IconButton(
            tooltip: '刷新结果',
            icon: const Icon(Icons.sync),
            onPressed: actions.sync,
          ),
        )
      else
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Wrap(
            alignment: WrapAlignment.end,
            children: [
              TextButton(
                onPressed: () => actions.simulate(item, false),
                child: const Text('模拟驳回'),
              ),
              TextButton(
                onPressed: () => actions.simulate(item, true),
                child: Text(
                  item.kind == 'withdraw'
                      ? '模拟打款'
                      : item.kind == 'order'
                      ? '模拟退款'
                      : '模拟通过',
                ),
              ),
            ],
          ),
        ),
  ]);
}

Future<void> _ticket(
  BuildContext context,
  Ledger actions,
  String title, {
  String kind = 'support',
}) async {
  final content = await _input(
    context,
    title,
    help: '仅提交到演示工单。请勿填写证件、密码或联系方式。',
    limit: 140,
  );
  if (content == null || !context.mounted) return;
  final ok = await actions.ticket(kind, title, content);
  if (context.mounted) {
    notice(context, ok ? '已提交演示工单，可在在线客服中查看回复' : actions.failure ?? '工单未提交');
  }
}

class CenterPage extends ConsumerWidget {
  const CenterPage(this.name, {super.key});
  final String name;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!useMock && name != '设置') {
      return _shell(name, [_hint('此功能仅在本地演示环境可用。')]);
    }
    final book = ref.watch(ledgerProvider);
    final actions = ref.read(ledgerProvider.notifier);
    switch (name) {
      case '我的钱包':
        return const WalletPage();
      case '钻石':
        return const WalletPage(tab: 1);
      case '设置':
      case '账号安全':
      case '隐私设置':
      case '消费设置':
      case '权限设置':
      case '编辑资料':
      case '实名认证':
      case '声音鉴定':
      case '青少年模式':
      case '在线客服':
        return _preferences(context, ref, name, book, actions);
      case '消息通知':
        return notificationsPage();
      case '我的黑名单':
        return blackListPage();
      case '快捷回复':
        return quickRepliesPage();
      case '陪伴师中心':
        return const _CompanionPage();
      case '我的订单':
        return const _Orders();
      case '技能认证':
        return const _SkillForm();
      default:
        return _benefits(context, ref, name, book, actions);
    }
  }
}
