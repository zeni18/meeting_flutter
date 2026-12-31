part of 'hub.dart';

class _CompanionPage extends ConsumerStatefulWidget {
  const _CompanionPage();
  @override
  ConsumerState<_CompanionPage> createState() => _CompanionState();
}

class _CompanionState extends ConsumerState<_CompanionPage> {
  bool agreed = false;
  @override
  Widget build(BuildContext context) {
    final b = ref.watch(ledgerProvider);
    final a = ref.read(ledgerProvider.notifier);
    final request = b.last('apply');
    final skill = b.last('skill');
    void go(String title) => openCenter(context, title);
    if (b.joined) {
      return _shell('陪伴师中心', [
        _card([
          _row('陪伴师入驻', icon: Icons.verified, value: '已通过'),
          _row('可用钻石', value: '${b.available}', tap: () => go('钻石')),
        ], shine: true),
        _heading('技能管理'),
        if (skill != null) _review(context, ref, skill),
        if (skill?.pending != true)
          _cta(b.skill == null ? '开启技能' : '编辑技能', () => go('技能认证')),
        if (b.skill case final offer?) ...[
          _card([
            _row(offer.title, sub: offer.detail, value: '${offer.amount} 币/分钟'),
            _row(
              '开启接单',
              trailing: Switch(
                value: b.availableForWork,
                onChanged: b.teen
                    ? null
                    : (v) async {
                        if (a.core) {
                          final ok = await a.submit('/companion/availability', {
                            'enabled': v,
                          });
                          if (!ok && context.mounted) {
                            notice(context, a.failure ?? '接单状态未更新');
                          }
                          return;
                        }
                        a.flag('接单', v);
                        a.add('service', v ? '开启接单' : '停止接单', offer.title);
                      },
              ),
            ),
            _row('我的订单', value: '接单记录', tap: () => go('我的订单')),
          ]),
          if (!a.core)
            _cta(
              '模拟收到一笔订单',
              b.availableForWork
                  ? () {
                      final gross = offer.amount * 10;
                      a.add(
                        'income',
                        offer.title,
                        '示例顾客 · 10分钟 · $gross 金币 · 示例分成 70%',
                        amount: gross * 7 ~/ 10,
                        unit: '钻石',
                        status: '待接单',
                      );
                      go('我的订单');
                    }
                  : null,
            ),
          _hint(
            a.core
                ? '开启后，其他设备可在「我的订单」中选择你的服务。买家确认完成后按 70% 结算模拟钻石。'
                : '接单后在「我的订单」开始、完成服务。演示按 70% 计入钻石，原版实际分成未确认。',
          ),
        ],
      ]);
    }
    final u = _pageScale(context);
    Widget title(String s) => Padding(
      padding: EdgeInsets.symmetric(vertical: 28 * u),
      child: Row(
        children: [
          const Spacer(),
          SizedBox(
            width: 145 * u,
            child: const Divider(color: Colors.white24),
          ),
          SizedBox(width: 44 * u),
          Text(
            s,
            style: TextStyle(
              fontSize: 45 * u,
              height: 1.4,
              color: Colors.white,
            ),
          ),
          SizedBox(width: 44 * u),
          SizedBox(
            width: 145 * u,
            child: const Divider(color: Colors.white24),
          ),
          const Spacer(),
        ],
      ),
    );
    Widget pane(List<Widget> content, {double gap = 34}) => Padding(
      padding: EdgeInsets.only(bottom: gap * u),
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xff58265e), Color(0xff322170)],
          ),
          borderRadius: BorderRadius.circular(22 * u),
        ),
        child: Column(children: content),
      ),
    );
    Future<void> apply() async {
      if (!agreed) return notice(context, '请先阅读并勾选两份演示协议');
      if (!b.eligible) return notice(context, '请先完成三项认证并检查青少年模式');
      final ok = a.core
          ? await a.submit('/companion/applications', {
              'agreed': agreed,
              'phoneVerified': b.on('手机认证', true),
              'identityVerified': b.on('实名认证'),
              'voiceVerified': b.on('声音鉴定'),
            })
          : a.apply();
      if (context.mounted) {
        notice(context, ok ? '已提交演示申请' : a.failure ?? '请检查申请状态');
      }
    }

    return _webPage(context, '申请成为陪伴师', [
      pane([
        title('关于陪伴师'),
        Padding(
          padding: EdgeInsets.fromLTRB(35 * u, 0, 35 * u, 6 * u),
          child: Text(
            '陪伴师拥有温暖的声音和出色的沟通能力，通过语音聊天、游戏陪练、情感陪伴等方式为用户提供优质陪伴服务，并获得相应收益。',
            style: TextStyle(
              fontSize: 34 * u,
              height: 1.34,
              color: const Color(0xffc8badf),
            ),
          ),
        ),
      ], gap: 33),
      pane([
        title('陪伴师权益'),
        SizedBox(height: 22 * u),
        Row(
          children: [
            for (final (icon, col, t, subtitle) in [
              (Icons.sports_esports, 0xff09baff, '解锁技能认证', '申请后即可认证'),
              (Icons.savings_rounded, 0xffff617c, '接单收益', '获得陪伴服务收益'),
              (Icons.thumb_up, 0xffdf84ff, '专属曝光', '获得更多展示机会'),
            ])
              Expanded(
                child: Column(
                  children: [
                    CircleAvatar(
                      radius: 57 * u,
                      backgroundColor: Color(col),
                      child: Icon(icon, size: 60 * u, color: Colors.white),
                    ),
                    SizedBox(height: 21 * u),
                    Text(
                      t,
                      style: TextStyle(
                        fontSize: 36 * u,
                        color: const Color(0xffe5dbf6),
                      ),
                    ),
                    SizedBox(height: 25 * u),
                    Text(
                      subtitle,
                      style: TextStyle(fontSize: 32 * u, color: Colors.white54),
                    ),
                  ],
                ),
              ),
          ],
        ),
        SizedBox(height: 38 * u),
      ], gap: 35),
      pane([
        title('申请陪伴师条件'),
        for (final (i, t, yes) in [
          (Icons.phone_android, '手机认证', b.on('手机认证', true)),
          (Icons.badge, '实名认证', b.on('实名认证')),
          (Icons.graphic_eq, '完成声音鉴定', b.on('声音鉴定')),
        ])
          InkWell(
            onTap: () =>
                t == '手机认证' ? go('账号安全') : go(t == '实名认证' ? t : '声音鉴定'),
            child: Container(
              height: 145 * u,
              padding: EdgeInsets.fromLTRB(35 * u, 0, 65 * u, 0),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 43 * u,
                    backgroundColor: const Color(0xffcb60e4),
                    child: Icon(i, color: Colors.white, size: 50 * u),
                  ),
                  SizedBox(width: 24 * u),
                  Text(
                    t,
                    style: TextStyle(
                      fontSize: 38 * u,
                      color: const Color(0xffe4daef),
                    ),
                  ),
                  const Spacer(),
                  Text(
                    yes ? '已认证' : '去认证',
                    style: TextStyle(
                      fontSize: 31 * u,
                      color: yes ? Colors.white70 : _pink,
                    ),
                  ),
                ],
              ),
            ),
          ),
        SizedBox(height: 40 * u),
      ]),
      if (request != null) _review(context, ref, request),
      _cta(
        request?.pending == true
            ? '审核中'
            : b.cooldown > 0
            ? '${b.cooldown} 天后可重新申请'
            : '立即申请',
        request?.pending == true || b.cooldown > 0 ? null : apply,
        scale: u,
      ),
      Padding(
        padding: EdgeInsets.only(left: 20 * u, top: 18 * u),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              key: const Key('onboard-agree'),
              onTap: () => setState(() => agreed = !agreed),
              child: Padding(
                padding: EdgeInsets.fromLTRB(7 * u, 10 * u, 16 * u, 20 * u),
                child: Icon(
                  agreed ? Icons.check_circle : Icons.radio_button_unchecked,
                  size: 38 * u,
                  color: agreed ? _pink : Colors.white38,
                ),
              ),
            ),
            Expanded(
              child: _Agreements(
                onToggle: () => setState(() => agreed = !agreed),
                u: u,
              ),
            ),
          ],
        ),
      ),
    ]);
  }
}

class _Agreements extends StatefulWidget {
  const _Agreements({required this.onToggle, required this.u});
  final VoidCallback onToggle;
  final double u;
  @override
  State<_Agreements> createState() => _AgreementsState();
}

class _AgreementsState extends State<_Agreements> {
  final agree = TapGestureRecognizer(),
      service = TapGestureRecognizer(),
      rules = TapGestureRecognizer();
  @override
  void dispose() {
    agree.dispose();
    service.dispose();
    rules.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Text.rich(
    TextSpan(
      children: [
        TextSpan(text: '我已阅读并承诺遵守', recognizer: agree..onTap = widget.onToggle),
        TextSpan(
          text: '《陪伴师服务协议》',
          style: const TextStyle(color: _pink),
          recognizer: service..onTap = () => _info(context, '陪伴师服务协议'),
        ),
        const TextSpan(text: '和'),
        TextSpan(
          text: '《陪伴师行为规范》',
          style: const TextStyle(color: _pink),
          recognizer: rules..onTap = () => _info(context, '陪伴师行为规范'),
        ),
      ],
    ),
    style: TextStyle(
      color: Colors.white70,
      fontSize: 35 * widget.u,
      height: 1.7,
    ),
  );
}

class _SkillForm extends ConsumerStatefulWidget {
  const _SkillForm();
  @override
  ConsumerState<_SkillForm> createState() => _SkillState();
}

class _SkillState extends ConsumerState<_SkillForm> {
  late String name = ref.read(ledgerProvider).skill?.title ?? '语音聊天';
  String intro = '', price = '30', tag = '温柔', proof = '', level = '';
  bool voice = false, agreed = false;
  @override
  Widget build(BuildContext context) {
    final b = ref.watch(ledgerProvider);
    final game = ['王者荣耀', '和平精英', '金铲铲之战', 'LOL手游'].contains(name);
    return _shell('技能认证', [
      _card([
        _row(
          '选择技能',
          value: name,
          tap: () async {
            final v = await _pick(context, '技能分类', [
              '语音聊天',
              '全能点唱',
              '私密树洞',
              '情感疗愈',
              '睡前晚安',
              '王者荣耀',
              '和平精英',
              '金铲铲之战',
              'LOL手游',
            ]);
            if (v != null && mounted) {
              setState(() {
                name = v;
                proof = '';
                level = '';
              });
            }
          },
        ),
        _row(
          '接单资费',
          value: '$price 金币/分钟',
          tap: () async {
            final v = await _input(
              context,
              '接单资费',
              digits: true,
              limit: 4,
              value: price,
            );
            if (v != null && mounted) setState(() => price = v);
          },
        ),
        _row(
          '技能标签',
          value: tag,
          tap: () async {
            final v = await _pick(context, '请选择标签', [
              '温柔',
              '耐心',
              '幽默',
              '专业',
              '治愈',
            ]);
            if (v != null && mounted) setState(() => tag = v);
          },
        ),
        _row(
          '语音介绍',
          value: voice ? '已选演示语音' : '选择演示语音',
          tap: () => setState(() => voice = !voice),
        ),
      ]),
      if (game)
        _card([
          _row(
            '技能等级',
            value: level,
            tap: () async {
              final v = await _pick(context, '游戏等级', ['黄金', '钻石', '大师', '王者']);
              if (v != null && mounted) setState(() => level = v);
            },
          ),
          _row(
            '技能证明',
            sub: '使用示例游戏 ID 和等级截图，不上传个人资料。',
            value: proof.isEmpty ? '选择证明' : '已选示例',
            tap: () => setState(() => proof = '示例游戏证明'),
          ),
        ]),
      _heading('服务介绍'),
      TextField(
        maxLength: 60,
        minLines: 3,
        maxLines: 4,
        onChanged: (s) => intro = s,
        decoration: const InputDecoration(hintText: '简单介绍你的特色，可接单时间等~'),
      ),
      CheckboxListTile(
        value: agreed,
        onChanged: (v) => setState(() => agreed = v!),
        title: const Text('确认以上为演示材料，同意提交模拟审核。'),
        contentPadding: EdgeInsets.zero,
      ),
      _cta(
        '提交审核',
        !b.joined || b.last('skill')?.pending == true
            ? null
            : () async {
                if (!agreed ||
                    !voice ||
                    intro.trim().isEmpty ||
                    game && (level.isEmpty || proof.isEmpty)) {
                  return notice(context, '请完善语音、服务介绍和认证材料并确认');
                }
                final a = ref.read(ledgerProvider.notifier);
                final desc = '$tag · $level$proof · 示例语音 · ${intro.trim()}';
                final rate = int.tryParse(price) ?? 0;
                final ok = a.core
                    ? await a.submit('/companion/skills', {
                        'service': name,
                        'intro': desc,
                        'rate': rate,
                        'agreed': agreed,
                        'voiceVerified': voice,
                      })
                    : a.certify(name, desc, rate);
                if (!context.mounted) return;
                if (!ok) return notice(context, a.failure ?? '请检查资费和审核状态');
                Navigator.pop(context);
              },
      ),
    ]);
  }
}

Future<void> serviceOrder(
  BuildContext context,
  Profile peer,
  String service,
) async {
  if (!useMock) return notice(context, '服务订单仅用于本地演示');
  final store = ProviderScope.containerOf(context, listen: false);
  final self = store.read(sessionProvider).user;
  if (peer.id == self?.id) {
    await openCenter(context, '陪伴师中心');
    return;
  }
  if (peer.role != '陪伴师') return notice(context, '该用户未开通陪伴服务');
  final game = ['王者荣耀', '和平精英', '金铲铲之战', 'LOL手游'].contains(service);
  await _orderOffer(
    context,
    peer.id,
    peer.name,
    service,
    game ? 320 : peer.coinsPerMinute,
    game: game,
  );
}

Future<void> _orderOffer(
  BuildContext context,
  String sellerId,
  String name,
  String service,
  int rate, {
  bool game = false,
  bool fromList = false,
}) async {
  final store = ProviderScope.containerOf(context, listen: false);
  final unit = game ? '局（15分钟）' : '分钟';
  final choices = game ? [1, 2, 3] : [5, 10, 15, 30];
  final duration = await _pick(context, '$service · $rate 金币/$unit', [
    for (final d in choices) '$d$unit · ${d * rate} 金币',
  ]);
  if (duration == null || !context.mounted) return;
  final count = choices.firstWhere((v) => duration.startsWith('$v$unit'));
  final amount = count * rate;
  final b = store.read(ledgerProvider);
  if (b.teen) return notice(context, '青少年模式下不可下单');
  if (amount > b.coins) {
    if (await _ask(
          context,
          '模拟金币不足',
          '本单需要 $amount 金币，当前可用 ${b.coins} 金币。',
          yes: '去充值',
        ) &&
        context.mounted) {
      await openCenter(context, '我的钱包');
    }
    return;
  }
  if (!await _ask(
        context,
        '确认订单',
        '$name · $service\n$duration\n预留模拟金币，取消或拒单后返还。不会拨号或产生真实费用。',
        yes: '确认模拟下单',
      ) ||
      !context.mounted) {
    return;
  }
  final latest = store.read(ledgerProvider);
  if (latest.teen || amount > latest.coins) {
    return notice(context, '余额或消费设置已变化');
  }
  final ledger = store.read(ledgerProvider.notifier);
  if (ledger.core) {
    final ok = await ledger.submit('/orders', {
      'sellerId': sellerId,
      'service': service,
      'rate': rate,
      'maxMinutes': game ? count * 15 : count,
    });
    if (!context.mounted) return;
    if (!ok) return notice(context, ledger.failure ?? '下单失败');
  } else {
    ledger.add(
      'order',
      service,
      '$name · $rate币/$unit × $count',
      amount: amount,
      unit: '金币',
      status: '待接单',
    );
  }
  if (fromList) return;
  await openCenter(context, '我的订单');
}

class _Orders extends ConsumerStatefulWidget {
  const _Orders();
  @override
  ConsumerState<_Orders> createState() => _OrderState();
}

class _OrderState extends ConsumerState<_Orders> {
  String filter = '全部';
  final expanded = <String>{};

  Future<void> chooseService(Ledger ledger) async {
    late List<Json> items;
    try {
      items = await ledger.offers();
    } catch (_) {
      if (mounted) notice(context, '暂时无法获取可接单的陪伴师');
      return;
    }
    if (!mounted) return;
    if (items.isEmpty) return notice(context, '暂无其他设备开启接单，可从个人主页选择示例服务');
    final options = [
      for (final row in items)
        "${row['name']} · ${row['service']} · ${row['rate']} 币/分钟",
    ];
    final selected = await _pick(context, '可接单的陪伴师', options);
    if (!mounted || selected == null) return;
    final row = items[options.indexOf(selected)];
    await _orderOffer(
      context,
      row['sellerId'],
      row['name'],
      row['service'],
      row['rate'],
      fromList: true,
    );
  }

  @override
  Widget build(BuildContext context) {
    final book = ref.watch(ledgerProvider);
    final a = ref.read(ledgerProvider.notifier);
    final rows = book.rows.where(
      (r) =>
          ['income', 'order'].contains(r.kind) &&
          (filter == '全部' || r.kind == (filter == '我接的' ? 'income' : 'order')),
    );
    Widget action(FlowItem r, String label, String status) => TextButton(
      onPressed: () async {
        if (book.teen && ['待服务', '服务中'].contains(status)) {
          return notice(context, '青少年模式下不可接单或开始服务');
        }
        if (status == '已结算' &&
            !await _ask(context, '确认结算', '结算后将发放陪伴师收益，本单不可再申诉。')) {
          return;
        }
        if (!context.mounted) return;
        final ok = await a.decide(r, status);
        if (!ok && context.mounted) notice(context, a.failure ?? '订单状态已更新');
      },
      child: Text(label),
    );
    final u = _pageScale(context);
    const muted = Color(0xff91809d);
    return _webPage(context, '我的订单', [
      if (a.core) _row('可接单的陪伴师', value: '选择服务', tap: () => chooseService(a)),
      if (book.joined)
        Wrap(
          spacing: 8,
          children: [
            for (final f in ['全部', '我下的', '我接的'])
              ChoiceChip(
                label: Text(f),
                selected: filter == f,
                onSelected: (_) => setState(() => filter = f),
              ),
          ],
        ),
      if (rows.isEmpty) ...[
        const SizedBox(height: 100),
        Center(child: _art('ic_empty', 130)),
        Center(child: _hint('暂无订单，从个人主页选择技能下单')),
      ],
      for (final r in rows) ...[
        Container(
          margin: EdgeInsets.only(bottom: 48 * u),
          decoration: BoxDecoration(
            color: const Color(0xff210535),
            borderRadius: BorderRadius.circular(24 * u),
          ),
          padding: EdgeInsets.symmetric(horizontal: 34 * u),
          child: Column(
            children: [
              SizedBox(
                height: 128 * u,
                child: Row(
                  children: [
                    Portrait(r.kind == 'order' ? 1 : 6, 60 * u),
                    SizedBox(width: 18 * u),
                    Expanded(
                      child: Text(
                        r.detail.split(' · ').first,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 38 * u),
                      ),
                    ),
                    Text(
                      r.status == '已完成' ? '已结束' : r.status,
                      style: TextStyle(color: muted, fontSize: 38 * u),
                    ),
                  ],
                ),
              ),
              Divider(height: u, thickness: u, color: Colors.white10),
              SizedBox(
                height: 238 * u,
                child: Row(
                  children: [
                    SizedBox(
                      width: 142 * u,
                      child: Icon(
                        ['王者荣耀', '和平精英', '金铲铲之战', 'LOL手游'].contains(r.title)
                            ? Icons.sports_esports_rounded
                            : Icons.headset_mic_rounded,
                        color: const Color(0xffffbc51),
                        size: 100 * u,
                      ),
                    ),
                    SizedBox(width: 26 * u),
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(r.title, style: TextStyle(fontSize: 43 * u)),
                          SizedBox(height: 26 * u),
                          Text(
                            r.detail
                                .split(' · ')
                                .skip(1)
                                .join(' · ')
                                .split(' · 申诉 ')
                                .first,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(color: muted, fontSize: 36 * u),
                          ),
                        ],
                      ),
                    ),
                    Text(
                      '${r.amount}${r.unit}',
                      style: TextStyle(
                        fontSize: 45 * u,
                        fontWeight: FontWeight.w600,
                        color: _pink,
                      ),
                    ),
                  ],
                ),
              ),
              Align(
                alignment: Alignment.centerLeft,
                child: Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    InkWell(
                      onTap: () => setState(() {
                        if (!expanded.add(r.id)) expanded.remove(r.id);
                      }),
                      child: Container(
                        alignment: Alignment.centerLeft,
                        width: 154 * u,
                        height: 110 * u,
                        padding: EdgeInsets.only(bottom: 32 * u),
                        child: Text(
                          expanded.contains(r.id) ? '收起' : '更多',
                          style: TextStyle(fontSize: 39 * u, color: muted),
                        ),
                      ),
                    ),
                    if (rtcEnabled && a.core && r.pairedOrder)
                      TextButton.icon(
                        onPressed: () => callOrder(context, ref, r),
                        icon: const Icon(Icons.call, size: 17),
                        label: const Text('语音通话'),
                      ),
                    if (r.status == '待接单') ...[
                      if (r.kind == 'order') action(r, '取消', '已取消'),
                      if (!a.core || r.kind == 'income')
                        action(r, r.kind == 'order' ? '模拟拒单' : '拒单', '已拒绝'),
                      if (!a.core || r.kind == 'income')
                        action(r, r.kind == 'order' ? '模拟对方接单' : '接单', '待服务'),
                    ],
                    if (r.status == '待服务') ...[
                      if (!a.core || r.kind == 'order') action(r, '取消', '已取消'),
                      if (!a.core || r.kind == 'income')
                        action(r, a.core ? '开始服务' : '开始模拟服务', '服务中'),
                    ],
                    if (r.status == '服务中' && (!a.core || r.kind == 'income'))
                      action(r, '完成服务', '已完成'),
                  ],
                ),
              ),
              if (expanded.contains(r.id)) ...[
                _hint(
                  '编号 ${r.id}\n${_date(r.date)} · ${r.status}\n${r.detail}\n'
                  '${rtcEnabled && a.core && r.pairedOrder ? '对方接听后建立通话，挂断不会结算订单。' : '模拟订单，不连接真实通话。'}'
                  '${r.note.isNotEmpty ? '\n处理意见  ${r.note}' : ''}',
                ),
                if (a.core && r.status == '已完成' && r.kind == 'order')
                  action(r, '确认结算', '已结算'),
                if (r.status == '已完成' && r.kind == 'order')
                  Wrap(
                    children: [
                      TextButton(
                        onPressed: book.value('评价${r.id}').isEmpty
                            ? () async {
                                final value = await _pick(context, '服务评价', [
                                  '5 星 · 很满意',
                                  '4 星 · 满意',
                                  '3 星 · 一般',
                                  '2 星 · 有待改进',
                                  '1 星 · 不满意',
                                ]);
                                if (value != null) {
                                  a.setValues({'评价${r.id}': value});
                                }
                              }
                            : null,
                        child: Text(book.value('评价${r.id}', '评价')),
                      ),
                      TextButton(
                        onPressed: () async {
                          final v = await _input(
                            context,
                            '订单申诉',
                            limit: 90,
                            help: '请输入演示理由，审核通过后返还本单金币。',
                          );
                          if (v != null && context.mounted) {
                            final ok = await a.decide(r, '申诉中', reason: v);
                            if (!ok && context.mounted) {
                              notice(context, a.failure ?? '申诉失败');
                            }
                          }
                        },
                        child: const Text('申诉'),
                      ),
                    ],
                  ),
              ],
            ],
          ),
        ),
        if (r.pending || r.note.isNotEmpty) _review(context, ref, r),
      ],
    ], start: 255);
  }
}
