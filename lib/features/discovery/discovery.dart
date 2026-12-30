import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../shared/providers.dart';
import '../../shared/widgets.dart';

import '../../shared/models.dart';
import '../../shared/demo_media.dart';
import 'filter.dart';
import '../operations/ledger.dart';
import 'gift_stage.dart';
import 'frame.dart';
import 'promotion_art.dart';

class HomePage extends ConsumerStatefulWidget {
  const HomePage({super.key});
  @override
  ConsumerState<HomePage> createState() => _HomeState();
}

class _HomeState extends ConsumerState<HomePage> {
  String tab = '精选';
  Map<String, String> filters = initialFilter;
  @override
  Widget build(BuildContext context) {
    final provider = profilesProvider('');
    return DiscoveryFrame(
      refresh: () => ref.refresh(provider.future),
      promotion: const _Promotions(),
      categories: CategoryBar(
        ['精选', '活跃', '新人', '附近', ...filterGroups['技能']!.skip(1)],
        tab,
        (v) => setState(() => tab = v),
        GestureDetector(
          onTap: () async {
            final v = await showFilters(context, filters);
            if (mounted && v != null) setState(() => filters = v);
          },
          child: Row(
            children: [
              const SizedBox(width: 10),
              Image.asset(
                'assets/ui/ic_filter_15.webp',
                width: 16,
                color: Colors.white,
              ),
              const SizedBox(width: 5),
              const Text('筛选', style: TextStyle(fontSize: 13)),
            ],
          ),
        ),
      ),
      body: Result(ref.watch(provider), () => ref.invalidate(provider), (all) {
        if (tab == '精选' &&
            !ref.watch(ledgerProvider.select((b) => b.on('开启个性化推荐', true)))) {
          return RetryView(
            '已关闭个性化推荐',
            () => context.push('/search'),
            label: '搜索用户',
          );
        }
        final items = all.where((p) => matchesProfile(p, tab, filters));
        if (items.isEmpty) {
          return RetryView(
            '暂时没有符合条件的用户',
            () => setState(() {
              filters = initialFilter;
              tab = '精选';
            }),
            label: '恢复默认筛选',
          );
        }
        return Column(children: [for (final p in items) _UserCard(p)]);
      }),
    );
  }
}

class _Promotions extends StatelessWidget {
  const _Promotions();
  @override
  Widget build(BuildContext context) {
    Widget tile(
      String title,
      String subtitle,
      List<Color> colors,
      Widget art,
      VoidCallback tap, {
      bool large = false,
    }) => GestureDetector(
      onTap: tap,
      child: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(colors: colors),
          borderRadius: BorderRadius.circular(12),
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Align(alignment: Alignment.bottomRight, child: art),
            Padding(
              padding: EdgeInsets.only(
                top: large ? 11 : 6,
                left: large ? 11 : 14,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: large ? 19 : 14,
                      fontStyle: large ? FontStyle.italic : FontStyle.normal,
                      height: 1.25,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        subtitle,
                        style: TextStyle(
                          fontSize: large ? 15 : 10,
                          fontWeight: large
                              ? FontWeight.w700
                              : FontWeight.normal,
                          height: 1.5,
                          color: large ? Colors.white : Colors.white70,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
    return Column(
      children: [
        AspectRatio(
          aspectRatio: 988 / 393,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: PageView(
                  children: [
                    tile(
                      '花选APP',
                      '11月平台治理月报',
                      const [Color(0xff437cff), Color(0xff3d64ff)],
                      const Stack(
                        clipBehavior: Clip.none,
                        alignment: Alignment.bottomRight,
                        children: [
                          Positioned(
                            right: 35,
                            bottom: -35,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                gradient: RadialGradient(
                                  colors: [
                                    Color(0xffa4f3ff),
                                    Color(0x008dcdff),
                                  ],
                                ),
                              ),
                              child: SizedBox.square(dimension: 158),
                            ),
                          ),
                          Positioned(
                            right: 120,
                            bottom: 37,
                            child: Icon(
                              Icons.person_pin_outlined,
                              color: Colors.white60,
                              size: 24,
                            ),
                          ),
                          Positioned(
                            right: 12,
                            bottom: 58,
                            child: Icon(
                              Icons.auto_awesome,
                              size: 24,
                              color: Colors.white70,
                            ),
                          ),
                          Padding(
                            padding: EdgeInsets.only(right: 13),
                            child: PromoArt(Promo.shield, size: 94),
                          ),
                        ],
                      ),
                      () => notice(context, '演示活动，暂无详情'),
                      large: true,
                    ),
                    tile(
                      '一起聊天',
                      '交个朋友',
                      const [Color(0xff852595), Color(0xff502050)],
                      const PromoArt(Promo.chat, size: 70),
                      () => context.go('/rooms'),
                      large: true,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: tile(
                        '语音速配',
                        '知心少御\n▶ ━╂━',
                        const [Color(0xff51268e), Color(0xffa932c0)],
                        const Padding(
                          padding: EdgeInsets.only(right: 7),
                          child: Portrait(2, 60),
                        ),
                        () => context.push('/meet'),
                      ),
                    ),
                    const SizedBox(height: 11),
                    Expanded(
                      child: tile(
                        '挑个好声音',
                        '总有声音，让你心动',
                        const [Color(0xff673aff), Color(0xff995bff)],
                        const Padding(
                          padding: EdgeInsets.only(right: 5),
                          child: PromoArt(Promo.microphone, size: 52),
                        ),
                        () => context.push('/search'),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        GestureDetector(
          onTap: () => context.push('/meet'),
          child: Container(
            height: 52,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xff39144e), Color(0xff531677)],
              ),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Image.asset('assets/ui/ic_didi_heart.webp', width: 46),
                const SizedBox(width: 5),
                const Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '滴个陪伴',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          height: 1.3,
                        ),
                      ),
                      Text(
                        '快速响应，专属陪伴触手可及！',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 10, color: Colors.white70),
                      ),
                    ],
                  ),
                ),
                for (int i = 1; i <= 4; i++)
                  Align(widthFactor: .85, child: Portrait(i, 24)),
                const Icon(
                  Icons.chevron_right,
                  size: 18,
                  color: Colors.white54,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _UserCard extends StatefulWidget {
  _UserCard(this.p) : super(key: ValueKey(p.id));
  final Profile p;
  @override
  State<_UserCard> createState() => _UserCardState();
}

class _UserCardState extends State<_UserCard> {
  final portrait = GlobalKey();
  @override
  Widget build(BuildContext context) {
    final p = widget.p;
    final photos = albumFor(p.id);
    final crowned = p.newcomer && photos.isNotEmpty;
    Widget tag(String text, {Color? color, Color? fill}) => Container(
      decoration: BoxDecoration(
        color: fill ?? Colors.white.withValues(alpha: .09),
        borderRadius: BorderRadius.circular(8),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
      child: Text(
        text,
        style: TextStyle(
          color: color ?? Colors.white70,
          fontSize: 10,
          height: 1.25,
        ),
      ),
    );
    return GestureDetector(
      onTap: () => context.push('/user/${p.id}'),
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          gradient: const LinearGradient(
            colors: [Color(0xff200a2c), Color(0xff360f50)],
          ),
        ),
        padding: const EdgeInsets.fromLTRB(10, 10, 10, 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 86,
              height: crowned ? 109 : 89,
              child: Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.bottomCenter,
                children: [
                  if (crowned)
                    Positioned(
                      top: -4,
                      child: CrownedPortrait(
                        p.avatar,
                        diameter: 86,
                        key: portrait,
                      ),
                    )
                  else
                    Positioned(
                      top: 3,
                      child: Avatar(
                        p,
                        size: 82,
                        showOnline: false,
                        key: portrait,
                      ),
                    ),
                  if (p.voiceUrl.isNotEmpty) VoiceButton(p, compact: true),
                ],
              ),
            ),
            const SizedBox(width: 9),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          p.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                            color: p.newcomer
                                ? const Color(0xffffbe3d)
                                : const Color(0xfffb51e6),
                          ),
                        ),
                      ),
                      if (p.verified) ...[
                        const SizedBox(width: 4),
                        tag(
                          '✓ 实名',
                          color: Colors.white,
                          fill: const Color(0xff27bcd4),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 4,
                    runSpacing: 4,
                    children: [
                      tag(
                        '${p.gender == "女生" ? "♀" : "♂"}${p.age}',
                        color: const Color(0xffff82dc),
                      ),
                      if (p.city.isNotEmpty) tag(p.city),
                      if (p.skills.isNotEmpty)
                        for (final s in p.tags) tag(s),
                    ],
                  ),
                  if (p.skills.isNotEmpty) ...[
                    const SizedBox(height: 5),
                    Wrap(
                      spacing: 4,
                      runSpacing: 4,
                      children: [
                        for (final s in p.skills)
                          tag(
                            s,
                            fill: const Color(0xff43195a),
                            color: Colors.white,
                          ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 8),
                  Text(
                    p.bio,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 13, color: Colors.white70),
                  ),
                  if (photos.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    PhotoStrip(photos),
                  ],
                  const SizedBox(height: 9),
                  Text.rich(
                    TextSpan(
                      text: '${p.coinsPerMinute}',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: Color(0xffff82e3),
                      ),
                      children: const [
                        TextSpan(
                          text: ' 金币/分钟',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.normal,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Column(
              children: [
                Text(
                  p.online ? '● 在线' : '○ 离线',
                  style: TextStyle(
                    fontSize: 9,
                    color: p.online ? const Color(0xff8ed998) : dim,
                  ),
                ),
                const SizedBox(height: 11),
                GestureDetector(
                  key: ValueKey('send-flower-${p.id}'),
                  onTap: () =>
                      GiftStage.of(context).direct(p, anchor: portrait),
                  child: Image.asset(
                    'assets/ui/ic_send_flower.webp',
                    width: 32,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class SearchPage extends ConsumerStatefulWidget {
  const SearchPage({super.key});
  @override
  ConsumerState<SearchPage> createState() => _SearchState();
}

class _SearchState extends ConsumerState<SearchPage> {
  final input = TextEditingController();
  String query = '';
  List<String> history = [];
  @override
  void initState() {
    super.initState();
    load();
  }

  String get account => ref.read(sessionProvider).user!.id;
  Future<void> load() async {
    final terms = await ref.read(localProvider).recent(account);
    if (mounted) setState(() => history = terms);
  }

  Future<void> search(String text) async {
    final q = text.trim();
    FocusScope.of(context).unfocus();
    input.text = q;
    setState(() => query = q);
    if (q.isNotEmpty) {
      await ref.read(localProvider).remember(account, q);
      if (mounted) await load();
    }
  }

  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = profilesProvider(query);
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          children: [
            Row(
              children: [
                Expanded(
                  child: Container(
                    key: const Key('search-input-pill'),
                    height: 35,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: .1),
                      borderRadius: BorderRadius.circular(22),
                    ),
                    child: Row(
                      children: [
                        const SizedBox(width: 10),
                        const Icon(Icons.search, size: 17, color: dim),
                        Expanded(
                          child: TextField(
                            autofocus: true,
                            controller: input,
                            maxLength: 30,
                            onSubmitted: search,
                            textInputAction: TextInputAction.search,
                            onChanged: (s) {
                              if (s.isEmpty) setState(() => query = '');
                            },
                            style: const TextStyle(fontSize: 13),
                            decoration: const InputDecoration.collapsed(
                              hintText: '请输入用户ID或昵称',
                              hintStyle: TextStyle(color: dim),
                            ).copyWith(counterText: '', filled: false),
                          ),
                        ),
                        GestureDetector(
                          onTap: () => search(input.text),
                          child: Container(
                            width: 49,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              gradient: highlight,
                              borderRadius: BorderRadius.circular(24),
                            ),
                            child: const Text(
                              '搜索',
                              style: TextStyle(fontSize: 13),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                GestureDetector(
                  onTap: () =>
                      context.canPop() ? context.pop() : context.go('/home'),
                  child: const Text('取消', style: TextStyle(color: dim)),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (query.isEmpty)
              Wrap(
                spacing: 8,
                children: [
                  for (final s in history)
                    ActionChip(label: Text(s), onPressed: () => search(s)),
                ],
              )
            else
              Result(
                ref.watch(provider),
                () => ref.invalidate(provider),
                (all) => Column(
                  children: [
                    for (final p in all) _UserCard(p),
                    Result(
                      ref.watch(roomsProvider),
                      () => ref.invalidate(roomsProvider),
                      (rooms) {
                        final matches = rooms.where(
                          (r) => r.id.toLowerCase() == query.toLowerCase(),
                        );
                        if (matches.isEmpty && all.isEmpty) {
                          return const Text('暂无匹配的用户或房间');
                        }
                        return Column(
                          children: [
                            for (final room in matches)
                              ListTile(
                                leading: Portrait(room.avatar, 46),
                                title: Text(room.title),
                                subtitle: Text(
                                  '房间ID ${room.id} · ${room.participants}人在玩',
                                ),
                                onTap: () => context.push(
                                  '/rooms/${Uri.encodeComponent(room.id)}',
                                ),
                              ),
                          ],
                        );
                      },
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
