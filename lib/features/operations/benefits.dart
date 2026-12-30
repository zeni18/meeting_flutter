part of 'hub.dart';

class _Club extends ConsumerStatefulWidget {
  const _Club(this.name);
  final String name;
  @override
  ConsumerState<_Club> createState() => _ClubState();
}

const _memberGold = Color(0xffffe4ad);
const _memberGradient = LinearGradient(
  colors: [Color(0xffffe6b5), Color(0xffe8c37b)],
);
const _perks = <(String, IconData)>[
  ('免费私信', Icons.sms_rounded),
  ('免费通话卡', Icons.phone_in_talk),
  ('查看访客', Icons.people),
  ('动态头像', Icons.person),
  ('尊贵标识', Icons.diamond_outlined),
  ('专属表情', Icons.sentiment_satisfied_alt),
  ('好友上线通知', Icons.notifications_active),
  ('隐藏访问足迹', Icons.visibility_off),
  ('隐藏豪气等级', Icons.stars),
  ('隐藏贵族等级', Icons.workspace_premium),
  ('隐藏魅力值', Icons.favorite),
  ('隐藏豪气值', Icons.savings),
  ('隐藏收到礼物', Icons.redeem),
  ('隐藏赠送礼物', Icons.card_giftcard),
  ('隐藏珍宝馆', Icons.inventory_2),
  ('在榜单中隐身', Icons.person_off),
  ('敬请期待', Icons.celebration),
];

class _ClubState extends ConsumerState<_Club> {
  int term = 1, channel = 0, tier = 2; // The demo profile starts at 男爵.
  static const months = [1, 3, 12],
      prices = [1200, 2560, 8360],
      fees = ['60.0', '42.7', '34.8'],
      methods = ['钻石', '支付宝', '微信'];
  Future<void> join() async {
    final b = ref.read(ledgerProvider);
    final price = channel == 0 ? prices[term] : 0;
    if (b.available < price) return notice(context, '模拟钻石不足');
    final method = methods[channel];
    if (!await _ask(
          context,
          '模拟开通会员',
          '${months[term]}个月 · ${price == 0 ? "$method模拟支付，不会真实扣款" : "消耗 $price 演示钻石"}',
          yes: '确认开通',
        ) ||
        !mounted) {
      return;
    }
    final latest = ref.read(ledgerProvider);
    if (latest.teen || latest.vip || latest.available < price) {
      return notice(context, '请核对当前会员和钱包状态');
    }
    final a = ref.read(ledgerProvider.notifier);
    if (a.core) {
      final ok = await a.submit('/wallet/purchases', {
        'category': '开通会员',
        'months': months[term],
        'provider': method,
      });
      if (mounted && !ok) {
        notice(context, a.failure ?? '开通失败');
      }
      return;
    }
    a.add(
      'purchase',
      '开通会员',
      '${months[term]}个月 · $method支付',
      amount: price,
      unit: price > 0 ? '钻石' : '',
    );
    a.setValues({
      '会员到期':
          '${DateTime.now().add(Duration(days: months[term] * 30)).millisecondsSinceEpoch}',
    });
  }

  void settings() {
    if (!ref.read(ledgerProvider).vip) {
      return _info(context, '特权设置', '开通后可管理本机演示的会员偏好，到福利中心领取免费通话卡。');
    }
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: _surface,
      builder: (ctx) => Consumer(
        builder: (ctx, ref, _) {
          final b = ref.watch(ledgerProvider);
          return SafeArea(
            child: ListView(
              children: [
                _heading('特权设置'),
                for (final (s, _) in _perks.skip(6).take(10))
                  SwitchListTile(
                    title: Text(s),
                    value: b.on(s),
                    onChanged: (v) =>
                        ref.read(ledgerProvider.notifier).flag(s, v),
                  ),
                _hint('仅保存本机演示偏好，其他用户看不到变化。'),
              ],
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final book = ref.watch(ledgerProvider);
    final u = _pageScale(context);
    final me = ref.watch(sessionProvider).user;
    if (widget.name == '贵族中心') return nobles(book);
    final user = me == null ? null : book.profile(me);
    final active = book.vip;
    const gold = _memberGold;
    return Scaffold(
      backgroundColor: const Color(0xff10101c),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 540),
          child: ListView(
            padding: EdgeInsets.zero,
            children: [
              DecoratedBox(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      Color(0xff542742),
                      Color(0xff1c1b63),
                      Color(0xff0d0021),
                      Color(0xff10101c),
                    ],
                  ),
                ),
                child: SafeArea(
                  bottom: false,
                  child: Stack(
                    children: [
                      Positioned(
                        right: 42 * u,
                        top: 160 * u,
                        child: Icon(
                          Icons.diamond,
                          size: 322 * u,
                          color: const Color(0x503d256c),
                        ),
                      ),
                      Column(
                        children: [
                          SizedBox(
                            width: double.infinity,
                            height: 146 * u,
                            child: Stack(
                              alignment: Alignment.center,
                              children: [
                                Text(
                                  '会员中心',
                                  style: TextStyle(
                                    fontSize: 49 * u,
                                    color: Colors.white,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                Positioned(
                                  bottom: 25 * u,
                                  child: Container(
                                    width: 34 * u,
                                    height: 9 * u,
                                    decoration: BoxDecoration(
                                      color: Colors.white,
                                      borderRadius: BorderRadius.circular(9),
                                    ),
                                  ),
                                ),
                                Positioned(
                                  left: 18 * u,
                                  child: IconButton(
                                    onPressed: () =>
                                        Navigator.maybePop(context),
                                    icon: _art('ic_nav_back_22', 64 * u),
                                  ),
                                ),
                                Positioned(
                                  right: 46 * u,
                                  child: GestureDetector(
                                    onTap: settings,
                                    child: Container(
                                      width: 205 * u,
                                      height: 80 * u,
                                      alignment: Alignment.center,
                                      decoration: BoxDecoration(
                                        border: Border.all(
                                          color: gold,
                                          width: 2 * u,
                                        ),
                                        borderRadius: BorderRadius.circular(48),
                                      ),
                                      child: Text(
                                        '特权设置',
                                        style: TextStyle(
                                          color: gold,
                                          fontSize: 34 * u,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Padding(
                            padding: EdgeInsets.fromLTRB(
                              46 * u,
                              25 * u,
                              46 * u,
                              57 * u,
                            ),
                            child: Row(
                              children: [
                                Portrait(user?.avatar ?? 7, 136 * u),
                                SizedBox(width: 22 * u),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        user?.name ?? '听风的人',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontSize: 43 * u,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      Text(
                                        active
                                            ? '会员有效期至 ${_date(DateTime.fromMillisecondsSinceEpoch(book.number("会员到期"))).substring(0, 10)}'
                                            : '尊贵会员身份，物超所值！',
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontSize: 34 * u,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Container(
                            margin: EdgeInsets.symmetric(horizontal: 46 * u),
                            padding: EdgeInsets.only(
                              top: 52 * u,
                              bottom: 8 * u,
                            ),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(22 * u),
                              gradient: const LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [Color(0xff343331), Color(0xff20201f)],
                              ),
                            ),
                            child: GridView.count(
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              padding: EdgeInsets.zero,
                              crossAxisCount: 4,
                              childAspectRatio: 247 / 215,
                              children: [
                                for (final (s, icon) in _perks)
                                  GestureDetector(
                                    onTap: () => s == '免费通话卡' && active
                                        ? openCenter(context, '福利中心')
                                        : _info(
                                            context,
                                            s,
                                            active
                                                ? '已开通演示会员，可在特权设置查看本地偏好。'
                                                : '开通会员后解锁。此处仅演示权益展示，不会发起真实支付。',
                                          ),
                                    child: Column(
                                      children: [
                                        Container(
                                          width: 100 * u,
                                          height: 100 * u,
                                          decoration: const BoxDecoration(
                                            shape: BoxShape.circle,
                                            gradient: _memberGradient,
                                          ),
                                          child: Icon(
                                            icon,
                                            color: const Color(0xff332b28),
                                            size: 65 * u,
                                          ),
                                        ),
                                        SizedBox(height: 16 * u),
                                        FittedBox(
                                          fit: BoxFit.scaleDown,
                                          child: Text(
                                            s,
                                            style: TextStyle(
                                              fontSize: 33 * u,
                                              color: gold,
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
                    ],
                  ),
                ),
              ),
              Padding(
                padding: EdgeInsets.fromLTRB(46 * u, 39 * u, 46 * u, 58 * u),
                child: Row(
                  children: [
                    for (final (i, ch) in methods.indexed)
                      GestureDetector(
                        onTap: () => setState(() => channel = i),
                        child: Container(
                          alignment: Alignment.center,
                          width: 290 * u,
                          height: 88 * u,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(46),
                            color: i == channel
                                ? const Color(0xff251735)
                                : null,
                          ),
                          child: Opacity(
                            opacity: channel == i ? 1 : .5,
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                _art(
                                  [
                                    'ic_diamond_pink_16',
                                    'ic_btn_ali_pay',
                                    'ic_btn_wechat_pay',
                                  ][i],
                                  46 * u,
                                ),
                                SizedBox(width: 10 * u),
                                Text(
                                  '$ch支付',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 38 * u,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              Padding(
                padding: EdgeInsets.only(left: 46 * u),
                child: Row(
                  children: [
                    for (final (i, m) in months.indexed)
                      GestureDetector(
                        onTap: () => setState(() => term = i),
                        child: Container(
                          width: 248 * u,
                          height: 266 * u,
                          alignment: Alignment.center,
                          margin: EdgeInsets.only(right: 28 * u),
                          decoration: BoxDecoration(
                            color: i == term ? null : const Color(0xff222220),
                            gradient: i == term ? _memberGradient : null,
                            borderRadius: BorderRadius.vertical(
                              top: Radius.circular(24 * u),
                            ),
                          ),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text.rich(
                              TextSpan(
                                children: [
                                  TextSpan(text: '$m个月\n'),
                                  TextSpan(
                                    text: '￥${fees[i]}/月\n',
                                    style: TextStyle(
                                      fontSize: 44 * u,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  TextSpan(
                                    text: '${prices[i]}钻石',
                                    style: TextStyle(
                                      fontSize: 34 * u,
                                      color: i == term
                                          ? Colors.black87
                                          : Colors.white54,
                                    ),
                                  ),
                                ],
                              ),
                              style: TextStyle(
                                fontSize: 41 * u,
                                height: 1.6,
                                color: i == term ? Colors.black87 : gold,
                              ),
                              textAlign: TextAlign.center,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              GestureDetector(
                onTap: book.teen || active ? null : join,
                child: Container(
                  alignment: Alignment.center,
                  margin: EdgeInsets.fromLTRB(52 * u, 40 * u, 52 * u, 29 * u),
                  height: 124 * u,
                  decoration: BoxDecoration(
                    gradient: _memberGradient,
                    borderRadius: BorderRadius.circular(80),
                  ),
                  child: Text(
                    active
                        ? '会员权益生效中'
                        : book.teen
                        ? '青少年模式下不可开通'
                        : '立即开通',
                    style: TextStyle(
                      color: Colors.brown.shade900,
                      fontSize: 45 * u,
                    ),
                  ),
                ),
              ),
              GestureDetector(
                onTap: () => _info(
                  context,
                  '会员服务协议',
                  '仅用于本机模拟，按每月30天演示会员有效期。不收取真实费用，也不会自动续费。',
                ),
                child: Center(
                  child: Text.rich(
                    TextSpan(
                      text: '成为会员即表示同意',
                      children: [
                        const TextSpan(
                          text: '《会员服务协议》',
                          style: TextStyle(color: gold),
                        ),
                      ],
                    ),
                    style: TextStyle(color: Colors.white54, fontSize: 34 * u),
                  ),
                ),
              ),
              SizedBox(height: 34 * u),
            ],
          ),
        ),
      ),
    );
  }

  Widget nobles(Book book) {
    const levels = ['游侠', '骑士', '男爵', '子爵', '伯爵', '侯爵', '公爵'];
    const perks = [
      '贵族图标',
      '贵族头饰',
      '贵族名片',
      '房间气泡',
      '私聊气泡',
      '贵宾席位',
      '贵族礼物',
      '进场特效',
      '贵族座驾',
      '炫彩昵称',
      '贵族表情',
      '升级特效',
      '防跟踪',
      '防拉黑',
      '房间扩容',
      '座位编辑',
      '隐身上线',
      '升级广播',
      '贵族天团',
    ];
    return Scaffold(
      backgroundColor: const Color(0xff100d10),
      appBar: AppBar(
        title: const Text('贵族中心'),
        centerTitle: true,
        backgroundColor: Colors.transparent,
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 540),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final (i, x) in levels.indexed)
                      TextButton(
                        onPressed: () => setState(() => tier = i),
                        child: Text(
                          x,
                          style: TextStyle(
                            color: tier == i ? _memberGold : Colors.white54,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              Container(
                height: 155,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(18),
                  gradient: const LinearGradient(
                    colors: [Color(0xff845431), Color(0xff211513)],
                  ),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(
                      Icons.workspace_premium,
                      size: 62,
                      color: _memberGold,
                    ),
                    Text(
                      '${levels[tier]}\n累计豪气值 ${book.wealthPoints}',
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: _memberGold, height: 1.7),
                    ),
                  ],
                ),
              ),
              _heading('${levels[tier]}特权'),
              GridView.count(
                crossAxisCount: 4,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                childAspectRatio: .92,
                children: [
                  for (final (i, s) in perks.indexed)
                    Opacity(
                      opacity: i >= tier * 3 + 3 ? .35 : 1,
                      child: Column(
                        children: [
                          CircleAvatar(
                            radius: 17,
                            backgroundColor: _memberGold,
                            child: Icon(
                              _perks[i % _perks.length].$2,
                              size: 20,
                              color: Colors.black87,
                            ),
                          ),
                          const SizedBox(height: 9),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              s,
                              style: const TextStyle(
                                fontSize: 12,
                                color: _memberGold,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
              _hint('贵族特权预览 · 等级展示为模拟数据。'),
            ],
          ),
        ),
      ),
    );
  }
}

Widget _tasks(BuildContext context, Book book, Ledger ledger) {
  final u = _pageScale(context);
  final now = DateTime.now();
  final today = _date(now).substring(0, 10);
  final dates = {
    for (final r in book.rows)
      if (r.kind == 'reward' && r.title == '每日签到')
        _date(r.date).substring(0, 10),
  };
  final checked = dates.contains(today);
  var streak = 0;
  while (dates.contains(
    _date(DateTime(now.year, now.month, now.day - streak - (checked ? 0 : 1)))
        .substring(0, 10),
  )) {
    streak++;
  }
  final completed = streak == 0 ? 0 : (streak - 1) % 30 + 1;
  final shown = completed == 30 && !checked ? 0 : completed;
  const accent = Color(0xffdc6602);
  const gradient = LinearGradient(
    colors: [Color(0xffffa021), Color(0xffff135c)],
  );
  const bg = Color(0xffffbb61);
  Widget label(
    String text,
    double size, {
    Color color = accent,
    bool bold = false,
  }) => Text(
    text,
    style: TextStyle(
      fontSize: size * u,
      color: color,
      fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
    ),
  );
  int reward(int n) => n >= 26
      ? 8
      : n >= 23
      ? 7
      : n >= 19
      ? 6
      : n >= 16
      ? 5
      : 2;
  void jump(String path) {
    final router = GoRouter.of(context);
    Navigator.of(
      context,
      rootNavigator: true,
    ).popUntil((route) => route.isFirst);
    router.go(path);
  }

  Future<void> receive(String title, int count) async {
    final day = shown + 1;
    if (ledger.core) {
      final ok = await ledger.submit('/wallet/rewards', {
        'category': title,
        if (title == '心动6个女生')
          'profileIds': [
            for (final entry in book.values.entries)
              if (entry.key.startsWith('欣赏:') && entry.value == today)
                entry.key.substring(3),
          ],
      });
      if (!context.mounted) return;
      if (!ok) return notice(context, ledger.failure ?? '领取失败');
    } else if (!ledger.claimDaily(
      title,
      count,
      checkInDay: title == '每日签到' ? day : null,
    )) {
      return;
    }
    notice(
      context,
      title == '每日签到' && [18, 21, 25, 30].contains(day)
          ? '已领取签到奖励'
          : '已领取 $count 金币',
    );
  }

  Widget daily(
    IconData icon,
    String title,
    String subtitle,
    bool ready,
    int amount,
    VoidCallback tap,
  ) {
    final claimed = book.earnedToday(title);
    return SizedBox(
      height: 145 * u,
      child: Row(
        children: [
          CircleAvatar(
            backgroundColor: const Color(0xffffefcd),
            radius: 56 * u,
            child: Icon(icon, size: 62 * u, color: const Color(0xfff99a38)),
          ),
          SizedBox(width: 24 * u),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: label(title, 39, color: const Color(0xff29202b)),
                ),
                SizedBox(height: 10 * u),
                label(subtitle, 30, color: const Color(0xffdf8d20)),
              ],
            ),
          ),
          GestureDetector(
            onTap: claimed
                ? null
                : ready
                ? () => receive(title, amount)
                : tap,
            child: Container(
              width: 154 * u,
              height: 81 * u,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                gradient: claimed ? null : gradient,
                color: claimed ? Colors.black12 : null,
                borderRadius: BorderRadius.circular(45),
              ),
              child: label(
                claimed
                    ? '已领取'
                    : ready
                    ? '领取'
                    : '去完成',
                34,
                color: Colors.white,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget panel({required Widget child, required Color color}) => Container(
    margin: EdgeInsets.only(left: 46 * u, right: 46 * u, bottom: 45 * u),
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(40 * u),
    ),
    child: child,
  );
  return Scaffold(
    backgroundColor: bg,
    body: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 540),
        child: Stack(
          children: [
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: 1000 * u,
              child: const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0xffff315f), Color(0xffff475a), bg],
                  ),
                ),
              ),
            ),
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: 1000 * u,
              child: const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      Color(0xffff9716),
                      Color(0x00ff9919),
                      Color(0x00ff9919),
                    ],
                  ),
                ),
              ),
            ),
            SafeArea(
              bottom: false,
              child: ListView(
                padding: EdgeInsets.zero,
                children: [
                  SizedBox(
                    height: 280 * u,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        Positioned(
                          left: 8 * u,
                          top: 14 * u,
                          child: IconButton(
                            onPressed: () => Navigator.maybePop(context),
                            icon: _art('ic_nav_back_22', 62 * u),
                          ),
                        ),
                        Positioned(
                          top: 98 * u,
                          child: label(
                            '任务中心',
                            91,
                            color: Colors.white,
                            bold: true,
                          ),
                        ),
                        for (final (x, y, d) in [
                          (134, 146, 62),
                          (288, 57, 39),
                          (948, 163, 43),
                          (893, 261, 54),
                        ])
                          Positioned(
                            left: x * u,
                            top: y * u,
                            child: Transform.rotate(
                              angle: x < 600 ? -.6 : .7,
                              child: _art('ic_gold_coins', d * u),
                            ),
                          ),
                      ],
                    ),
                  ),
                  panel(
                    color: const Color(0xffffedc8),
                    child: Padding(
                      padding: EdgeInsets.all(34 * u),
                      child: Column(
                        children: [
                          label('已连续签到$streak天', 51, bold: true),
                          SizedBox(height: 12 * u),
                          label(
                            '再签${shown < 18 ? 18 - shown : 30 - shown}天，可免费获得${shown < 18 ? 3 : 7}天会员特权',
                            31,
                            color: Colors.black54,
                          ),
                          SizedBox(height: 24 * u),
                          Container(
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(38 * u),
                            ),
                            padding: EdgeInsets.symmetric(
                              horizontal: 56 * u,
                              vertical: 34 * u,
                            ),
                            child: Column(
                              children: [
                                GridView.count(
                                  shrinkWrap: true,
                                  physics: const NeverScrollableScrollPhysics(),
                                  padding: EdgeInsets.zero,
                                  crossAxisCount: 6,
                                  crossAxisSpacing: 19 * u,
                                  mainAxisSpacing: 17 * u,
                                  childAspectRatio: 118 / 147,
                                  children: [
                                    for (var i = 1; i <= 30; i++)
                                      Container(
                                        decoration: BoxDecoration(
                                          color: i <= shown
                                              ? const Color(0xfffff4d5)
                                              : const Color(0xfff7f7f7),
                                          borderRadius: BorderRadius.circular(
                                            12 * u,
                                          ),
                                        ),
                                        child: Column(
                                          mainAxisAlignment:
                                              MainAxisAlignment.center,
                                          children: [
                                            label(
                                              '$i',
                                              34,
                                              color: i <= shown
                                                  ? accent
                                                  : Colors.black54,
                                            ),
                                            SizedBox(height: 6 * u),
                                            SizedBox(
                                              width: 85 * u,
                                              height: 67 * u,
                                              child: Center(
                                                child: i == 21 || i == 25
                                                    ? Icon(
                                                        i == 21
                                                            ? Icons.redeem
                                                            : Icons
                                                                  .directions_car,
                                                        color: i == 21
                                                            ? Colors.deepOrange
                                                            : Colors.teal,
                                                        size: 64 * u,
                                                      )
                                                    : Stack(
                                                        alignment:
                                                            Alignment.center,
                                                        children: [
                                                          if (i == 18 ||
                                                              i == 30)
                                                            const Icon(
                                                              Icons.diamond,
                                                              color: Colors
                                                                  .purpleAccent,
                                                            )
                                                          else
                                                            _art(
                                                              'ic_gold_coins',
                                                              62 * u,
                                                            ),
                                                          if (i <= shown)
                                                            Icon(
                                                              Icons.check,
                                                              color:
                                                                  Colors.white,
                                                              size: 38 * u,
                                                            )
                                                          else
                                                            label(
                                                              '+${i == 18
                                                                  ? 3
                                                                  : i == 30
                                                                  ? 7
                                                                  : reward(i)}',
                                                              29,
                                                              color:
                                                                  Colors.white,
                                                              bold: true,
                                                            ),
                                                        ],
                                                      ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                  ],
                                ),
                                SizedBox(height: 27 * u),
                                GestureDetector(
                                  key: const Key('daily-check-in'),
                                  onTap: checked
                                      ? null
                                      : () =>
                                            receive('每日签到', reward(shown + 1)),
                                  child: Container(
                                    alignment: Alignment.center,
                                    width: 684 * u,
                                    height: 108 * u,
                                    decoration: BoxDecoration(
                                      color: checked
                                          ? const Color(0xffdddddd)
                                          : null,
                                      gradient: checked ? null : gradient,
                                      borderRadius: BorderRadius.circular(54),
                                    ),
                                    child: label(
                                      checked ? '今日已签' : '立即签到',
                                      46,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  panel(
                    color: Colors.white,
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(
                        47 * u,
                        25 * u,
                        47 * u,
                        42 * u,
                      ),
                      child: Column(
                        children: [
                          label('每日任务', 50, bold: true),
                          daily(
                            Icons.photo_camera_front,
                            '发布1条动态',
                            '+2金币',
                            book.rows.any(
                              (r) =>
                                  r.kind == 'post' &&
                                  !r.cancelled &&
                                  sameDay(r.date, now),
                            ),
                            2,
                            () => jump('/square'),
                          ),
                          daily(
                            Icons.favorite,
                            '心动6个女生',
                            '+6金币',
                            book.values.entries
                                    .where(
                                      (e) =>
                                          e.key.startsWith('欣赏:') &&
                                          e.value == today,
                                    )
                                    .length >=
                                6,
                            6,
                            () => jump('/home'),
                          ),
                          daily(
                            Icons.phone_in_talk,
                            '匹配1次语音通话(满1分钟)',
                            '+2金币',
                            book.rows.any(
                              (r) =>
                                  r.kind == 'order' &&
                                  ['已完成', '已结算', '申诉驳回'].contains(r.status) &&
                                  r.detail.contains('/分钟') &&
                                  sameDay(r.date, now),
                            ),
                            2,
                            () => jump('/home'),
                          ),
                          daily(
                            Icons.savings,
                            '邀请好友',
                            '努力一次永久收益',
                            false,
                            0,
                            () => openCenter(context, '邀请好友'),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

Widget _benefits(
  BuildContext context,
  WidgetRef ref,
  String name,
  Book b,
  Ledger a,
) {
  void go(String page) => openCenter(context, page);
  final now = DateTime.now();
  final today = _date(now).substring(0, 10);
  bool claimed(String t) =>
      b.rows.any((r) => r.title == t && sameDay(now, r.date));
  void claim(String title, String reason, int count) {
    if (ref
        .read(ledgerProvider)
        .rows
        .any((r) => r.title == title && sameDay(now, r.date))) {
      return;
    }
    a.add(
      'reward',
      title,
      reason,
      amount: count,
      unit: count == 0 ? '' : '金币',
      status: '已领取',
    );
    notice(context, '已领取$title');
  }

  Widget reward(
    String title,
    String source,
    int coins,
    bool can,
    String route,
  ) => _row(
    title,
    sub: coins > 0 ? '奖励 $coins 金币' : source,
    value: claimed(title)
        ? '已领取'
        : can
        ? '领取'
        : '去完成',
    tap: claimed(title)
        ? null
        : () => can ? claim(title, source, coins) : go(route),
  );
  final spent = b.spent * 5;
  switch (name) {
    case '会员中心':
    case '贵族中心':
      return _Club(name);
    case '任务中心':
      return _tasks(context, b, a);
    case '福利中心':
      return _shell(name, [
        _card([
          _row('领取你的专属福利', icon: Icons.redeem, sub: '会员、等级与活跃奖励，领取后可前往背包查看'),
        ], shine: true),
        _card([
          reward('免费通话卡', name, 0, b.vip, '会员中心'),
          reward(
            '生日礼包',
            name,
            0,
            b.value('生日').length == 10 &&
                b.value('生日').substring(5) == today.substring(5),
            '编辑资料',
          ),
          reward('限定头像框', name, 0, spent >= 500, '我的等级'),
        ]),
        _row(
          '背包',
          tap: () => Navigator.push(
            context,
            MaterialPageRoute<void>(builder: (_) => const WalletPage(tab: 2)),
          ),
        ),
      ]);
    case '装扮商城':
      return _shell(name, [
        _heading('头像框 · 进场座驾 · 气泡'),
        _card([
          for (final (i, sku) in ['星光头像框', '玫瑰气泡', '皇冠头像框', '云朵座驾'].indexed)
            _row(
              sku,
              trailing: GiftArt(8 + i, 42),
              sub: b.ownsDecoration(sku)
                  ? b.activeDecoration == sku
                        ? '已佩戴 · 点击卸下'
                        : '已拥有 · 点击佩戴'
                  : '${(i + 1) * 60} 金币',
              tap: () async {
                final cost = (i + 1) * 60;
                if (b.ownsDecoration(sku)) {
                  a.setValues({'佩戴': b.activeDecoration == sku ? '' : sku});
                  return;
                }
                if (b.teen || b.coins < cost) {
                  return notice(context, '余额不足或处于青少年模式');
                }
                if (!await _ask(context, '购买装扮', '使用 $cost 模拟金币购买$sku？') ||
                    !context.mounted) {
                  return;
                }
                if (a.core) {
                  final ok = await a.submit('/wallet/purchases', {
                    'category': sku,
                  });
                  if (!context.mounted) return;
                  if (!ok) return notice(context, a.failure ?? '购买失败');
                } else {
                  a.add('purchase', sku, name, amount: cost, unit: '金币');
                }
                if (context.mounted) {
                  Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => const WalletPage(tab: 2),
                    ),
                  );
                }
              },
            ),
        ]),
      ]);
    case '邀请好友':
      return _shell(name, [
        _card([
          _row(
            '我的专属邀请码',
            value: 'DEMO-U7',
            icon: Icons.people,
            tap: () async {
              await Clipboard.setData(const ClipboardData(text: 'DEMO-U7'));
              if (context.mounted) notice(context, '演示邀请码已复制');
            },
          ),
          _row('我的邀请积分', value: '${b.number("邀请分")}'),
        ], shine: true),
        _row(
          '邀请积分兑换',
          sub: '每次消耗 10 分，演示奖励 5 金币',
          tap: () async {
            if (b.number('邀请分') < 10) return notice(context, '邀请积分不足');
            if (a.core) {
              final ok = await a.submit('/wallet/rewards', {
                'category': '邀请积分兑换',
              });
              if (!ok && context.mounted) {
                notice(context, a.failure ?? '兑换失败');
              }
              return;
            }
            a.setValues({'邀请分': '${b.number("邀请分") - 10}'});
            a.add('reward', '邀请积分兑换', name, amount: 5, unit: '金币');
          },
        ),
        _cta(
          '模拟好友加入',
          a.core
              ? () async {
                  final ok = await a.submit('/wallet/rewards', {
                    'category': '模拟好友加入',
                  });
                  if (!ok && context.mounted) {
                    notice(context, a.failure ?? '模拟邀请失败');
                  }
                }
              : () => a.setValues({
                  '邀请分': '${b.number("邀请分") + 10}',
                  '邀请数': '${b.number("邀请数") + 1}',
                }),
        ),
        _hint('已邀请 ${b.number("邀请数")} 人 · 只增加模拟人数，不发送邀请。'),
      ]);
    case '我的等级':
    case '社交礼仪分':
      final civ = name == '社交礼仪分';
      return _shell(name, [
        _card([
          _row(
            civ ? '社交礼仪分' : '豪气等级',
            value: civ ? '1000' : '${b.wealthLevel} 级',
            icon: Icons.workspace_premium,
          ),
          _row(
            civ ? '社交权益' : '累计豪气值',
            value: civ ? '19 / 19' : '${b.wealthPoints}',
          ),
        ], shine: true),
        _heading(civ ? '加分规则' : '等级说明'),
        _hint(
          civ ? '规范发言、友善互动、积极举报违规行为。演示账号默认满分。' : '消费 1 金币增加 5 豪气值。等级阈值仅作演示。',
        ),
        _card([
          for (final s
              in civ
                  ? ['修改资料', '发布动态', '公开评论', '语音互动', '进出房间']
                  : [
                      'Lv.1 — Lv.9',
                      'Lv.10 — Lv.19',
                      'Lv.20 — Lv.29',
                      'Lv.30 — Lv.39',
                      'Lv.40 — Lv.49',
                    ])
            _row(s, icon: Icons.stars, value: civ ? '正常' : '豪气等级'),
        ]),
        _row(civ ? '账号申诉' : '福利中心', tap: () => go(civ ? '账号安全' : '福利中心')),
      ]);
    case '我的花园':
      return _shell(name, [
        _card([
          _row(
            '你的花园',
            icon: Icons.local_florist,
            value: '${b.number("花神值")} 花神值',
          ),
          _row(
            '成长奖励',
            sub: '每天可领取一次种子',
            tap: () {
              if (!claimed('花园种子')) {
                claim('花园种子', name, 0);
                a.setValues({'花神值': '${b.number("花神值") + 100}'});
              } else {
                notice(context, '今日已领取');
              }
            },
          ),
        ], shine: true),
        _heading('花园日志'),
        for (final item in b.rows.where((r) => r.detail == name))
          _row(item.title, value: _date(item.date)),
      ]);
    case '亲密榜单':
    case '我的守护':
    case '仙盟对决':
      final guard = name == '我的守护', alliance = name == '仙盟对决';
      return _shell(name, [
        _heading(
          guard
              ? '我守护的 · 守护我的'
              : alliance
              ? '本周仙盟榜'
              : '本周亲密榜',
        ),
        _card([
          for (final (i, s)
              in (alliance ? ['星河', '晚风', '云端'] : ['小满', '南音', '晚星']).indexed)
            _row(
              guard && !b.on('显示守护天使', true) ? '神秘人' : s,
              icon: Icons.auto_awesome,
              value: guard
                  ? (b.on('守护$s') ? '守护中' : '模拟守护')
                  : '${(3 - i) * 520} 积分',
              tap: guard
                  ? () => a.flag('守护$s', !b.on('守护$s'))
                  : () =>
                        _info(context, '榜单说明', '当前为第 ${i + 1} 名，本地榜单仅展示示例排行。'),
            ),
        ]),
        _hint('本地模拟记录，不发起真实互动或消费。'),
      ]);
    default:
      return _shell(name, [_hint('当前仅可用于演示。')]);
  }
}
