part of 'hub.dart';

const _privacy = {
  '开启勿扰': '',
  '开启进房限制': '开启后，仅限你的亲密好友（好友、亲友、挚交CP）才可进入你创建的房间，同时不在房间列表展示。',
  '开启守护功能': '关闭后将不允许别人成为守护天使',
  '显示守护天使': '关闭后主页守护天使将展示为神秘人',
  '开启个性化推荐': '关闭后将不再推荐今日缘分和用户推荐列表',
  '开启灵感回复推荐': '开启后，将在聊天页面首次回复时提供智能推荐',
};
const _permissions = {
  '权限设置教程': '若您对权限的设置依然存疑，可以看看这个教程哦',
  '允许消息通知': '开启后不错过好友私信和语音通话',
  '允许后台持续运行': '确保不会因耗电限制被系统关掉软件导致无法收到消息和来电提醒',
  '允许后台自启动': '用于软件被系统关掉后可自行启动以确保正常收到消息和来电提醒',
  '允许后台弹出界面': '用于软件在后台时收到来电提醒后自动弹出接听页面',
  '允许锁屏显示': '用于手机锁屏时收到来电提醒后自动弹出接听页面',
  '允许使用悬浮窗': '用于房间最小化和语音通话最小化的悬浮窗功能',
  '允许使用摄像头': '用于帮助你拍摄图片或视频以供设置头像、聊天、发布动态等功能',
  '允许使用麦克风': '用于帮助你进行语音通话或者录制音频以发送语音消息、上传语音介绍等功能',
  '允许存储权限访问': '用于选择和保存本机图片等文件',
};
const _instructions = {
  '检查更新': 'Meeting 1.0.0 · 本地演示构建。当前没有连接更新服务器。',
  '帮助教程': '在「陪伴」中选择技能或发起匹配，从个人主页进入聊天。点击语音通话后选择服务，在「我的订单」查看进度。\n\n想接单可先在陪伴师中心完成三项模拟认证，再提交入驻及技能申请。余额、充值与提现在「我的钱包」查看。',
  '用户协议': '演示使用说明\n仅试用虚拟账号、演示服务和模拟金币，不提供真实交易。请勿提交真实证件、联系方式或付款信息。',
  '隐私政策': '演示数据说明\n资料和偏好保存在本机。启用本地后台联调时，会同步演示工单、消费及审核记录。不会上传身份凭证、录音、照片或密码。请不要输入私人信息。',
  '关于我们': 'Meeting · 语音陪伴\n版本 1.0.0\n当前为本地演示，服务与收益仅用于体验。',
  '权限设置教程': '在设备系统设置中选择「应用 → 本应用 → 权限」，按需授权。各系统的入口可能不同，演示页不会自动申请权限。',
  '陪伴师服务协议': '本地入驻演示\n仅面向成年示例用户。入驻后提交技能、介绍和演示证明，经审核再接单。实际服务时间与资费应提前确认。未通过入驻审核，15 天后可重新申请。',
  '陪伴师行为规范': '提供真实服务说明，尊重隐私。禁止诱导打赏、骚扰、违规内容、站外交易和刷单。可在「我的订单」中发起申诉。',
  '用户充值协议': '本次仅模拟充值，不会打开第三方支付应用或实际扣款。所选套餐的基础金币和赠送金币将共同计入演示余额。不可用于现实交易。',
};
void _info(BuildContext context, String title, [String? message]) {
  showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: _surface,
      title: Text(title),
      content: SingleChildScrollView(
        child: Text(
          message ?? _instructions[title]!,
          style: const TextStyle(height: 1.65),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('我知道了'),
        ),
      ],
    ),
  );
}

Widget _settingList(
  BuildContext context,
  WidgetRef ref,
  String name,
  Book book,
  Ledger a,
) {
  final u = (MediaQuery.sizeOf(context).width / 1080).clamp(.28, .5);
  final privacy = name == '隐私设置';
  final permissions = name == '权限设置';
  const bg = Color(0xff181626);
  const normal = Color(0xff281f3e);
  final groups = permissions
      ? [
          ['权限设置教程'],
          _permissions.keys.skip(1).toList(),
        ]
      : privacy
      ? [
          ['开启勿扰'],
          ['开启进房限制'],
          ['开启守护功能', '显示守护天使'],
          ['开启个性化推荐'],
          ['开启灵感回复推荐'],
        ]
      : useMock
      ? [
          ['账号安全'],
          ['消息通知'],
          ['隐私设置', '消费设置', '权限设置'],
          ['清除缓存'],
          ['检查更新', '帮助教程', '用户协议', '隐私政策', '关于我们'],
          ['退出登录'],
        ]
      : [
          ['退出登录'],
        ];
  Future<void> tap(String s) async {
    if (permissions) {
      if (s == '允许消息通知') return openCenter(context, '消息通知');
      return _info(
        context,
        s,
        s == '权限设置教程'
            ? null
            : '${_permissions[s]}。\n${_instructions["权限设置教程"]}',
      );
    }
    if (privacy) {
      a.flag(s, !book.on(s, s != '开启进房限制' && s != '开启勿扰'));
      return;
    }
    if (s == '退出登录') {
      final session = ref.read(sessionProvider);
      Navigator.of(context).pop();
      try {
        await session.logout();
      } catch (_) {
        if (context.mounted) notice(context, '远程登出失败，已清除本地登录');
      }
    } else if (s == '清除缓存') {
      if (await _ask(context, '清除缓存', '清除内存中的图片缓存，保留消息、钱包、设置和登录状态。')) {
        PaintingBinding.instance.imageCache.clear();
        if (context.mounted) notice(context, '图片缓存已清除');
      }
    } else if (_instructions.containsKey(s)) {
      _info(context, s);
    } else {
      await openCenter(context, s);
    }
  }

  Widget option(String s) {
    final exit = s == '退出登录';
    final on = book.on(s, s != '开启进房限制' && s != '开启勿扰');
    final subtitle = (permissions ? _permissions : _privacy)[s] ?? '';
    final h = permissions
        ? (s == '权限设置教程' || s == '允许消息通知' || s == '允许使用悬浮窗' ? 176 : 237)
        : exit
        ? 173
        : s == '开启进房限制'
        ? 237
        : privacy && _privacy[s]!.isNotEmpty
        ? 176
        : 139;
    return InkWell(
      onTap: () => tap(s),
      child: Container(
        constraints: BoxConstraints(minHeight: h * u),
        child: exit
            ? Center(
                child: Text(
                  s,
                  style: TextStyle(
                    color: const Color(0xffed63fc),
                    fontSize: 45 * u,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              )
            : Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: 46 * u,
                  vertical: 12 * u,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            s,
                            style: TextStyle(
                              color: const Color(0xffeeeeee),
                              fontSize: 40 * u,
                              height: 1.28,
                            ),
                          ),
                          if (subtitle.isNotEmpty)
                            Padding(
                              padding: EdgeInsets.only(
                                top: 5 * u,
                                right: 46 * u,
                              ),
                              child: Text(
                                subtitle,
                                style: TextStyle(
                                  height: 1.45,
                                  color: const Color(0xffa29aac),
                                  fontSize: 35 * u,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    if (permissions && s != '权限设置教程')
                      Padding(
                        padding: EdgeInsets.only(right: 35 * u),
                        child: Text(
                          '去设置',
                          style: TextStyle(
                            color: Colors.white54,
                            fontSize: 40 * u,
                          ),
                        ),
                      ),
                    if (privacy)
                      Semantics(
                        toggled: on,
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 150),
                          alignment: on
                              ? Alignment.centerRight
                              : Alignment.centerLeft,
                          width: 112 * u,
                          height: 65 * u,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(40),
                            color: on ? _pinkInk : const Color(0xffe4e4eb),
                          ),
                          padding: EdgeInsets.all(3 * u),
                          child: const AspectRatio(
                            aspectRatio: 1,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                      )
                    else
                      Icon(
                        Icons.arrow_forward_ios,
                        size: 34 * u,
                        color: Colors.white54,
                      ),
                  ],
                ),
              ),
      ),
    );
  }

  return Scaffold(
    backgroundColor: bg,
    appBar: AppBar(
      backgroundColor: normal,
      centerTitle: true,
      toolbarHeight: 164 * u,
      leadingWidth: 158 * u,
      leading: IconButton(
        tooltip: '返回',
        onPressed: () => Navigator.pop(context),
        icon: _art('ic_nav_back_22', 64 * u),
      ),
      title: Text(
        name,
        style: TextStyle(
          fontSize: 49 * u,
          color: Colors.white,
          fontWeight: FontWeight.w500,
        ),
      ),
    ),
    body: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 540),
        child: ListView(
          padding: EdgeInsets.only(bottom: 36 * u),
          children: [
            for (final g in groups)
              Padding(
                padding: EdgeInsets.only(top: 32 * u),
                child: Material(
                  color: normal,
                  borderRadius: BorderRadius.circular(21 * u),
                  clipBehavior: Clip.antiAlias,
                  child: Column(children: g.map(option).toList()),
                ),
              ),
          ],
        ),
      ),
    ),
  );
}

Widget _spending(BuildContext context, Book book, Ledger a) {
  final u = _pageScale(context);
  Widget heading(String label) => Padding(
    padding: EdgeInsets.fromLTRB(29 * u, 0, 0, 25 * u),
    child: Text(
      label,
      style: TextStyle(
        fontSize: 39 * u,
        height: 1.36,
        color: const Color(0xffe4dcf4),
      ),
    ),
  );
  Widget option(String key, String title, [String? description]) {
    final mode = description == null;
    final value = mode
        ? book.value('提醒方式', '系统通知+弹窗通知')
        : book.number(key) > 0
        ? '${book.number(key)} 金币'
        : '未设置';
    return Padding(
      padding: EdgeInsets.only(bottom: 24 * u),
      child: Material(
        color: const Color(0xff291e3f),
        borderRadius: BorderRadius.circular(24 * u),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () async {
            final v = mode
                ? await _pick(context, key, ['系统通知+弹窗通知', '系统通知', '弹窗通知'])
                : await _input(
                    context,
                    title,
                    digits: true,
                    value: book.value(key),
                    limit: 7,
                    optional: true,
                    help: '单位为金币。留空或填 0 取消设置。今日已打赏 ${book.giftToday} 金币。',
                  );
            if (v != null) a.setValues({key: v});
          },
          child: Container(
            constraints: BoxConstraints(minHeight: (mode ? 207 : 218) * u),
            padding: EdgeInsets.fromLTRB(35 * u, 20 * u, 24 * u, 20 * u),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: TextStyle(
                          fontSize: 42 * u,
                          color: const Color(0xfff4eff9),
                        ),
                      ),
                      if (description != null)
                        Padding(
                          padding: EdgeInsets.only(top: 10 * u),
                          child: Text(
                            description,
                            style: TextStyle(
                              fontSize: 34 * u,
                              height: 1.43,
                              color: const Color(0xffc0b5d3),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                SizedBox(width: 32 * u),
                ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: (mode ? 490 : 222) * u),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      value,
                      style: TextStyle(
                        color: const Color(0xffffd888),
                        fontSize: 39 * u,
                      ),
                    ),
                  ),
                ),
                SizedBox(width: 26 * u),
                Icon(
                  Icons.arrow_forward_ios,
                  size: 36 * u,
                  color: Colors.white70,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  return _webPage(
    context,
    '消费设置',
    [
      heading('礼物打赏限额'),
      option('单日限额', '单日礼物打赏最高金额', '设置后，当天累计礼物消费超过该金额后将赠送失败。'),
      option('单次限额', '单次礼物打赏最高金额', '设置后，单次礼物消费超过该金额后将赠送失败。'),
      SizedBox(height: 27 * u),
      heading('礼物打赏提醒'),
      option('打赏提醒', '单日礼物打赏提醒金额', '设置后，当天累计礼物消费达到该金额后将会收到提醒。'),
      option('提醒方式', '提醒方式'),
    ],
    side: 23,
    start: 202,
    titleY: 102,
  );
}

Widget _preferences(
  BuildContext context,
  WidgetRef ref,
  String name,
  Book book,
  Ledger a,
) {
  void go(String s) => openCenter(context, s);
  final me = ref.watch(sessionProvider).user;
  if (me == null) return const SizedBox.shrink();
  final user = book.profile(me);
  switch (name) {
    case '设置':
    case '隐私设置':
    case '权限设置':
      return _settingList(context, ref, name, book, a);
    case '账号安全':
      return _shell(name, [
        _card([
          _row(
            '更换手机号',
            value: book.value('手机号', '138****0000'),
            tap: () async {
              final n = await _pick(context, '选择模拟绑定号码', [
                '138****0000',
                '139****0021',
              ]);
              if (n != null &&
                  context.mounted &&
                  await _ask(context, '确认换绑', '仅更改示例展示号码，不发送短信或修改实际登录凭证。')) {
                a.setValues({'手机号': n});
              }
            },
          ),
          _row(
            '修改密码',
            value: book.on('密码已更新') ? '已演示修改' : '',
            tap: () async {
              if (await _ask(
                context,
                '修改密码',
                '模拟完成身份验证和密码重置，不收集密码，也不影响登录。',
                yes: '模拟重置',
              )) {
                a.flag('密码已更新', true);
              }
            },
          ),
          _row(
            '实名认证',
            value: book.on('实名认证') ? '已认证' : '未认证',
            tap: () => go('实名认证'),
          ),
          _row('账号申诉', tap: () => _ticket(context, a, '账号申诉', kind: 'appeal')),
        ]),
        _row(
          '注销账号',
          tap: () async {
            if (book.last('security')?.pending == true) {
              notice(context, '注销申请处理中');
              return;
            }
            if (await _ask(
              context,
              '申请注销',
              '仅创建演示审核记录，不会删除实际账号或数据。',
              yes: '提交演示申请',
            )) {
              final ok = await a.ticket('security', '注销账号', '本地演示用户申请注销');
              if (!ok && context.mounted) notice(context, a.failure ?? '申请未提交');
            }
          },
        ),
        if (book.last('security') case final item?) _review(context, ref, item),
        _hint('安全操作为本地演示。账号申诉进度可在「在线客服」中查看。'),
      ]);
    case '消费设置':
      return _spending(context, book, a);
    case '实名认证':
      return _shell(name, [
        _card([
          _row('手机认证', icon: Icons.phone_iphone, value: '已认证'),
          _row(
            '身份信息',
            icon: Icons.badge_outlined,
            value: book.on(name) ? '已认证' : '待认证',
          ),
          _row(
            '人脸活体检测',
            icon: Icons.face_outlined,
            value: book.on(name) ? '已通过' : '待验证',
          ),
        ], shine: true),
        _hint('使用成年模拟账号完成演示，不采集真实姓名、证件号码或人脸。'),
        _cta(
          book.on(name) ? '已完成模拟认证' : '模拟完成认证',
          book.on(name)
              ? null
              : () async {
                  if (await _ask(context, '实名认证', '使用成年示例身份完成本地认证？') &&
                      context.mounted) {
                    a.flag(name, true);
                    Navigator.pop(context);
                  }
                },
        ),
      ]);
    case '声音鉴定':
      final index = book.number('音色编号') % 3;
      return _shell(name, [
        _card([
          const SizedBox(height: 26),
          const Icon(Icons.graphic_eq_rounded, size: 74, color: _pink),
          Center(
            child: _heading(
              book.on(name) ? ['青年音', '温润音', '清亮音'][index] : '发现你的声音特色',
            ),
          ),
          _row(
            '声音样本',
            value: '演示录音',
            trailing: VoiceButton(
              user.copyWith(voiceUrl: 'asset:assets/audio/${index + 1}.wav'),
            ),
          ),
          if (book.on(name)) ...[
            _row('主要音色', value: '66.4%'),
            _row('匹配音色', value: ['御姐音', '少女音', '温御音'][index]),
          ],
        ], shine: true),
        _hint('鉴定结果为示例。不会打开麦克风或上传声音。'),
        _cta(
          book.on(name) ? '重新鉴定' : '开始模拟鉴定',
          () => a.setValues({
            name: '1',
            '音色编号': book.on(name) ? '${index + 1}' : '0',
          }),
        ),
      ]);
    case '青少年模式':
      return _shell(name, [
        const SizedBox(height: 28),
        const Icon(Icons.shield_outlined, size: 74, color: _pink),
        Center(child: _heading('青少年保护模式 · ${book.teen ? "已开启" : "未开启"}')),
        _hint('演示开启后限制充值、打赏、下单、接单、兑换及提现。此处仅演示功能限制，没有真实监护人身份校验。'),
        _cta(book.teen ? '关闭演示模式' : '开启青少年模式', () async {
          if (await _ask(
            context,
            name,
            book.teen ? '确认关闭演示保护？' : '确认开启消费限制？',
          )) {
            a.flag(name, !book.teen);
          }
        }),
      ]);
    case '在线客服':
      return _shell(name, [
        _card([
          _row('账户与认证', tap: () => go('账号安全')),
          _row('充值与提现', tap: () => go('我的钱包')),
          _row('订单申诉', tap: () => go('我的订单')),
        ]),
        _cta('提交问题', () => _ticket(context, a, '客服咨询')),
        _heading('我的工单'),
        if (!book.rows.any(
          (r) => [
            'support',
            'appeal',
            'report',
            'security',
            'post',
          ].contains(r.kind),
        ))
          _hint('暂无工单'),
        for (final item in book.rows.where(
          (r) => [
            'support',
            'appeal',
            'report',
            'security',
            'post',
          ].contains(r.kind),
        ))
          _review(context, ref, item),
      ]);
    default:
      return _ProfileEdit(user);
  }
}

class _ProfileEdit extends ConsumerStatefulWidget {
  const _ProfileEdit(this.user);
  final Profile user;
  @override
  ConsumerState<_ProfileEdit> createState() => _EditState();
}

class _EditState extends ConsumerState<_ProfileEdit> {
  late final photos = ref.read(ledgerProvider).photos;
  late final draft = <String, String>{
    '昵称': widget.user.name,
    '头像': '${widget.user.avatar}',
    '个性签名': widget.user.bio,
    '性别': widget.user.gender,
    '家乡': widget.user.city,
    '职业': ref.read(ledgerProvider).value('职业'),
    '生日': ref.read(ledgerProvider).value('生日'),
  };
  @override
  Widget build(BuildContext context) {
    Future<void> edit(String key) async {
      final value = key == '性别'
          ? await _pick(context, key, ['男生', '女生'])
          : await _input(
              context,
              key,
              value: draft[key]!,
              limit: key == '个性签名' ? 80 : 16,
              optional: key != '昵称',
            );
      if (value != null && mounted) setState(() => draft[key] = value);
    }

    return _shell(
      '编辑资料',
      [
        _heading('基本资料'),
        _card([
          _row(
            '头像',
            trailing: Avatar(
              widget.user.copyWith(avatar: int.parse(draft['头像']!)),
              size: 42,
            ),
            tap: () async {
              final id = await showModalBottomSheet<int>(
                context: context,
                backgroundColor: _surface,
                builder: (ctx) => SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Wrap(
                      spacing: 14,
                      runSpacing: 14,
                      children: [
                        for (var i = 1; i <= 7; i++)
                          InkWell(
                            onTap: () => Navigator.pop(ctx, i),
                            child: Avatar(
                              widget.user.copyWith(avatar: i),
                              size: 56,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              );
              if (id != null && mounted) setState(() => draft['头像'] = '$id');
            },
          ),
          for (final key in ['昵称', '性别'])
            _row(key, value: draft[key], tap: () => edit(key)),
          _row(
            '生日',
            value: draft['生日']!.isEmpty ? '未设置' : draft['生日'],
            tap: () async {
              final now = DateTime.now();
              final chosen = await showDatePicker(
                context: context,
                firstDate: DateTime(1940),
                lastDate: DateTime(now.year - 18, now.month, now.day),
                initialDate:
                    DateTime.tryParse(draft['生日']!) ??
                    DateTime(now.year - widget.user.age, 1, 1),
              );
              if (chosen != null && mounted) {
                setState(() {
                  draft['生日'] = chosen.toString().substring(0, 10);
                  draft['年龄'] =
                      '${now.year - chosen.year - (DateTime(now.year, chosen.month, chosen.day).isAfter(now) ? 1 : 0)}';
                });
              }
            },
          ),
          _row(
            '语音介绍',
            value: widget.user.voiceUrl.isEmpty ? '去鉴定' : '已选示例音频',
            tap: () => openCenter(context, '声音鉴定'),
          ),
        ]),
        _card([
          for (final key in ['家乡', '职业'])
            _row(
              key,
              value: draft[key]!.isEmpty ? '未设置' : draft[key],
              tap: () => edit(key),
            ),
          _row('个人相册', value: '${photos.length}/6'),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
            child: Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                for (final id in photos)
                  InkWell(
                    onTap: () => setState(() => photos.remove(id)),
                    child: Stack(
                      children: [
                        Portrait(id, 60),
                        const Positioned(
                          right: 0,
                          child: Icon(Icons.cancel, size: 19),
                        ),
                      ],
                    ),
                  ),
                if (photos.length < 6)
                  IconButton.filledTonal(
                    tooltip: '添加相册照片',
                    icon: const Icon(Icons.add_photo_alternate_outlined),
                    onPressed: () async {
                      final index = await showModalBottomSheet<int>(
                        context: context,
                        backgroundColor: _surface,
                        builder: (ctx) => SafeArea(
                          child: GridView.count(
                            shrinkWrap: true,
                            crossAxisCount: 4,
                            padding: const EdgeInsets.all(16),
                            children: [
                              for (int id = 1; id <= 16; id++)
                                if (!photos.contains(id))
                                  InkWell(
                                    onTap: () => Navigator.pop(ctx, id),
                                    child: Center(child: Portrait(id, 58)),
                                  ),
                            ],
                          ),
                        ),
                      );
                      if (index != null && mounted) {
                        setState(() => photos.add(index));
                      }
                    },
                  ),
              ],
            ),
          ),
          _row(
            '个性签名',
            value: draft['个性签名']!.isEmpty ? '未设置' : draft['个性签名'],
            tap: () => edit('个性签名'),
          ),
        ]),
        _hint('资料仅在本机演示账户保存，请使用虚构信息。'),
      ],
      actions: [
        TextButton(
          onPressed: () {
            ref.read(ledgerProvider.notifier).setValues({
              ...draft,
              '相册': photos.join(','),
            });
            Navigator.pop(context);
          },
          child: const Text('保存'),
        ),
      ],
    );
  }
}
