part of 'hub.dart';

Widget _art(String filename, double size) => Image.asset(
  'assets/ui/$filename.webp',
  width: size,
  height: size,
  fit: BoxFit.contain,
);
const _walletBg = Color(0xff1f1531);
const _pinkInk = Color(0xffee60f8);

class WalletPage extends ConsumerStatefulWidget {
  const WalletPage({this.tab = 0, super.key});
  final int tab;
  @override
  ConsumerState<WalletPage> createState() => _WalletState();
}

class _WalletState extends ConsumerState<WalletPage> {
  late int tab = widget.tab;
  int selected = 0;
  bool agreed = false;
  final exchange = TextEditingController();
  final amountFocus = FocusNode();
  final scroll = ScrollController();
  @override
  void dispose() {
    exchange.dispose();
    amountFocus.dispose();
    scroll.dispose();
    super.dispose();
  }

  void records(bool diamonds, {bool withdrawals = false}) {
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => Consumer(
          builder: (ctx, ref, _) {
            final book = ref.watch(ledgerProvider);
            final rows = book.rows.where(
              (e) => withdrawals
                  ? e.kind == 'withdraw'
                  : diamonds
                  ? e.unit == '钻石'
                  : e.unit == '金币' && e.kind != 'skill' || e.kind == 'exchange',
            );
            return _shell(
              withdrawals
                  ? '提现明细'
                  : diamonds
                  ? '钻石明细'
                  : '金币明细',
              [
                if (rows.isEmpty) _hint('暂无明细'),
                for (final r in rows)
                  if (r.kind == 'withdraw')
                    _review(ctx, ref, r)
                  else
                    _card([
                      _row(
                        r.title,
                        value:
                            '${_amount(diamonds ? r.diamonds : r.gold)} ${diamonds ? "钻石" : "金币"}',
                        sub: '${r.status}  ·  ${_date(r.date)}\n${r.detail}',
                      ),
                    ]),
                _hint(diamonds ? '演示初始余额 1500 钻石' : '演示初始余额 2026 金币'),
              ],
            );
          },
        ),
      ),
    );
  }

  Future<void> pay(String channel) async {
    if (!agreed) return notice(context, '请先阅读并同意用户充值协议');
    final (r, b, x) = packs[selected];
    if (!await _ask(
          context,
          '模拟充值',
          '使用$channel模拟支付 ¥$r，到账 ${b + x} 金币。仅更新演示余额，不会打开支付应用或扣款。',
          yes: '确认模拟充值',
        ) ||
        !mounted) {
      return;
    }
    final a = ref.read(ledgerProvider.notifier);
    if (ref.read(ledgerProvider).teen) return notice(context, '青少年模式下不可充值');
    final ok = a.core
        ? await a.submit('/wallet/recharges', {
            'provider': channel,
            'packageId': 'c$r',
          })
        : a.recharge(selected, channel);
    if (!mounted) return;
    if (ok) setState(() => agreed = false);
    notice(context, ok ? '模拟充值成功，已到账 ${b + x} 金币' : a.failure ?? '青少年模式下不可充值');
  }

  Future<void> withdraw() async {
    final b = ref.read(ledgerProvider);
    if (!b.on('实名认证')) {
      if (await _ask(context, '需要实名认证', '提现前请完成本地模拟实名认证。', yes: '去认证') &&
          mounted) {
        await openCenter(context, '实名认证');
      }
      return;
    }
    final channel = await _pick(context, '选择模拟收款方式', ['支付宝', '银行卡']);
    if (channel == null || !mounted) return;
    final amount = int.tryParse(
      await _input(
            context,
            '提现钻石',
            digits: true,
            limit: 8,
            help: '当前可用 ${b.available} 钻石。演示起提 100 钻石，申请后冻结，驳回返还。',
          ) ??
          '',
    );
    if (amount == null || !mounted) return;
    if (!await _ask(
          context,
          '模拟提现',
          '申请提现 $amount 钻石到$channel演示账户。无需填写个人资料，不发生真实转账。',
        ) ||
        !mounted) {
      return;
    }
    final a = ref.read(ledgerProvider.notifier);
    final latest = ref.read(ledgerProvider);
    if (latest.teen ||
        !latest.on('实名认证') ||
        amount < 100 ||
        amount > latest.available) {
      return notice(context, '请检查余额、起提金额和青少年模式');
    }
    final ok = a.core
        ? await a.submit('/wallet/withdrawals', {
            'diamonds': amount,
            'provider': channel,
            'identityVerified': true,
          })
        : a.withdraw(amount, channel);
    if (!mounted) return;
    if (ok) {
      records(true, withdrawals: true);
    } else {
      notice(context, a.failure ?? '请检查余额、起提金额和青少年模式');
    }
  }

  @override
  Widget build(BuildContext context) {
    final b = ref.watch(ledgerProvider);
    return Scaffold(
      backgroundColor: const Color(0xff140023),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600),
          child: LayoutBuilder(
            builder: (ctx, c) {
              final u = c.maxWidth / 1080;
              final inset = MediaQuery.paddingOf(context).top;
              final top = inset + 164 * u;
              final y =
                  (tab == 1
                      ? 544
                      : tab == 0
                      ? 172
                      : 210) *
                  u;
              return Stack(
                children: [
                  if (tab != 0)
                    const Positioned.fill(child: ColoredBox(color: _walletBg)),
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    height: top + y + 44 * u,
                    child: Image.asset(
                      'assets/ui/p_charge_header_bg.webp',
                      fit: BoxFit.cover,
                    ),
                  ),
                  Positioned(
                    top: inset,
                    left: 0,
                    right: 0,
                    height: 164 * u,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        Positioned(
                          left: 16 * u,
                          child: IconButton(
                            tooltip: '返回',
                            onPressed: () => Navigator.maybePop(context),
                            icon: _art('ic_nav_back_22', 69 * u),
                          ),
                        ),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            for (final (i, s) in ['金币', '钻石', '背包'].indexed)
                              InkWell(
                                onTap: () {
                                  amountFocus.unfocus();
                                  scroll.jumpTo(0);
                                  setState(() => tab = i);
                                },
                                child: SizedBox(
                                  width: 172 * u,
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      SizedBox(height: 32 * u),
                                      SizedBox(
                                        height: 80 * u,
                                        child: Center(
                                          child: Text(
                                            s,
                                            style: TextStyle(
                                              fontSize:
                                                  (tab == i ? 57 : 40) * u,
                                              fontWeight: tab == i
                                                  ? FontWeight.bold
                                                  : FontWeight.normal,
                                            ),
                                          ),
                                        ),
                                      ),
                                      SizedBox(height: 4 * u),
                                      Container(
                                        width: 43 * u,
                                        height: 9 * u,
                                        decoration: BoxDecoration(
                                          borderRadius: BorderRadius.circular(
                                            8,
                                          ),
                                          color: tab == i
                                              ? Colors.white
                                              : Colors.transparent,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  Positioned.fill(
                    top: top,
                    child: ListView(
                      controller: scroll,
                      padding: EdgeInsets.zero,
                      children: [
                        SizedBox(
                          height: y,
                          child: tab == 1
                              ? _diamondHeader(b, u)
                              : Padding(
                                  padding: EdgeInsets.symmetric(
                                    horizontal: 46 * u,
                                  ),
                                  child: Row(
                                    children: [
                                      _art(
                                        tab == 0
                                            ? 'ic_gold_coins'
                                            : 'ic_backpack_gift',
                                        80 * u,
                                      ),
                                      SizedBox(width: 24 * u),
                                      Expanded(
                                        child: FittedBox(
                                          fit: BoxFit.scaleDown,
                                          alignment: Alignment.centerLeft,
                                          child: Text(
                                            tab == 0
                                                ? '${b.coins}'
                                                : '${_bag(b).length}',
                                            key: const Key('wallet-balance'),
                                            style: TextStyle(
                                              fontSize: 80 * u,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                        ),
                                      ),
                                      if (tab == 0)
                                        _pill(
                                          '金币明细',
                                          () => records(false),
                                          u,
                                          184,
                                          72,
                                        ),
                                    ],
                                  ),
                                ),
                        ),
                        Container(
                          decoration: BoxDecoration(
                            color: _walletBg,
                            borderRadius: BorderRadius.vertical(
                              top: Radius.circular(44 * u),
                            ),
                          ),
                          child: switch (tab) {
                            0 => _gold(b, u),
                            1 => _diamonds(b, u),
                            _ => _inventory(b, u),
                          },
                        ),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _pill(
    String label,
    VoidCallback tap,
    double u,
    double width,
    double height, {
    bool hot = false,
  }) => GestureDetector(
    onTap: tap,
    child: Container(
      alignment: Alignment.center,
      width: width * u,
      height: height * u,
      decoration: BoxDecoration(
        color: hot ? null : Colors.white.withValues(alpha: .20),
        gradient: hot
            ? const LinearGradient(
                colors: [Color(0xffbb29d6), Color(0xffff0076)],
              )
            : null,
        borderRadius: BorderRadius.circular(40),
      ),
      child: Text(label, style: TextStyle(fontSize: 35 * u)),
    ),
  );
  Widget _gold(Book b, double u) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(46 * u, 81 * u, 46 * u, 0),
          child: GridView.count(
            padding: EdgeInsets.zero,
            physics: const NeverScrollableScrollPhysics(),
            shrinkWrap: true,
            crossAxisCount: 3,
            crossAxisSpacing: 40 * u,
            mainAxisSpacing: 46 * u,
            childAspectRatio: 302 / 276,
            children: [
              for (final (i, p) in packs.indexed)
                GestureDetector(
                  key: ValueKey('pack-$i'),
                  onTap: () => setState(() => selected = i),
                  child: Container(
                    decoration: BoxDecoration(
                      color: i == selected ? const Color(0xff560c74) : null,
                      borderRadius: BorderRadius.circular(23 * u),
                      border: Border.all(
                        width: (i == selected ? 3 : 1) * u,
                        color: i == selected
                            ? _pinkInk
                            : const Color(0xff504658),
                      ),
                    ),
                    child: Stack(
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            SizedBox(height: 37 * u),
                            SizedBox(
                              height: 70 * u,
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text.rich(
                                  TextSpan(
                                    style: TextStyle(
                                      color: i == selected
                                          ? _pinkInk
                                          : Colors.white,
                                    ),
                                    children: [
                                      TextSpan(
                                        text: '${p.$2 + p.$3}',
                                        style: TextStyle(
                                          fontSize: 60 * u,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      TextSpan(
                                        text: '金币',
                                        style: TextStyle(fontSize: 34 * u),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            SizedBox(height: 16 * u),
                            SizedBox(
                              height: 44 * u,
                              width: double.infinity,
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  '${p.$2}+送${p.$3}',
                                  style: TextStyle(
                                    fontSize: 32 * u,
                                    color: i == selected
                                        ? const Color(0xffff78fa)
                                        : _pinkInk,
                                  ),
                                ),
                              ),
                            ),
                            SizedBox(height: 25 * u),
                            SizedBox(
                              height: 55 * u,
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  '¥${p.$1}',
                                  style: TextStyle(
                                    fontSize: 40 * u,
                                    fontWeight: FontWeight.w500,
                                    color: i == selected
                                        ? _pinkInk
                                        : const Color(0xff9e9a9e),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        if (i == selected)
                          Positioned(
                            right: 0,
                            bottom: 0,
                            child: _art('ic_charge_item_selected', 49 * u),
                          ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
        SizedBox(height: 63 * u),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: 34 * u),
          child: Row(
            children: [
              GestureDetector(
                key: const Key('recharge-agree'),
                behavior: HitTestBehavior.opaque,
                onTap: () => setState(() => agreed = !agreed),
                child: SizedBox(
                  height: 80 * u,
                  child: Row(
                    children: [
                      SizedBox(
                        width: 68 * u,
                        child: Icon(
                          agreed
                              ? Icons.check_circle
                              : Icons.radio_button_unchecked,
                          size: 42 * u,
                          color: agreed ? _pinkInk : Colors.white38,
                        ),
                      ),
                      SizedBox(width: 12 * u),
                      Text(
                        '阅读并同意',
                        style: TextStyle(
                          color: Colors.white54,
                          fontSize: 35 * u,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              GestureDetector(
                onTap: () => _info(context, '用户充值协议'),
                child: Text(
                  '《用户充值协议》',
                  style: TextStyle(color: _pinkInk, fontSize: 35 * u),
                ),
              ),
            ],
          ),
        ),
        SizedBox(height: 45 * u),
        Row(
          children: [
            for (final (i, ch) in channels.indexed)
              Expanded(
                child: Padding(
                  padding: EdgeInsets.only(
                    left: 29 * u,
                    right: i == 2 ? 29 * u : 0,
                  ),
                  child: GestureDetector(
                    onTap: () => pay(ch),
                    child: Container(
                      height: 127 * u,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: const [
                            [Color(0xff1daee1), Color(0xff1193e8)],
                            [Color(0xff3ad164), Color(0xff24ae47)],
                            [Color(0xffab754e), Color(0xff8f4850)],
                          ][i],
                        ),
                        borderRadius: BorderRadius.circular(70 * u),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          _art(
                            [
                              'ic_btn_ali_pay',
                              'ic_btn_wechat_pay',
                              'ic_btn_douyin_pay',
                            ][i],
                            58 * u,
                          ),
                          SizedBox(width: 10 * u),
                          Text('$ch充值', style: TextStyle(fontSize: 40 * u)),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(46 * u, 57 * u, 46 * u, 36 * u),
          child: Text.rich(
            TextSpan(
              children: [
                const TextSpan(
                  text: '温馨提示：\n1. 未成年人禁止充值消费和打赏；\n2. 请勿轻信低价充值、退款等信息，以免上当受骗！\n3. 若充值遇到问题，请联系',
                ),
                WidgetSpan(
                  alignment: PlaceholderAlignment.middle,
                  child: GestureDetector(
                    onTap: () => openCenter(context, '在线客服'),
                    child: Text(
                      '在线客服',
                      style: TextStyle(color: _pinkInk, fontSize: 36 * u),
                    ),
                  ),
                ),
                const TextSpan(text: '。'),
              ],
            ),
            style: TextStyle(
              color: Colors.white,
              fontSize: 36 * u,
              height: 1.47,
            ),
          ),
        ),
        if (b.reserved > 0) _hint('订单已预留 ${b.reserved} 金币'),
      ],
    );
  }

  Widget _diamondHeader(Book b, double u) => Padding(
    padding: EdgeInsets.fromLTRB(46 * u, 17 * u, 46 * u, 0),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            SizedBox(width: 12 * u),
            _art('ic_diamond_pink_16', 46 * u),
            SizedBox(width: 12 * u),
            Text('钻石余额', style: TextStyle(fontSize: 35 * u)),
            const Spacer(),
            _pill('钻石明细', () => records(true), u, 198, 65),
            SizedBox(width: 12 * u),
          ],
        ),
        SizedBox(
          height: 154 * u,
          child: Padding(
            padding: EdgeInsets.only(left: 12 * u),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                '${b.available + b.frozen}',
                style: TextStyle(fontSize: 80 * u, fontWeight: FontWeight.bold),
              ),
            ),
          ),
        ),
        Expanded(
          child: Container(
            padding: EdgeInsets.symmetric(horizontal: 60 * u),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: .19),
              borderRadius: BorderRadius.vertical(top: Radius.circular(24 * u)),
            ),
            child: Column(
              children: [
                Expanded(
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          '可用钻石\n${b.available}${b.available == 0 ? '（0元）' : ''}',
                          style: TextStyle(fontSize: 35 * u),
                        ),
                      ),
                      _pill('兑换金币', amountFocus.requestFocus, u, 210, 65),
                      SizedBox(width: 23 * u),
                      _pill('提现', withdraw, u, 162, 65, hot: true),
                    ],
                  ),
                ),
                Divider(height: 1, color: Colors.white10),
                Expanded(
                  child: Row(
                    children: [
                      Text(
                        '冻结钻石\n${b.frozen}',
                        style: TextStyle(fontSize: 33 * u),
                      ),
                      SizedBox(width: 18 * u),
                      GestureDetector(
                        onTap: () =>
                            _info(context, '冻结钻石', '申请提现后暂时冻结，驳回后原额返还。'),
                        child: Text(
                          '什么是冻结钻石？',
                          style: TextStyle(color: _pinkInk, fontSize: 31 * u),
                        ),
                      ),
                      const Spacer(),
                      GestureDetector(
                        onTap: () => records(true, withdrawals: true),
                        child: Text(
                          '明细>',
                          style: TextStyle(color: _pinkInk, fontSize: 32 * u),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    ),
  );
  Widget _diamonds(Book b, double u) {
    final amount = int.tryParse(exchange.text) ?? 0;
    return Padding(
      padding: EdgeInsets.fromLTRB(46 * u, 57 * u, 46 * u, 40 * u),
      child: Column(
        children: [
          Container(
            height: 118 * u,
            margin: EdgeInsets.only(bottom: 29 * u),
            padding: EdgeInsets.symmetric(horizontal: 46 * u),
            decoration: BoxDecoration(
              color: const Color(0xff281f3e),
              borderRadius: BorderRadius.circular(24 * u),
            ),
            child: Row(
              children: [
                Text('兑换会员', style: TextStyle(fontSize: 40 * u)),
                SizedBox(width: 25 * u),
                Expanded(
                  child: Text(
                    '尊享专属特权',
                    style: TextStyle(fontSize: 35 * u, color: Colors.white38),
                  ),
                ),
                GestureDetector(
                  onTap: () => openCenter(context, '会员中心'),
                  child: Container(
                    width: 146 * u,
                    height: 72 * u,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: _pinkInk,
                      borderRadius: BorderRadius.circular(36 * u),
                    ),
                    child: Text('兑换', style: TextStyle(fontSize: 35 * u)),
                  ),
                ),
              ],
            ),
          ),
          _card([
            Padding(
              padding: EdgeInsets.fromLTRB(58 * u, 31 * u, 58 * u, 52 * u),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('兑换金币', style: TextStyle(fontSize: 43 * u)),
                  SizedBox(height: 40 * u),
                  TextField(
                    controller: exchange,
                    focusNode: amountFocus,
                    keyboardType: TextInputType.number,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(8),
                    ],
                    onChanged: (_) => setState(() {}),
                    style: TextStyle(fontSize: 43 * u),
                    decoration: InputDecoration(
                      fillColor: const Color(0xff392e56),
                      hintText: '输入兑换钻石数量',
                      hintStyle: const TextStyle(color: Colors.white30),
                      isDense: true,
                      constraints: BoxConstraints.tightFor(height: 127 * u),
                      contentPadding: EdgeInsets.symmetric(
                        horizontal: 50 * u,
                        vertical: 32 * u,
                      ),
                      border: OutlineInputBorder(
                        borderSide: BorderSide.none,
                        borderRadius: BorderRadius.circular(40),
                      ),
                      suffixIcon: TextButton(
                        onPressed: () => setState(
                          () => exchange.text = '${b.available ~/ 10 * 10}',
                        ),
                        child: Text(
                          '全部',
                          style: TextStyle(fontSize: 35 * u, color: _pinkInk),
                        ),
                      ),
                    ),
                  ),
                  SizedBox(height: 47 * u),
                  Text(
                    '当前余额 ${b.available}.00 钻石，可兑换 ${amount * 9 ~/ 10}.00 金币\n说明：钻石兑换金币比例为 10:9，不可撤销。',
                    style: TextStyle(
                      color: Colors.white54,
                      fontSize: 36 * u,
                      height: 1.5,
                    ),
                  ),
                  SizedBox(height: 53 * u),
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: _pinkInk,
                      side: const BorderSide(color: _pinkInk),
                      minimumSize: Size(0, 127 * u),
                    ).copyWith(overlayColor: phoneOverlay),
                    onPressed: () async {
                      if (amount < 10 ||
                          amount % 10 != 0 ||
                          amount > b.available) {
                        return notice(context, '请输入不超过余额的 10 的整数倍');
                      }
                      if (await _ask(
                            context,
                            '确认兑换',
                            '消耗 $amount 钻石，兑换 ${amount * 9 ~/ 10} 模拟金币。',
                          ) &&
                          mounted) {
                        final a = ref.read(ledgerProvider.notifier);
                        if (ref.read(ledgerProvider).teen) {
                          return notice(context, '青少年模式下不可兑换');
                        }
                        final ok = a.core
                            ? await a.submit('/wallet/exchanges', {
                                'diamonds': amount,
                              })
                            : a.exchange(amount);
                        if (!mounted) return;
                        if (ok) setState(exchange.clear);
                        notice(
                          context,
                          ok ? '兑换成功' : a.failure ?? '兑换失败，请检查余额或青少年模式',
                        );
                      }
                    },
                    child: Text('确认兑换', style: TextStyle(fontSize: 44 * u)),
                  ),
                ],
              ),
            ),
          ]),
        ],
      ),
    );
  }

  List<FlowItem> _bag(Book b) =>
      b.rows.where((r) => ['装扮商城', '福利中心', '我的花园'].contains(r.detail)).toList();
  Widget _inventory(Book b, double u) => _bag(b).isEmpty
      ? Padding(
          padding: EdgeInsets.only(top: 758 * u),
          child: Center(child: _art('bg_empty', 402 * u)),
        )
      : Column(
          children: [
            for (final item in _bag(b))
              _row(
                item.title,
                sub: item.detail,
                value: b.activeDecoration == item.title ? '已佩戴' : '使用',
                tap: () => ref.read(ledgerProvider.notifier).setValues({
                  '佩戴': b.activeDecoration == item.title ? '' : item.title,
                }),
              ),
          ],
        );
}
