import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../core/network/api.dart';
import '../../shared/demo_media.dart';
import '../../shared/models.dart';
import '../../shared/providers.dart';
import '../../shared/social.dart';
import '../../shared/widgets.dart';
import 'gift_stage.dart';
import '../operations/hub.dart';
import '../operations/ledger.dart';

const _bg = Color(0xff140023);

class ProfilePage extends ConsumerWidget {
  const ProfilePage(this.id, {super.key});
  final String id;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final self = ref.watch(sessionProvider).user;
    final mine = self?.id == id;
    final state = mine
        ? AsyncData(ref.watch(ledgerProvider).profile(self!))
        : ref.watch(profileProvider(id));
    return Scaffold(
      backgroundColor: _bg,
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600),
          child: Result(
            state,
            () => ref.invalidate(profileProvider(id)),
            (p) => _Details(p, mine, key: ValueKey(id)),
          ),
        ),
      ),
      floatingActionButton: state.hasValue
          ? null
          : SafeArea(child: BackButton(onPressed: () => _back(context))),
      floatingActionButtonLocation: FloatingActionButtonLocation.startTop,
    );
  }
}

void _back(BuildContext context) =>
    context.canPop() ? context.pop() : context.go('/home');

class _Details extends ConsumerWidget {
  const _Details(this.p, this.mine, {super.key});
  final Profile p;
  final bool mine;
  @override
  Widget build(BuildContext context, WidgetRef ref) => LayoutBuilder(
    builder: (context, box) {
      // The original's 375-unit design uses a 320-unit cover; the intro overlaps its lower fade.
      final u = (box.maxWidth / 375).clamp(.84, 1.2);
      final top = MediaQuery.paddingOf(context).top;
      final bar = 49.5 * u;
      final titleHeight = 48 * u;
      final bottom = MediaQuery.paddingOf(context).bottom;
      final photos = mine ? ref.watch(ledgerProvider).photos : albumFor(p.id);
      return Stack(
        children: [
          CustomScrollView(
            key: const Key('profile-scroll'),
            slivers: [
              SliverAppBar(
                pinned: true,
                automaticallyImplyLeading: false,
                elevation: 0,
                scrolledUnderElevation: 0,
                shadowColor: Colors.transparent,
                backgroundColor: _bg,
                surfaceTintColor: Colors.transparent,
                expandedHeight: 313.5 * u - top,
                toolbarHeight: bar,
                leading: IconButton(
                  tooltip: '返回',
                  icon: Icon(Icons.arrow_back_ios_new, size: 21 * u),
                  onPressed: () => _back(context),
                ),
                centerTitle: true,
                title: Builder(
                  builder: (context) {
                    final settings = context
                        .dependOnInheritedWidgetOfExactType<
                          FlexibleSpaceBarSettings
                        >()!;
                    final show =
                        mine ||
                        settings.currentExtent < settings.minExtent + 58 * u;
                    return show
                        ? Text(
                            mine ? '个人资料' : p.name,
                            style: TextStyle(
                              fontSize: 17 * u,
                              fontWeight: FontWeight.w600,
                            ),
                          )
                        : const SizedBox.shrink();
                  },
                ),
                actions: [
                  IconButton(
                    tooltip: '更多',
                    icon: const Icon(Icons.more_horiz),
                    onPressed: () => _options(context, p, photos),
                  ),
                ],
                flexibleSpace: FlexibleSpaceBar(
                  collapseMode: CollapseMode.pin,
                  background: _Cover(p, u, mine, photos),
                ),
              ),
              SliverToBoxAdapter(child: _Info(p, u, mine)),
              SliverPersistentHeader(
                pinned: true,
                delegate: _FeedHeading(titleHeight),
              ),
              SliverToBoxAdapter(
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minHeight: (box.maxHeight - top - bar - titleHeight).clamp(
                      0.0,
                      double.infinity,
                    ),
                  ),
                  child: Padding(
                    padding: EdgeInsets.only(bottom: bottom + 74 * u),
                    child: Result(
                      ref.watch(momentsProvider),
                      () => ref.invalidate(momentsProvider),
                      (rows) {
                        final posts = rows.where((m) => m.author.id == p.id);
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            for (final m in posts) _MomentView(m, u),
                            if (posts.isEmpty)
                              const Padding(
                                padding: EdgeInsets.all(24),
                                child: Center(
                                  child: Text(
                                    '暂无动态',
                                    style: TextStyle(color: muted),
                                  ),
                                ),
                              ),
                          ],
                        );
                      },
                    ),
                  ),
                ),
              ),
            ],
          ),
          if (!mine)
            Positioned(left: 0, right: 0, bottom: 0, child: _Actions(p.id, u)),
        ],
      );
    },
  );

  void _options(BuildContext context, Profile p, List<int> photos) {
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.copy),
              title: const Text('复制用户ID'),
              onTap: () {
                Navigator.pop(ctx);
                _copyId(context, p);
              },
            ),
            if (photos.isNotEmpty)
              ListTile(
                leading: const Icon(Icons.photo_library_outlined),
                title: const Text('查看相册'),
                onTap: () {
                  Navigator.pop(ctx);
                  openAlbum(context, photos, 0);
                },
              ),
            ListTile(
              title: const Center(child: Text('取消')),
              onTap: () => Navigator.pop(ctx),
            ),
          ],
        ),
      ),
    );
  }
}

Future<void> _copyId(BuildContext context, Profile p) async {
  await Clipboard.setData(ClipboardData(text: p.publicId));
  if (context.mounted) notice(context, '已复制用户ID');
}

class _Cover extends StatefulWidget {
  const _Cover(this.p, this.u, this.mine, this.photos);
  final List<int> photos;
  final Profile p;
  final double u;
  final bool mine;
  @override
  State<_Cover> createState() => _CoverState();
}

class _CoverState extends State<_Cover> {
  int index = 0;
  @override
  Widget build(BuildContext context) {
    final p = widget.p;
    final u = widget.u;
    final pics = useMock ? [p.avatar, ...widget.photos] : <int>[];
    return Stack(
      children: [
        Positioned(
          left: 0,
          right: 0,
          top: 0,
          height: 320 * u,
          child: PageView.builder(
            key: const Key('profile-cover'),
            itemCount: pics.length,
            onPageChanged: (i) => setState(() => index = i),
            itemBuilder: (context, i) => GestureDetector(
              onTap: () => openAlbum(context, pics, i),
              child: ClipRect(
                child: FittedBox(
                  fit: BoxFit.cover,
                  child: DemoPhoto(pics[i], 375, radius: 0),
                ),
              ),
            ),
          ),
        ),
        const Positioned.fill(
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.black12,
                    Colors.transparent,
                    Colors.transparent,
                    _bg,
                    _bg,
                  ],
                  stops: [0, .14, .51, .9, 1],
                ),
              ),
            ),
          ),
        ),
        Positioned(
          left: 10 * u,
          top: 164 * u,
          child: GestureDetector(
            onTap: pics.isEmpty ? null : () => openAlbum(context, pics, 0),
            child: SizedBox.square(
              dimension: 90 * u,
              child: Center(child: Avatar(p, size: 72 * u, showOnline: false)),
            ),
          ),
        ),
        if (useMock &&
            !widget.mine &&
            p.skills.isNotEmpty &&
            p.gender == '女生') ...[
          Positioned(
            left: 113 * u,
            top: 197 * u,
            child: IgnorePointer(
              child: CustomPaint(
                size: Size(46 * u, 22 * u),
                painter: const _Hearts(),
              ),
            ),
          ),
          Positioned(
            left: 155 * u,
            top: 181.5 * u,
            child: GestureDetector(
              onTap: () => notice(context, '守护功能暂未接入'),
              child: Image.asset(
                'assets/ui/biz_ic_user_guardian_cover.webp',
                width: 55 * u,
                semanticLabel: '守护她',
              ),
            ),
          ),
        ],
        if (p.voiceUrl.isNotEmpty)
          Positioned(
            right: 0,
            top: 202 * u,
            child: VoiceButton(p, profileScale: u),
          ),
        Positioned(
          top: 256 * u,
          left: 18 * u,
          right: 10 * u,
          height: 28 * u,
          child: Row(
            children: [
              Flexible(
                child: Text(
                  p.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 17 * u,
                    fontWeight: FontWeight.bold,
                    color: const Color(0xffce21ec),
                  ),
                ),
              ),
              if (p.verified) ...[SizedBox(width: 4 * u), _Verified(u)],
              SizedBox(width: 5.5 * u),
              Container(
                padding: EdgeInsets.symmetric(
                  horizontal: 6 * u,
                  vertical: 1 * u,
                ),
                decoration: BoxDecoration(
                  color: Colors.white24,
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.circle,
                      size: 5 * u,
                      color: p.online ? const Color(0xff62e583) : muted,
                    ),
                    SizedBox(width: 4 * u),
                    Text(
                      p.online ? '在线' : '离线',
                      style: TextStyle(
                        fontSize: 9 * u,
                        color: const Color(0xffeae6ff),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (pics.length > 1)
          Positioned(
            right: 10 * u,
            top: 272 * u,
            child: Row(
              children: [
                for (int i = 0; i < pics.length; i++)
                  Container(
                    width: 6 * u,
                    height: 6 * u,
                    margin: EdgeInsets.only(left: 4 * u),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: i == index ? Colors.white : Colors.white38,
                    ),
                  ),
              ],
            ),
          ),
        Positioned(
          left: 23 * u,
          right: 14 * u,
          top: 286 * u,
          height: 17.5 * u,
          child: Row(
            children: [
              GestureDetector(
                onTap: () => _copyId(context, p),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 12 * u,
                      height: 12 * u,
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.white54,
                      ),
                      child: Image.asset(
                        'assets/ui/biz_ic_user_id_11.webp',
                        color: Colors.white,
                      ),
                    ),
                    SizedBox(width: 6 * u),
                    ConstrainedBox(
                      constraints: BoxConstraints(maxWidth: 90 * u),
                      child: Text(
                        p.publicId,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12 * u,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    SizedBox(width: 5 * u),
                    Icon(
                      Icons.copy_rounded,
                      color: Colors.white70,
                      size: 10 * u,
                    ),
                  ],
                ),
              ),
              if (useMock) ...[
                SizedBox(width: 15 * u),
                Expanded(
                  child: Text(
                    '0 魅力值  0 豪气值  128 粉丝',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11 * u),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _Verified extends StatelessWidget {
  const _Verified(this.u);
  final double u;
  @override
  Widget build(BuildContext context) => Container(
    height: 12 * u,
    padding: EdgeInsets.only(right: 3 * u),
    decoration: BoxDecoration(
      color: const Color(0xff22b8dd),
      borderRadius: BorderRadius.circular(7),
      border: Border.all(color: Colors.white60, width: .6),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Image.asset(
          'assets/ui/biz_ic_verify_16.webp',
          width: 12 * u,
          color: Colors.white,
        ),
        Text(
          '实名',
          style: TextStyle(
            fontWeight: FontWeight.w600,
            fontSize: 8 * u,
            height: 1,
          ),
        ),
      ],
    ),
  );
}

class _Hearts extends CustomPainter {
  const _Hearts();
  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 46);
    final ink = Paint()
      ..color = const Color(0xffcf65cb)
      ..strokeWidth = .9
      ..style = PaintingStyle.stroke;
    canvas.drawPath(
      Path()
        ..moveTo(0, 12)
        ..cubicTo(16, 16, 11, 0, 21, 13)
        ..cubicTo(32, 25, 32, -4, 46, 8),
      ink,
    );
    ink.style = PaintingStyle.fill;
    for (final (x, y, r) in [
      (7.0, 16.0, .4),
      (14.0, 3.0, .8),
      (33.0, 12.0, .5),
    ]) {
      canvas.save();
      canvas.translate(x, y);
      canvas.scale(r);
      canvas.drawPath(
        Path()
          ..moveTo(0, 0)
          ..cubicTo(-6, -4, -2, -6, 0, -4)
          ..cubicTo(3, -7, 5, -3, 0, 0),
        ink,
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_Hearts oldDelegate) => false;
}

class _Info extends ConsumerWidget {
  const _Info(this.p, this.u, this.mine);
  final Profile p;
  final double u;
  final bool mine;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final gifts = ref.watch(directGifts);
    final tags = [
      p.gender == '女生' ? '女' : '男',
      '${p.age}岁',
      if (useMock)
        const ['双子座', '狮子座', '天秤座', '双鱼座', '巨蟹座', '白羊座', '射手座'][p.avatar - 1],
      if (p.city.isNotEmpty) useMock ? 'IP属地：${p.city}' : p.city,
    ];
    Widget label(String icon, String text) => Row(
      children: [
        Image.asset('assets/ui/biz_ic_user_${icon}_12.webp', width: 12 * u),
        SizedBox(width: 5 * u),
        Text(
          text,
          style: TextStyle(
            color: const Color(0xffc0bcd4),
            fontSize: 12 * u,
            height: 1.18,
          ),
        ),
      ],
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          key: const Key('about-card'),
          margin: EdgeInsets.symmetric(horizontal: 10 * u),
          padding: EdgeInsets.fromLTRB(12 * u, 10 * u, 12 * u, 12 * u),
          decoration: _panel(0xff441c4f, 0xff2f2253),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              label(
                'about',
                mine
                    ? '关于我'
                    : p.gender == '女生'
                    ? '关于她'
                    : '关于他',
              ),
              SizedBox(height: 8 * u),
              Wrap(
                spacing: 6 * u,
                runSpacing: 8 * u,
                children: [
                  for (final tag in tags)
                    Container(
                      padding: EdgeInsets.symmetric(
                        horizontal: 6 * u,
                        vertical: 2 * u,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white10,
                        borderRadius: BorderRadius.circular(15),
                      ),
                      child: Text(
                        tag,
                        style: TextStyle(fontSize: 11 * u, height: 1.32),
                      ),
                    ),
                ],
              ),
              SizedBox(height: 12 * u),
              label('quote', '个性签名'),
              SizedBox(height: 8 * u),
              Text(p.bio, style: TextStyle(fontSize: 13 * u, height: 1.17)),
            ],
          ),
        ),
        if (p.skills.isNotEmpty)
          Container(
            key: const Key('skills-card'),
            height: 50 * u,
            margin: EdgeInsets.fromLTRB(10 * u, 10 * u, 10 * u, 0),
            padding: EdgeInsets.only(left: 8 * u),
            decoration: _panel(0xff443065, 0xff2a1b4d),
            child: Row(
              children: [
                Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('技能', style: TextStyle(fontSize: 13 * u)),
                    Text(
                      '共${p.skills.length}个',
                      style: TextStyle(fontSize: 11 * u),
                    ),
                  ],
                ),
                SizedBox(width: 14 * u),
                Expanded(
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          for (final skill in p.skills)
                            Tooltip(
                              message: skill,
                              excludeFromSemantics: true,
                              child: InkWell(
                                onTap: () => serviceOrder(context, p, skill),
                                child: Semantics(
                                  label: skill,
                                  child: SizedBox(
                                    width: 47 * u,
                                    height: 46 * u,
                                    child: Center(child: _SkillIcon(skill, u)),
                                  ),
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
          ),
        if (useMock) ...[
          SizedBox(height: 10 * u),
          SizedBox(
            key: const Key('profile-counters'),
            height: 47 * u,
            child: ListView(
              padding: EdgeInsets.symmetric(horizontal: 10 * u),
              scrollDirection: Axis.horizontal,
              children: [
                for (final (label, count) in [
                  ('收到的礼物', gifts.received[p.id] ?? 0),
                  ('送出的礼物', mine ? gifts.sent : 0),
                  ('座驾', 0),
                  ('好友印象', 15),
                ])
                  GestureDetector(
                    onTap: () =>
                        notice(context, count == 0 ? '暂无$label' : '$label暂未接入'),
                    child: Container(
                      width: 106 * u,
                      margin: EdgeInsets.only(right: 5 * u),
                      padding: EdgeInsets.symmetric(horizontal: 8 * u),
                      decoration: label == '好友印象'
                          ? _panel(0xff68305e, 0xff43204e)
                          : _panel(0xff4b366f, 0xff352358),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(label, style: TextStyle(fontSize: 12 * u)),
                          Row(
                            children: [
                              Text(
                                '$count',
                                style: TextStyle(fontSize: 11 * u),
                              ),
                              Icon(Icons.chevron_right, size: 12 * u),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(11 * u, 15 * u, 10 * u, 14.75 * u),
            child: Row(
              children: [
                Text('亲友', style: TextStyle(fontSize: 15 * u, height: 1.2)),
                SizedBox(width: 5 * u),
                GestureDetector(
                  onTap: () => notice(context, '结成关系后，亲友会显示在这里'),
                  child: Icon(
                    Icons.help_outline,
                    size: 15 * u,
                    color: Colors.white70,
                  ),
                ),
                const Spacer(),
                GestureDetector(
                  onTap: () => notice(context, '结成关系功能暂未接入'),
                  child: Container(
                    padding: EdgeInsets.symmetric(
                      horizontal: 8 * u,
                      vertical: 2 * u,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xff38154c),
                      borderRadius: BorderRadius.circular(15),
                    ),
                    child: Row(
                      children: [
                        Image.asset(
                          'assets/ui/biz_ic_be_friend.webp',
                          width: 14 * u,
                        ),
                        SizedBox(width: 3 * u),
                        Text(
                          '结成关系',
                          style: TextStyle(
                            fontSize: 10 * u,
                            color: const Color(0xffc0bcd4),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          Container(
            key: const Key('relatives-card'),
            height: 70 * u,
            margin: EdgeInsets.symmetric(horizontal: 10 * u),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: const Color(0xff220935),
              border: Border.all(color: Colors.white10, width: .5),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              mine ? '暂无亲友' : '暂无亲友，成为 Ta 的亲友吧',
              style: TextStyle(fontSize: 12 * u, color: Colors.white60),
            ),
          ),
        ],
        SizedBox(height: 10 * u),
      ],
    );
  }
}

BoxDecoration _panel(int start, int end) => BoxDecoration(
  borderRadius: BorderRadius.circular(10),
  gradient: LinearGradient(colors: [Color(start), Color(end)]),
);

class _SkillIcon extends StatelessWidget {
  const _SkillIcon(this.name, this.u);
  final String name;
  final double u;
  @override
  Widget build(BuildContext context) {
    if (name == '私密树洞') {
      Widget bubble(Color a, Color b) => Container(
        width: 24 * u,
        height: 17 * u,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Colors.white, a, b],
          ),
          borderRadius: BorderRadius.circular(5 * u),
        ),
        child: Icon(Icons.favorite, size: 10 * u, color: Colors.white),
      );
      return SizedBox(
        width: 38 * u,
        height: 32 * u,
        child: Stack(
          children: [
            Positioned(
              right: 1,
              bottom: 1,
              child: Transform.rotate(
                angle: .29,
                child: bubble(const Color(0xffa981ff), const Color(0xff783eff)),
              ),
            ),
            Positioned(
              top: 2,
              left: 1,
              child: Transform.rotate(
                angle: -.28,
                child: bubble(const Color(0xffff9ddd), const Color(0xffdc56dd)),
              ),
            ),
          ],
        ),
      );
    }
    final icon = switch (name) {
      '睡前晚安' => Icons.nightlight_round,
      '王者荣耀' => Icons.shield,
      '情感疗愈' => Icons.favorite,
      '全能点唱' => Icons.mic_rounded,
      _ => Icons.sports_esports_rounded,
    };
    return Container(
      width: 30 * u,
      height: 30 * u,
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xff9cedff), Color(0xff776aff), Color(0xffd476ff)],
        ),
      ),
      child: Icon(icon, size: 23 * u, color: const Color(0xffffea99)),
    );
  }
}

class _FeedHeading extends SliverPersistentHeaderDelegate {
  _FeedHeading(this.height);
  final double height;
  @override
  double get maxExtent => height;
  @override
  double get minExtent => height;
  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) => Container(
    alignment: Alignment.centerLeft,
    color: _bg,
    padding: EdgeInsets.only(left: height / 4),
    child: Text(
      '动态',
      style: TextStyle(fontSize: height * .375, fontWeight: FontWeight.bold),
    ),
  );
  @override
  bool shouldRebuild(_FeedHeading oldDelegate) => oldDelegate.height != height;
}

class _MomentView extends ConsumerWidget {
  const _MomentView(this.m, this.u);
  final Moment m;
  final double u;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final extra = useMock ? demoPostExtras[m.id] : null;
    final liked = ref.watch(momentLikesProvider).contains(m.id);
    final time = m.createdAt.toLocal();
    String two(int n) => n.toString().padLeft(2, '0');
    final day = DateUtils.isSameDay(time, DateTime.now())
        ? '今天'
        : '${two(time.month)}-${two(time.day)}';
    return Padding(
      padding: EdgeInsets.fromLTRB(16 * u, 0, 16 * u, 10 * u),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: 32 * u,
            child: Row(
              children: [
                Icon(Icons.schedule, size: 14 * u),
                SizedBox(width: 4 * u),
                Text(
                  '$day ${two(time.hour)}:${two(time.minute)}',
                  style: TextStyle(fontSize: 13 * u),
                ),
                const Spacer(),
                IconButton(
                  tooltip: '动态操作',
                  alignment: Alignment.centerRight,
                  padding: EdgeInsets.zero,
                  icon: const Icon(Icons.more_horiz),
                  onPressed: () => showModalBottomSheet<void>(
                    context: context,
                    builder: (ctx) => SafeArea(
                      child: ListTile(
                        title: const Text('复制动态'),
                        onTap: () {
                          Clipboard.setData(ClipboardData(text: m.text));
                          Navigator.pop(ctx);
                        },
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          SizedBox(height: 7 * u),
          Text.rich(
            TextSpan(
              children: [
                if (extra != null)
                  TextSpan(
                    text: '#${extra.$1} ',
                    style: const TextStyle(color: Color(0xff1facff)),
                  ),
                TextSpan(text: m.text),
              ],
            ),
            style: TextStyle(fontSize: 14 * u, height: 1.5),
          ),
          if (extra != null) ...[
            SizedBox(height: 12 * u),
            PhotoStrip([extra.$2], size: 228 * u),
          ],
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              IconButton(
                tooltip: liked ? '取消点赞' : '点赞',
                onPressed: () =>
                    ref.read(momentLikesProvider.notifier).toggle(m.id),
                icon: Icon(
                  liked ? Icons.favorite : Icons.favorite_border,
                  color: liked ? accent : muted,
                  size: 20 * u,
                ),
              ),
              Text(liked ? '1' : '0', style: const TextStyle(color: muted)),
              IconButton(
                tooltip: '评论',
                onPressed: () => notice(context, '评论暂未接入'),
                icon: Image.asset(
                  'assets/ui/ic_tweet_comment.webp',
                  width: 18 * u,
                ),
              ),
              const Text('0', style: TextStyle(color: muted)),
              IconButton(
                tooltip: '礼物',
                onPressed: () =>
                    GiftStage.of(context).direct(m.author, post: m.id),
                icon: Icon(Icons.card_giftcard, color: muted, size: 20 * u),
              ),
              Text(
                '${ref.watch(directGifts).posts[m.id] ?? 0}',
                style: const TextStyle(color: muted),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Actions extends ConsumerStatefulWidget {
  const _Actions(this.id, this.u);
  final String id;
  final double u;
  @override
  ConsumerState<_Actions> createState() => _ActionsState();
}

class _ActionsState extends ConsumerState<_Actions> {
  bool admired = false;
  @override
  Widget build(BuildContext context) {
    final u = widget.u;
    final id = widget.id;
    final following = ref.watch(followsProvider).contains(id);
    Widget action(
      Widget icon,
      String label,
      VoidCallback tap, {
      bool primary = false,
    }) => Container(
      height: 40 * u,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(32),
        gradient: primary
            ? const LinearGradient(
                colors: [Color(0xfff431ff), Color(0xff7746ff)],
              )
            : null,
        color: primary ? null : const Color(0xff5a1d79),
      ),
      child: TextButton(
        style: TextButton.styleFrom(
          foregroundColor: primary ? Colors.white : const Color(0xffff76de),
          padding: EdgeInsets.symmetric(horizontal: 5 * u),
        ).copyWith(overlayColor: phoneOverlay),
        onPressed: tap,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              icon,
              SizedBox(width: 5 * u),
              Text(
                label,
                style: TextStyle(
                  fontSize: 14 * u,
                  fontWeight: primary ? FontWeight.bold : FontWeight.w400,
                ),
              ),
            ],
          ),
        ),
      ),
    );
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Colors.transparent, _bg, _bg],
          stops: [0, .6, 1],
        ),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.fromLTRB(16 * u, 22 * u, 12 * u, 19.75 * u),
          child: Row(
            children: [
              SizedBox(
                width: 90 * u,
                child: action(
                  Image.asset(
                    'assets/ui/${following ? 'ic_followed_16' : 'ic_follow_16'}.webp',
                    width: 17 * u,
                    color: const Color(0xffff76de),
                  ),
                  following ? '已关注' : '关注',
                  () {
                    if (useMock) {
                      ref.read(followsProvider.notifier).toggle(id);
                    } else {
                      notice(context, '暂未接入关注服务');
                    }
                  },
                ),
              ),
              SizedBox(width: 12 * u),
              SizedBox(
                width: 90 * u,
                child: action(
                  Image.asset(
                    'assets/ui/ic_chat_16.png',
                    width: 17 * u,
                    color: const Color(0xffff76de),
                  ),
                  '聊天',
                  () => context.push('/chat/$id'),
                ),
              ),
              SizedBox(width: 12 * u),
              Expanded(
                child: action(
                  Image.asset(
                    'assets/ui/biz_ic_user_heart_beat_25.webp',
                    width: 21 * u,
                  ),
                  admired ? '已欣赏' : '欣赏',
                  () {
                    if (useMock) {
                      setState(() => admired = !admired);
                      if (admired) {
                        ref.read(ledgerProvider.notifier).setValues({
                          '欣赏:$id': DateTime.now().toIso8601String().substring(
                            0,
                            10,
                          ),
                        });
                      }
                    } else {
                      notice(context, '暂未接入欣赏服务');
                    }
                  },
                  primary: true,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
