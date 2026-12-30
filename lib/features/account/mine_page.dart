import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/network/api.dart';
import '../../shared/models.dart';
import '../../shared/providers.dart';
import '../../shared/social.dart';
import '../../shared/widgets.dart';
import '../operations/hub.dart';
import '../operations/ledger.dart';
import 'menu_art.dart';
import 'mine_guides.dart';

const _menus = [
  ['我的钱包', '会员中心', '贵族中心', '任务中心', '陪伴师中心', '邀请好友', '装扮商城', '福利中心'],
  [
    '我的等级',
    '亲密榜单',
    '我的守护',
    '我的房间',
    '我的动态',
    '我的花园',
    '我的订单',
    '快捷回复',
    '声音鉴定',
    '我的黑名单',
    '仙盟对决',
  ],
  ['社交礼仪分', '青少年模式', '在线客服', '设置'],
];

void _open(BuildContext context, String label) {
  switch (label) {
    case '我的房间':
      context.push('/mine/rooms');
    case '我的动态':
      context.push('/mine/posts');
    default:
      openCenter(context, label);
  }
}

class MinePage extends ConsumerWidget {
  const MinePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(sessionProvider).user;
    if (user == null) return const SizedBox.shrink();
    final book = ref.watch(ledgerProvider);
    final me = book.profile(user);
    final top = MediaQuery.paddingOf(context).top;
    return LayoutBuilder(
      builder: (context, constraints) {
        // Android reference is 1080 px wide. Only the background and edit control are fixed.
        final u = constraints.maxWidth / 1080;
        final inset = top < 66 * u ? 66 * u : top;
        return ColoredBox(
          color: const Color(0xff140023),
          child: Stack(
            children: [
              Positioned(
                left: 0,
                right: 0,
                top: 0,
                height: 812 * u,
                child: Image.asset(
                  'assets/ui/biz_bg_tab_me_header.webp',
                  fit: BoxFit.fill,
                  excludeFromSemantics: true,
                ),
              ),
              Positioned.fill(
                top: inset + 3 * u,
                child: ListView(
                  key: const PageStorageKey('mine-scroll'),
                  padding: EdgeInsets.only(bottom: 23 * u),
                  children: [
                    _Summary(me, book, u),
                    for (final (index, labels) in _menus.indexed)
                      Padding(
                        padding: EdgeInsets.fromLTRB(
                          46 * u,
                          index == 0 ? 0 : 34 * u,
                          46 * u,
                          0,
                        ),
                        child: _Group(index, labels, u),
                      ),
                    SizedBox(height: 40 * u),
                    Padding(
                      padding: EdgeInsets.symmetric(horizontal: 46 * u),
                      child: MineGuides(u),
                    ),
                  ],
                ),
              ),
              if (useMock)
                Positioned(
                  top: inset + 3 * u,
                  right: 0,
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      key: const Key('mine-edit'),
                      onTap: () => _open(context, '编辑资料'),
                      child: SizedBox(
                        width: 290 * u,
                        height: 138 * u,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            _image('ic_edit_white_16', 46 * u),
                            SizedBox(width: 12 * u),
                            Transform.translate(
                              offset: Offset(0, -6 * u),
                              child: _text('编辑资料', 35 * u),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

Widget _image(String asset, double width, {double? height, Color? color}) =>
    Image.asset(
      'assets/ui/$asset.webp',
      width: width,
      height: height ?? width,
      color: color,
      fit: BoxFit.contain,
      excludeFromSemantics: true,
    );

Widget _text(
  String label,
  double size, {
  Color color = Colors.white,
  FontWeight weight = FontWeight.normal,
}) => Text(
  label,
  maxLines: 1,
  overflow: TextOverflow.ellipsis,
  textScaler: TextScaler.noScaling,
  style: TextStyle(
    fontSize: size,
    height: 1.16,
    color: color,
    fontWeight: weight,
    letterSpacing: 0,
  ),
);

class _Group extends StatelessWidget {
  const _Group(this.index, this.labels, this.u);
  final int index;
  final List<String> labels;
  final double u;
  @override
  Widget build(BuildContext context) {
    final rows = (labels.length + 3) ~/ 4;
    return Material(
      key: ValueKey('mine-group-$index'),
      color: minePanel,
      borderRadius: BorderRadius.circular(29 * u),
      clipBehavior: Clip.antiAlias,
      child: SizedBox(
        height: (26 + rows * 239) * u,
        child: Stack(
          children: [
            for (final (i, name) in labels.indexed)
              Positioned(
                left: (i % 4) * 247 * u,
                top: (17 + (i ~/ 4) * 239) * u,
                width: 247 * u,
                height: 239 * u,
                // The tips extend into the gap between two menu cells.
                child: InkWell(
                  onTap: () => _open(context, name),
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Positioned(
                        left: 66 * u,
                        top: 29 * u,
                        child: MineIcon(const [0, 8, 20][index] + i, u),
                      ),
                      Positioned(
                        left: 0,
                        right: 0,
                        top: 159 * u,
                        height: 50 * u,
                        child: Center(
                          child: Transform.translate(
                            // Android centers the label on integral pixel edges.
                            offset: Offset(name.length.isEven ? .5 * u : 0, 0),
                            child: _text(name, 37 * u, color: mineInk),
                          ),
                        ),
                      ),
                      if (name == '陪伴师中心' || name == '仙盟对决')
                        Positioned(
                          left: 141 * u,
                          top: 29 * u,
                          width: 122 * u,
                          height: 45 * u,
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              Positioned.fill(
                                child: Image.asset(
                                  'assets/ui/biz_ic_me_tip.png',
                                  scale: 1 / u,
                                  fit: BoxFit.fill,
                                  centerSlice: Rect.fromLTRB(
                                    27 * u,
                                    17 * u,
                                    30 * u,
                                    20 * u,
                                  ),
                                  excludeFromSemantics: true,
                                ),
                              ),
                              Padding(
                                padding: EdgeInsets.only(bottom: 11 * u),
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: _text(
                                    name == '陪伴师中心' ? '赚取收益' : '正式开服',
                                    26 * u,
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
          ],
        ),
      ),
    );
  }
}

class _Summary extends ConsumerWidget {
  const _Summary(this.me, this.book, this.u);
  final Profile me;
  final Book book;
  final double u;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final follows = ref.watch(followsProvider);
    final id = me.publicId;
    final male = me.gender != '女生';
    final showVisitors = useMock && !book.on('已读访客');
    final frame = book.activeDecoration;
    void details() => context.push('/user/${me.id}');
    void contacts(int tab) {
      if (!useMock) return notice(context, '暂未接入关系数据');
      if (tab == 2) ref.read(ledgerProvider.notifier).flag('已读访客', true);
      Navigator.of(
        context,
        rootNavigator: true,
      ).push(MaterialPageRoute<void>(builder: (_) => _Relations(tab)));
    }

    Widget counter(String name, int count, int tab) => Semantics(
      button: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => contacts(tab),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (useMock) ...[
              _text('$count', 40 * u, color: mineInk),
              SizedBox(width: 14 * u),
            ],
            _text(name, 32 * u, color: const Color(0x80ffffff)),
          ],
        ),
      ),
    );
    return SizedBox(
      height: 414 * u,
      child: Stack(
        children: [
          Positioned(
            left: 0,
            right: 0,
            top: 109 * u,
            height: 270 * u,
            child: Semantics(
              label: '个人资料',
              button: true,
              child: GestureDetector(
                key: const Key('mine-profile'),
                behavior: HitTestBehavior.opaque,
                onTap: details,
                child: Stack(
                  children: [
                    Positioned(
                      left: 29 * u,
                      top: 0,
                      child: MinePortrait(me.avatar, frame, u),
                    ),
                    Positioned(
                      left: 322 * u,
                      top: 33 * u,
                      width: 691 * u,
                      height: 90 * u,
                      child: Row(
                        children: [
                          Flexible(
                            child: _text(
                              me.name,
                              58 * u,
                              weight: FontWeight.bold,
                            ),
                          ),
                          if (me.verified) ...[
                            SizedBox(width: 12 * u),
                            MineMedal.verified(u),
                          ],
                          if (useMock && !book.on('隐藏贵族等级')) ...[
                            SizedBox(width: 14 * u),
                            MineMedal.noble(u),
                          ],
                          if (useMock && !book.on('隐藏豪气等级')) ...[
                            SizedBox(width: 14 * u),
                            MineMedal.wealth(u, book.wealthLevel),
                          ],
                        ],
                      ),
                    ),
                    Positioned(
                      right: 46 * u,
                      top: 120 * u,
                      child: _image('ic_nav_right_6', 17 * u, height: 32 * u),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            left: 322 * u,
            top: 253 * u,
            height: 40 * u,
            width: 659 * u,
            child: Row(
              children: [
                Container(
                  height: 40 * u,
                  padding: EdgeInsets.symmetric(horizontal: 11 * u),
                  decoration: BoxDecoration(
                    color: male
                        ? const Color(0x224aaaff)
                        : const Color(0x22ff66aa),
                    borderRadius: BorderRadius.circular(20 * u),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _image(male ? 'ic_male_8' : 'ic_female_8', 22 * u),
                      SizedBox(width: 4 * u),
                      _text(
                        '${me.age}',
                        26 * u,
                        color: male
                            ? const Color(0xff91bcff)
                            : const Color(0xffffa3ce),
                      ),
                    ],
                  ),
                ),
                SizedBox(width: 23 * u),
                Flexible(
                  child: GestureDetector(
                    key: const Key('mine-copy-id'),
                    onTap: () async {
                      await Clipboard.setData(ClipboardData(text: id));
                      if (context.mounted) notice(context, '已复制用户ID');
                    },
                    child: Container(
                      height: 40 * u,
                      padding: EdgeInsets.fromLTRB(9 * u, 0, 17 * u, 0),
                      decoration: BoxDecoration(
                        color: Colors.white10,
                        borderRadius: BorderRadius.circular(22 * u),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _image('biz_ic_user_id_11', 31 * u, color: mineInk),
                          SizedBox(width: 14 * u),
                          Flexible(
                            child: _text(id, 26 * u, color: Colors.white70),
                          ),
                          SizedBox(width: 14 * u),
                          _image('biz_ic_copy_9', 26 * u, color: mineInk),
                        ],
                      ),
                    ),
                  ),
                ),
                SizedBox(width: 23 * u),
                GestureDetector(
                  onTap: details,
                  child: Container(
                    padding: EdgeInsets.symmetric(horizontal: 16 * u),
                    decoration: BoxDecoration(
                      color: Colors.white10,
                      borderRadius: BorderRadius.circular(22 * u),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        DecoratedBox(
                          decoration: BoxDecoration(
                            color: me.online
                                ? const Color(0xff53dba8)
                                : Colors.white38,
                            shape: BoxShape.circle,
                          ),
                          child: SizedBox.square(dimension: 14 * u),
                        ),
                        SizedBox(width: 10 * u),
                        _text(
                          me.online ? '在线' : '离线',
                          26 * u,
                          color: Colors.white60,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          Positioned(
            top: 303 * u,
            left: 325 * u,
            width: 687 * u,
            height: 71 * u,
            child: Align(
              alignment: Alignment.centerLeft,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    counter('粉丝', _fans.length, 0),
                    SizedBox(width: 46 * u),
                    counter('关注', follows.length, 1),
                    SizedBox(width: 46 * u),
                    counter('最近来访', 1286, 2),
                  ],
                ),
              ),
            ),
          ),
          if (showVisitors)
            Positioned(
              left: 684 * u,
              top: 265 * u,
              width: 94 * u,
              height: 46 * u,
              child: GestureDetector(
                onTap: () => contacts(2),
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Positioned.fill(
                      child: Image.asset(
                        'assets/ui/p_visitor_count_bubble_bg.png',
                        fit: BoxFit.fill,
                        excludeFromSemantics: true,
                      ),
                    ),
                    Padding(
                      padding: EdgeInsets.only(bottom: 6 * u),
                      child: _text('+128', 26 * u),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

const _fans = {'u1', 'u2', 'u4', 'u5', 'u6'};

class _Relations extends ConsumerWidget {
  const _Relations(this.tab);
  final int tab;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final follows = ref.watch(followsProvider);
    final state = ref.watch(profilesProvider(''));
    return DefaultTabController(
      length: 3,
      initialIndex: tab,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('我的关系'),
          centerTitle: true,
          bottom: const TabBar(
            tabs: [
              Tab(text: '粉丝'),
              Tab(text: '关注'),
              Tab(text: '最近来访'),
            ],
          ),
        ),
        body: Result(state, () => ref.invalidate(profilesProvider('')), (
          people,
        ) {
          Widget list(Iterable<Profile> rows, String empty) {
            if (rows.isEmpty) return Center(child: Text(empty));
            return ListView(
              children: [
                for (final p in rows)
                  ListTile(
                    leading: Avatar(p, size: 49),
                    title: Text(p.name),
                    subtitle: Text(
                      p.bio,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    onTap: () => context.push('/user/${p.id}'),
                    trailing: TextButton(
                      onPressed: () =>
                          ref.read(followsProvider.notifier).toggle(p.id),
                      child: Text(follows.contains(p.id) ? '已关注' : '关注'),
                    ),
                  ),
              ],
            );
          }

          return TabBarView(
            children: [
              list(people.where((p) => _fans.contains(p.id)), '暂无粉丝'),
              list(people.where((p) => follows.contains(p.id)), '暂无关注'),
              list(people, '暂无访客'),
            ],
          );
        }),
      ),
    );
  }
}
