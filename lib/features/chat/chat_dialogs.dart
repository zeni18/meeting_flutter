part of 'chat.dart';

const _hot = Color(0xffff409d);
const _plum = Color(0xff534861);

Future<bool> _friendDialog(BuildContext context, Profile p, int me) async {
  final s = _scale(context);
  return await showDialog<bool>(
        context: context,
        builder: (ctx) => Center(
          child: Material(
            color: Colors.transparent,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 300 * s,
                    height: 300 * s,
                    decoration: const BoxDecoration(
                      image: DecorationImage(
                        image: AssetImage('assets/ui/biz_pic_be_friend.webp'),
                        fit: BoxFit.fill,
                      ),
                    ),
                    child: Column(
                      children: [
                        SizedBox(height: 15 * s),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Portrait(me, 60 * s),
                            SizedBox(width: 2 * s),
                            Portrait(p.avatar, 60 * s),
                          ],
                        ),
                        Align(
                          alignment: Alignment.centerRight,
                          child: Padding(
                            padding: EdgeInsets.only(right: 19 * s),
                            child: GestureDetector(
                              onTap: () => _rules(ctx),
                              child: Text(
                                'ⓘ 什么是好友',
                                style: _font(12 * s, _plum),
                              ),
                            ),
                          ),
                        ),
                        SizedBox(height: 6 * s),
                        Text(
                          '与${p.name}结成好友',
                          style: _font(
                            16 * s,
                            _plum,
                          ).copyWith(fontWeight: FontWeight.bold),
                        ),
                        SizedBox(height: 5 * s),
                        Text('解锁免费畅聊、关系标识、专属空间', style: _font(11 * s, _plum)),
                        SizedBox(height: 7 * s),
                        GiftArt(9, 65 * s),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            _image('biz_ic_price', 14 * s),
                            Text(' 模拟礼物 · 不扣费', style: _font(12 * s, _plum)),
                          ],
                        ),
                        SizedBox(height: 12 * s),
                        _pinkButton(
                          '立即加好友',
                          s,
                          () => Navigator.pop(ctx, true),
                          large: true,
                        ),
                      ],
                    ),
                  ),
                  SizedBox(height: 16 * s),
                  IconButton(
                    tooltip: '关闭好友申请',
                    onPressed: () => Navigator.pop(ctx),
                    icon: _image('biz_ic_dialog_close', 24 * s),
                  ),
                ],
              ),
            ),
          ),
        ),
      ) ??
      false;
}

Widget _pinkButton(
  String label,
  double s,
  VoidCallback tap, {
  bool large = false,
}) => GestureDetector(
  onTap: tap,
  child: Container(
    height: (large ? 36 : 28) * s,
    alignment: Alignment.center,
    width: (large ? 130 : 54) * s,
    decoration: BoxDecoration(
      color: _hot,
      borderRadius: BorderRadius.circular(24 * s),
    ),
    child: Text(label, style: _font((large ? 15 : 12) * s, Colors.white)),
  ),
);

Future<void> _callDialog(BuildContext context, Profile p) async {
  final s = _scale(context);
  final services = <String>{'语音聊天', ...p.skills}.toList();
  String service = services.first;
  final proceed = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, update) => Container(
        decoration: BoxDecoration(
          gradient: _dialogGradient,
          borderRadius: BorderRadius.vertical(top: Radius.circular(22 * s)),
        ),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: EdgeInsets.all(20 * s),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Portrait(p.avatar, 52 * s),
                    SizedBox(width: 12 * s),
                    Expanded(child: Text(p.name, style: _font(18 * s))),
                    IconButton(
                      tooltip: '关闭通话',
                      icon: const Icon(Icons.close),
                      onPressed: () => Navigator.pop(ctx),
                    ),
                  ],
                ),
                SizedBox(height: 18 * s),
                Text('选择服务', style: _font(16 * s)),
                SizedBox(height: 10 * s),
                Wrap(
                  spacing: 9 * s,
                  children: [
                    for (final item in services)
                      ChoiceChip(
                        label: Text(item),
                        selected: service == item,
                        onSelected: (_) => update(() => service = item),
                        selectedColor: const Color(0xff7b327e),
                      ),
                  ],
                ),
                const Divider(height: 32, color: Colors.white12),
                Row(
                  children: [
                    Text('服务价格', style: _font(14 * s)),
                    const Spacer(),
                    Text(
                      '${p.coinsPerMinute} 金币/分钟',
                      style: _font(16 * s, _pink),
                    ),
                  ],
                ),
                SizedBox(height: 21 * s),
                GestureDetector(
                  onTap: () => Navigator.pop(ctx, true),
                  child: Container(
                    height: 44 * s,
                    decoration: BoxDecoration(
                      gradient: _buttonGradient,
                      borderRadius: BorderRadius.circular(25 * s),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        _image('ic_heart_call_22', 22 * s),
                        SizedBox(width: 8 * s),
                        Text('立即通话', style: _font(16 * s, Colors.white)),
                      ],
                    ),
                  ),
                ),
                SizedBox(height: 12 * s),
                Center(
                  child: Text(
                    '严禁聊天中出现任何违法违规内容',
                    style: _font(12 * s, Colors.white54),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
  if (proceed == true && context.mounted) {
    await _confirm(
      context,
      '通话演示',
      '已选择「$service」。本地模式不会拨号、打开麦克风或扣费。',
      info: true,
      action: '我知道了',
    );
  }
}

void _rules(BuildContext context) {
  Navigator.push(
    context,
    MaterialPageRoute<void>(builder: (_) => const _WarmthRules()),
  );
}

class _WarmthRules extends StatelessWidget {
  const _WarmthRules();

  @override
  Widget build(BuildContext context) {
    final s = _scale(context);
    const accent = Color(0xffff338b);
    Widget paragraph(String copy) => Padding(
      padding: EdgeInsets.only(top: 5 * s),
      child: Text.rich(
        TextSpan(
          style: _font(13 * s, const Color(0xff222222)).copyWith(height: 1.4),
          children: [
            for (final (i, segment) in copy.split('*').indexed)
              TextSpan(
                text: segment,
                style: i.isOdd ? const TextStyle(color: accent) : null,
              ),
          ],
        ),
      ),
    );
    Widget section(String title, List<String> lines, {Widget? child}) =>
        Container(
          margin: EdgeInsets.fromLTRB(16 * s, 13 * s, 16 * s, 0),
          padding: EdgeInsets.fromLTRB(5 * s, 2 * s, 5 * s, 7 * s),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [accent, Color(0xffffc7e0)],
              stops: [0, .1],
            ),
            borderRadius: BorderRadius.vertical(
              top: Radius.circular(8 * s),
              bottom: Radius.circular(15 * s),
            ),
          ),
          child: Container(
            padding: EdgeInsets.fromLTRB(10 * s, 16 * s, 10 * s, 8 * s),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14 * s),
              gradient: const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xffffd9e6), Colors.white],
                stops: [0, .16],
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    title,
                    maxLines: 1,
                    style: _font(
                      16 * s,
                      accent,
                    ).copyWith(fontWeight: FontWeight.bold),
                  ),
                ),
                SizedBox(height: 6 * s),
                for (final line in lines) paragraph(line),
                ?child,
              ],
            ),
          ),
        );
    return Scaffold(
      backgroundColor: const Color(0xffffd5dc),
      body: Stack(
        children: [
          ListView(
            padding: EdgeInsets.zero,
            children: [
              Image.asset(
                'assets/ui/warm_rules.png',
                semanticLabel: '亲密关系规则说明',
                fit: BoxFit.fitWidth,
              ),
              Padding(
                padding: EdgeInsets.fromLTRB(18 * s, 2 * s, 18 * s, 0),
                child: Text(
                  '陪伴值及亲密度为平台统计，不涉及任何功能和其他相关的引导，严禁利用亲密关系进行任何违法、违规或不良行为，请大家提高警惕，保护自身权益，谨防诈骗！',
                  style: _font(
                    12.85 * s,
                    const Color(0xffff0072),
                  ).copyWith(height: 1.5, fontWeight: FontWeight.bold),
                ),
              ),
              section('一、什么是亲密关系？', const [
                '1. 亲密关系是*见证用户关系的全新互动玩法*，目前的关系有*好友、亲友（知己、闺蜜、基友、兄妹、姐妹）、挚爱CP*；',
                '2. 用户向对方赠送专属亲密礼物发起结成关系邀请，若接收方同意则结成关系成功，若拒绝或24小时内未回应，赠送所花费的礼物金币将全部返回；',
                '3. 所有亲密关系中，*双方同时只能拥有一种亲密关系*；',
                '4. 挚爱CP关系只能与一人绑定，*具有唯一专属特性*，其他关系可以与多人绑定。',
              ]),
              section('二、什么是陪伴值？如何增长陪伴值？', const [
                '陪伴值是体现双方*亲密程度*数值展示，数值越高情谊越深厚，对彼此越重要；*双方每日私信、送礼、通话等互动陪伴*都可以提升陪伴值：',
                '① 双方每发1条私信增加1陪伴值，每日上限100陪伴值',
                '② 双方每通话1分钟增加5陪伴值，每日上限500陪伴值',
                '③ 双方进入同一房间且上麦互动，每满5分钟增加50陪伴值，每日上限500陪伴值',
                '④ 双方每消费1金币增加5陪伴值，每日无上限',
              ]),
              section('三、什么是亲密度？亲密度计算规则是什么？', const [
                '亲密度由双方*最近30天累计的陪伴值确定*，亲密度越高说明双方最近互动越频繁，关系越亲密。',
                '具体亲密度所需的陪伴值如下：',
              ], child: _levels(s)),
              section('四、什么是好友？如何结成好友关系？', const [
                '好友关系是平台内用户之间的*友谊见证*。可在亲密互动面板点「去结成」查看申请。',
                '本地演示仅展示申请流程，陪伴值和温度使用模拟数据，不会发送申请或扣费。',
              ]),
              SizedBox(height: MediaQuery.paddingOf(context).bottom + 24 * s),
            ],
          ),
          SafeArea(
            child: Padding(
              padding: EdgeInsets.all(4 * s),
              child: IconButton(
                tooltip: '返回',
                onPressed: () => Navigator.pop(context),
                icon: _image('ic_nav_back_22', 22 * s),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _levels(double s) {
    const color = Color(0xffff409d);
    const points = [
      5200,
      13140,
      19999,
      52000,
      131400,
      199999,
      999999,
      1999999,
      5200000,
      9999999,
    ];
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 9 * s),
      child: Table(
        border: TableBorder.all(
          color: color,
          width: .6,
          borderRadius: BorderRadius.circular(10 * s),
        ),
        columnWidths: const {1: FlexColumnWidth(2.4), 3: FlexColumnWidth(2.4)},
        defaultVerticalAlignment: TableCellVerticalAlignment.middle,
        children: [
          for (int row = 0; row <= 5; row++)
            TableRow(
              children: [
                for (final index in [row, row + 5])
                  for (final value
                      in row == 0
                          ? ['亲密度', '所需陪伴值（最近30天）']
                          : ['${index * 10}℃', '${points[index - 1]}'])
                    Padding(
                      padding: EdgeInsets.symmetric(vertical: 5 * s),
                      child: Text(
                        value,
                        textAlign: TextAlign.center,
                        style: _font(9.5 * s, color),
                      ),
                    ),
              ],
            ),
        ],
      ),
    );
  }
}

Future<String?> _warmthPanel(
  BuildContext context,
  Profile peer,
  Profile? me,
  int score,
) {
  final s = _scale(context);
  Widget art(String name, double size) => Image.asset(
    'assets/ui/warm_$name.png',
    width: size * s,
    height: size * s,
    excludeFromSemantics: true,
  );
  Widget card(Widget child, {double radius = 15}) => Container(
    decoration: BoxDecoration(
      color: const Color(0xd9ffffff),
      borderRadius: BorderRadius.circular(radius * s),
    ),
    margin: EdgeInsets.only(top: 10 * s),
    child: child,
  );
  return showModalBottomSheet<String>(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    barrierColor: Colors.black.withValues(alpha: .6),
    builder: (ctx) => Container(
      height: MediaQuery.sizeOf(ctx).height * .8,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16 * s)),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xffe3c4fb),
            Color(0xffffe6fa),
            Color(0xfffcd1fa),
            Color(0xfff0dcff),
            Color(0xffefdfff),
          ],
        ),
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(12 * s, 0, 12 * s, 14 * s),
          child: Column(
            children: [
              SizedBox(
                height: 177.5 * s,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Positioned(
                      left: -12 * s,
                      right: -12 * s,
                      top: 0,
                      height: 187.5 * s,
                      child: ClipRRect(
                        borderRadius: BorderRadius.vertical(
                          top: Radius.circular(16 * s),
                        ),
                        child: Image.asset(
                          'assets/ui/warm_sky.png',
                          fit: BoxFit.fill,
                          excludeFromSemantics: true,
                        ),
                      ),
                    ),
                    Positioned(
                      right: 5 * s,
                      top: 14 * s,
                      child: GestureDetector(
                        onTap: () => _rules(ctx),
                        child: Row(
                          children: [
                            Icon(
                              Icons.help_outline,
                              size: 14 * s,
                              color: Colors.black38,
                            ),
                            Text('亲密规则', style: _font(12 * s, Colors.black38)),
                          ],
                        ),
                      ),
                    ),
                    Positioned(
                      left: 9 * s,
                      top: 56 * s,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.baseline,
                            textBaseline: TextBaseline.alphabetic,
                            children: [
                              Text(
                                '1',
                                style: _font(
                                  34 * s,
                                  _hot,
                                ).copyWith(fontWeight: FontWeight.bold),
                              ),
                              Text(' 认识天数', style: _font(12 * s, _plum)),
                            ],
                          ),
                          SizedBox(height: 4 * s),
                          Text.rich(
                            TextSpan(
                              style: _font(11.5 * s, _plum),
                              children: [
                                const TextSpan(text: '亲密度 '),
                                TextSpan(
                                  text: '${(score / 100).toStringAsFixed(2)}℃',
                                  style: _font(13 * s, _hot),
                                ),
                                const TextSpan(text: '  |  陪伴值 '),
                                TextSpan(
                                  text: '$score',
                                  style: _font(13 * s, _hot),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    Positioned(
                      right: 0,
                      top: 42 * s,
                      width: 150 * s,
                      height: 126 * s,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          Positioned(
                            top: 31 * s,
                            child: Row(
                              children: [
                                Portrait(me?.avatar ?? 7, 39 * s),
                                SizedBox(width: 36 * s),
                                Portrait(peer.avatar, 39 * s),
                              ],
                            ),
                          ),
                          Positioned(
                            top: 79 * s,
                            child: Container(
                              width: 144 * s,
                              alignment: Alignment.center,
                              height: 18 * s,
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(15 * s),
                              ),
                              child: Text(
                                '${me?.name ?? "我"}&${peer.name}',
                                style: _font(12 * s, _hot),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              card(
                SizedBox(
                  height: 79 * s,
                  child: Row(
                    children: [
                      for (final entry in [
                        ('午安', 'sun'),
                        ('抱抱', 'hug'),
                        ('火花未点亮', 'fire'),
                        ('陪伴轨迹', 'diary'),
                      ])
                        Expanded(
                          child: GestureDetector(
                            onTap: () => _confirm(
                              ctx,
                              entry.$1,
                              entry.$2 == 'fire' || entry.$2 == 'diary'
                                  ? '更多互动可解锁该功能。'
                                  : '本地演示不会向对方发送互动。',
                              info: true,
                              action: '我知道了',
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                art(entry.$2, 40),
                                SizedBox(height: 9 * s),
                                Text(entry.$1, style: _font(11 * s, _plum)),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              card(
                Container(
                  height: 60 * s,
                  padding: EdgeInsets.fromLTRB(10 * s, 0, 16 * s, 0),
                  child: Row(
                    children: [
                      art('friend', 40),
                      SizedBox(width: 7 * s),
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '结成好友关系',
                              style: _font(
                                14 * s,
                                Colors.black87,
                              ).copyWith(fontWeight: FontWeight.bold),
                            ),
                            SizedBox(height: 4 * s),
                            Text(
                              '结成后解锁免费畅聊、关系标识、专属空间',
                              style: _font(10 * s, _plum),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      _pinkButton('去结成', s, () => Navigator.pop(ctx, '好友')),
                    ],
                  ),
                ),
              ),
              card(
                Padding(
                  padding: EdgeInsets.fromLTRB(16 * s, 13 * s, 13 * s, 10 * s),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          art('chat', 28),
                          SizedBox(width: 7 * s),
                          Text(
                            '亲密互动',
                            style: _font(
                              18 * s,
                              _plum,
                            ).copyWith(fontWeight: FontWeight.bold),
                          ),
                          const Spacer(),
                          Text('今日陪伴值：', style: _font(12 * s, _plum)),
                          Text('$score', style: _font(12 * s, _hot)),
                        ],
                      ),
                      SizedBox(height: 10 * s),
                      for (final task in [
                        ('互发私信', '+1陪伴值/条'),
                        ('语音通话', '+5陪伴值/分钟'),
                        ('互赠礼物', '+5陪伴值/金币'),
                        ('进入同一房间互动', '+50陪伴值/5分钟'),
                      ])
                        SizedBox(
                          height: 56 * s,
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      task.$1,
                                      style: _font(14 * s, Colors.black87),
                                    ),
                                    SizedBox(height: 5 * s),
                                    Text(
                                      task.$2,
                                      style: _font(11 * s, Colors.black54),
                                    ),
                                  ],
                                ),
                              ),
                              _pinkButton(
                                '去完成',
                                s,
                                () => Navigator.pop(ctx, task.$1),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
                radius: 20,
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
