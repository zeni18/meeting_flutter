part of 'chat.dart';

double _scale(BuildContext context) =>
    (MediaQuery.sizeOf(context).width / 375).clamp(.75, 1.25);

const _dialogGradient = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [Color(0xff391346), Color(0xff211342), Color(0xff22184e)],
);
const _sheetBg = Color(0xff181727);
const _panelBg = Color(0xff28203e);

Future<bool> _confirm(
  BuildContext context,
  String title,
  String description, {
  String action = '确定',
  bool info = false,
  Alignment alignment = Alignment.center,
}) async {
  final s = _scale(context);
  return await showDialog<bool>(
        context: context,
        builder: (ctx) => Dialog(
          alignment: alignment,
          backgroundColor: Colors.transparent,
          insetPadding: EdgeInsets.symmetric(horizontal: 20 * s),
          child: SingleChildScrollView(
            child: Container(
              width: 295 * s,
              padding: EdgeInsets.all(14 * s),
              decoration: BoxDecoration(
                gradient: _dialogGradient,
                borderRadius: BorderRadius.circular(24 * s),
                border: Border.all(color: Colors.white10),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: EdgeInsets.fromLTRB(6 * s, 6 * s, 6 * s, 9 * s),
                    child: Text(
                      title,
                      style: _font(
                        17 * s,
                        Colors.white,
                      ).copyWith(fontWeight: FontWeight.bold),
                    ),
                  ),
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: 6 * s),
                    child: Text(
                      description,
                      style: _font(
                        15 * s,
                        const Color(0xffc2bbd4),
                      ).copyWith(height: 1.42),
                    ),
                  ),
                  SizedBox(height: 18 * s),
                  Row(
                    children: [
                      for (final label in [if (!info) '取消', action])
                        Expanded(
                          child: Padding(
                            padding: EdgeInsets.symmetric(
                              horizontal: info ? 0 : 2 * s,
                            ),
                            child: GestureDetector(
                              onTap: () => Navigator.pop(ctx, label == action),
                              child: Container(
                                height: 40 * s,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: Colors.white10,
                                  gradient: label == action && !info
                                      ? _buttonGradient
                                      : null,
                                  borderRadius: BorderRadius.circular(25 * s),
                                ),
                                child: Text(
                                  label,
                                  style: _font(
                                    15 * s,
                                    Colors.white,
                                  ).copyWith(fontWeight: FontWeight.bold),
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ) ??
      false;
}

Future<String?> _contextActions(
  BuildContext anchor,
  List<String> actions, {
  required bool bubble,
}) {
  final s = _scale(anchor);
  final screen = MediaQuery.sizeOf(anchor);
  final box = anchor.findRenderObject()! as RenderBox;
  final center = box.localToGlobal(box.size.center(Offset.zero));
  final w = (bubble ? actions.length * 88 : 92) * s;
  final h = (bubble ? 35 : 80) * s;
  final x = ((bubble ? center.dx : screen.width * .483) - w / 2).clamp(
    6.0,
    screen.width - w - 6,
  );
  final above = center.dy - box.size.height / 2 - h - 16 * s;
  final below = bubble && above < MediaQuery.paddingOf(anchor).top;
  final y =
      (bubble
              ? (below ? center.dy + box.size.height / 2 + 14 * s : above)
              : center.dy - h / 2)
          .clamp(0.0, screen.height - h);
  final bg = bubble ? const Color(0xce050007) : const Color(0xff242138);
  return showDialog<String>(
    context: anchor,
    useSafeArea: false,
    barrierColor: bubble ? Colors.transparent : Colors.black26,
    builder: (ctx) => Stack(
      children: [
        if (bubble)
          Positioned(
            left: center.dx - 10 * s,
            top: below ? y - 14 * s : y + h - 7 * s,
            child: IgnorePointer(
              child: Icon(
                below ? Icons.arrow_drop_up : Icons.arrow_drop_down,
                size: 20 * s,
                color: bg,
              ),
            ),
          ),
        Positioned(
          left: x,
          top: y,
          width: w,
          height: h,
          child: Material(
            color: bg,
            borderRadius: BorderRadius.circular(7 * s),
            child: Flex(
              direction: bubble ? Axis.horizontal : Axis.vertical,
              children: [
                for (final label in actions) ...[
                  if (label != actions.first)
                    if (bubble)
                      const VerticalDivider(width: 1, color: Colors.white24)
                    else
                      const Divider(height: 1, color: Colors.white10),
                  Expanded(
                    child: InkWell(
                      onTap: () => Navigator.pop(ctx, label),
                      child: Center(
                        child: Text(
                          label,
                          style: _font((bubble ? 12 : 14) * s),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    ),
  );
}

Future<String?> _manageInbox(BuildContext context) {
  final s = _scale(context);
  return showDialog<String>(
    context: context,
    builder: (ctx) => Stack(
      children: [
        Positioned(
          right: 12 * s,
          top: 45 * s,
          width: 127 * s,
          child: Material(
            color: const Color(0xff370f52),
            borderRadius: BorderRadius.circular(12 * s),
            clipBehavior: Clip.antiAlias,
            child: Padding(
              padding: EdgeInsets.symmetric(vertical: 4 * s),
              child: Column(
                children: [
                  for (final pair in [
                    ('设置通知', 'notify_settings'),
                    ('清除未读', 'clear_unread'),
                    ('批量删除', 'batch_delete'),
                  ])
                    InkWell(
                      onTap: () => Navigator.pop(ctx, pair.$1),
                      child: SizedBox(
                        height: 45 * s,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            _image('biz_ic_${pair.$2}_17', 17 * s),
                            SizedBox(width: 14 * s),
                            Text(pair.$1, style: _font(14 * s)),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

Future<bool?> _notificationPrompt(BuildContext context) {
  final s = _scale(context);
  return showDialog<bool>(
    context: context,
    useSafeArea: false,
    barrierColor: Colors.black.withValues(alpha: .6),
    builder: (ctx) => Center(
      child: Material(
        color: Colors.transparent,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(height: 13 * s),
              Container(
                width: 295 * s,
                height: 315 * s,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(11 * s),
                  image: const DecorationImage(
                    image: AssetImage('assets/ui/notify_bell.png'),
                    fit: BoxFit.fill,
                  ),
                ),
                child: Column(
                  children: [
                    SizedBox(height: 138 * s),
                    Text(
                      '呀，你错过了好多消息\n快打开通知吧～',
                      textAlign: TextAlign.center,
                      style: _font(17 * s)
                          .copyWith(height: 1.38, fontWeight: FontWeight.w500),
                    ),
                    SizedBox(height: 12 * s),
                    Text(
                      '开启后不错过好友私信和语音通话',
                      style: _font(13 * s, const Color(0xffafa4c1)),
                    ),
                    SizedBox(height: 32 * s),
                    GestureDetector(
                      key: const Key('open-notification'),
                      onTap: () => Navigator.pop(ctx, true),
                      child: Container(
                        width: 253 * s,
                        height: 38 * s,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          gradient: _buttonGradient,
                          borderRadius: BorderRadius.circular(25 * s),
                        ),
                        child: Text(
                          '去开启',
                          style: _font(
                            15 * s,
                            Colors.white,
                          ).copyWith(fontWeight: FontWeight.bold),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(height: 85 * s),
              IconButton(
                key: const Key('close-notification'),
                tooltip: '关闭通知提示',
                onPressed: () => Navigator.pop(ctx, false),
                icon: _image('biz_ic_dialog_close', 22 * s),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

final _settings = NotifierProvider<_Settings, Set<String>>(_Settings.new);

class _Settings extends Notifier<Set<String>> {
  @override
  Set<String> build() => {
    for (final e in ref.read(ledgerProvider).values.entries)
      if (e.key.startsWith('通知:') && e.value == '1') e.key.substring(3),
  };
  void toggle(String label) {
    state = state.contains(label)
        ? ({...state}..remove(label))
        : {...state, label};
    ref.read(ledgerProvider.notifier).flag('通知:$label', state.contains(label));
  }
}

class _NotifySettings extends ConsumerWidget {
  const _NotifySettings();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = _scale(context);
    final selected = ref.watch(_settings);
    final broadcasts = ref.watch(giftBroadcasts);
    Widget heading(String label) => Padding(
      padding: EdgeInsets.fromLTRB(16 * s, 21 * s, 16 * s, 11 * s),
      child: Text(label, style: _font(13 * s)),
    );
    Widget group(List<Widget> children) => Container(
      decoration: BoxDecoration(
        color: _panelBg,
        borderRadius: BorderRadius.circular(8 * s),
      ),
      child: Column(children: children),
    );
    Widget row(String label, [String? sub]) {
      final isGift = label == '开启全服特效';
      final on = isGift ? broadcasts : selected.contains(label);
      final master = label == '允许消息通知';
      Future<void> toggle() async {
        if (isGift) {
          ref.read(giftBroadcasts.notifier).toggle();
          return;
        }
        if (master &&
            !await _confirm(
              context,
              '消息通知',
              on ? '关闭本地通知展示？' : '仅模拟开启状态，不修改系统通知权限。',
              action: on ? '关闭' : '开启',
            )) {
          return;
        }
        if (context.mounted) ref.read(_settings.notifier).toggle(label);
      }

      return InkWell(
        onTap: toggle,
        child: Container(
          padding: EdgeInsets.symmetric(horizontal: 16 * s),
          constraints: BoxConstraints(minHeight: (sub == null ? 49 : 61) * s),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label, style: _font(14 * s)),
                    if (sub != null)
                      Text(sub, style: _font(12 * s, Colors.white54)),
                  ],
                ),
              ),
              if (master) ...[
                Text(on ? '已开启' : '去设置', style: _font(14 * s, Colors.white54)),
                SizedBox(width: 9 * s),
                Icon(Icons.chevron_right, color: Colors.white54, size: 18 * s),
              ] else
                Semantics(
                  toggled: on,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    width: 39 * s,
                    height: 22 * s,
                    padding: EdgeInsets.all(s),
                    alignment: on
                        ? Alignment.centerRight
                        : Alignment.centerLeft,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(11 * s),
                      color: on ? _pink : const Color(0xffe5e6ed),
                    ),
                    child: CircleAvatar(
                      radius: 10 * s,
                      backgroundColor: Colors.white,
                    ),
                  ),
                ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: _sheetBg,
      appBar: _appBar(context, '消息通知'),
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          heading('软件未打开时'),
          group([row('允许消息通知', '开启后不错过好友私信和语音通话')]),
          SizedBox(height: 11 * s),
          group([
            row('头条礼物通知', '关闭后，将不再接收他人头条礼物的通知'),
            row('星座活动通知', '关闭后，将不再接收所有碎片兑换等星座活动通知'),
            row('邀请好友通知', '关闭后，将不再接收所有邀请积分兑换的通知'),
          ]),
          heading('软件打开时'),
          group([row('开启全服特效')]),
          SizedBox(height: 11 * s),
          group([row('新消息提示音'), row('新消息震动')]),
        ],
      ),
    );
  }
}

AppBar _appBar(
  BuildContext context,
  String title, {
  Color color = _panelBg,
  Widget? action,
}) {
  final s = _scale(context);
  return AppBar(
    backgroundColor: color,
    centerTitle: true,
    toolbarHeight: 56 * s,
    scrolledUnderElevation: 0,
    leading: IconButton(
      onPressed: () => Navigator.pop(context),
      icon: _image('ic_nav_back_22', 22 * s),
    ),
    title: Text(
      title,
      style: _font(17 * s).copyWith(fontWeight: FontWeight.bold),
    ),
    actions: [
      if (action != null)
        Padding(
          padding: EdgeInsets.only(right: 12 * s),
          child: action,
        ),
    ],
  );
}
