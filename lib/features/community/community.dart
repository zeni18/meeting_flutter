import 'dart:async';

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
import '../operations/ledger.dart';

const topics = ['名人堂', '三生石', '晒晒我的花园', '声音交友', '随语'];

final _draftsProvider = Provider.autoDispose<List<Moment>>((ref) {
  final user = ref.watch(sessionProvider).user;
  if (user == null || !useMock) return const [];
  final book = ref.watch(ledgerProvider);
  return [
    for (final entry in book.rows)
      if (entry.kind == 'post' && entry.status != '已驳回')
        Moment(
          id: 'local-${entry.id}',
          author: book.profile(user),
          text: entry.detail,
          createdAt: entry.date,
        ),
  ];
});

class MyPostsPage extends ConsumerWidget {
  const MyPostsPage({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final drafts = ref.watch(_draftsProvider);
    final me = ref.watch(sessionProvider).user?.id;
    return Scaffold(
      appBar: AppBar(title: const Text('我的动态')),
      body: Result(
        ref.watch(momentsProvider),
        () => ref.invalidate(momentsProvider),
        (items) {
          final posts = [...drafts, ...items.where((p) => p.author.id == me)];
          if (posts.isEmpty) {
            return const Center(child: Text('还没有动态，去广场发布第一条吧'));
          }
          return ListView(
            children: [
              for (final p in posts)
                ListTile(
                  leading: Avatar(p.author, size: 44, showOnline: false),
                  title: Text(p.text),
                  subtitle: Text(
                    MaterialLocalizations.of(context)
                        .formatMediumDate(p.createdAt.toLocal()),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class SquarePage extends ConsumerStatefulWidget {
  const SquarePage({super.key});
  @override
  ConsumerState<SquarePage> createState() => _SquareState();
}

class _SquareState extends ConsumerState<SquarePage> {
  int tab = 0;
  String? topic;
  Future<void> publish() async {
    if (!useMock) {
      notice(context, '动态发布暂未接入');
      return;
    }
    String value = '';
    final text = await showModalBottomSheet<String>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      builder: (context) {
        return Padding(
          padding: EdgeInsets.fromLTRB(
            18,
            18,
            18,
            MediaQuery.viewInsetsOf(context).bottom + 22,
          ),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('取消'),
                    ),
                    const Text(
                      '发布动态',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    SocialAction('发布', () {
                      if (value.trim().isNotEmpty) {
                        Navigator.pop(context, value.trim());
                      }
                    }),
                  ],
                ),
                TextField(
                  autofocus: true,
                  onChanged: (s) => value = s,
                  maxLines: 4,
                  maxLength: 300,
                  decoration: const InputDecoration(hintText: '分享此刻的心情…'),
                ),
                const Text(
                  '仅用于本地演示和审核，请勿填写私人信息',
                  style: TextStyle(color: muted, fontSize: 12),
                ),
              ],
            ),
          ),
        );
      },
    );
    if (!mounted || text == null) return;
    final user = ref.read(sessionProvider).user;
    if (user == null) return;
    final ledger = ref.read(ledgerProvider.notifier);
    final submitted = await ledger.ticket('post', '发布动态', text);
    if (!mounted) return;
    if (!submitted) return notice(context, ledger.failure ?? '动态未提交');
    setState(() {
      tab = 0;
      topic = null;
    });
  }

  void interactions() {
    ref.read(unreadProvider.notifier).read('square');
    showModalBottomSheet<void>(
      context: context,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                '互动',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              if (useMock)
                const ListTile(
                  leading: Portrait(2, 42),
                  title: Text('南音'),
                  subtitle: Text('赞了你的动态'),
                )
              else
                const Text('暂无互动'),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final drafts = ref.watch(_draftsProvider);
    final unread = ref.watch(unreadProvider)['square'] ?? 0;
    final following = ref.watch(followsProvider);
    final liked = ref.watch(momentLikesProvider);
    return SocialBackground(
      child: Column(
        children: [
          SocialTabs(
            const ['推荐', '女生', '男生', '关注'],
            tab,
            (i) => setState(() {
              tab = i;
              topic = null;
            }),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    SocialAction(
                      '互动',
                      interactions,
                      icon: Icons.notifications_none_rounded,
                    ),
                    if (unread > 0)
                      Positioned(
                        top: -3,
                        right: -3,
                        child: CountBadge(unread, pink: true),
                      ),
                  ],
                ),
                const SizedBox(width: 12),
                SocialAction('发布', publish, icon: Icons.add_circle_outline),
              ],
            ),
          ),
          Expanded(
            child: Result(
              ref.watch(momentsProvider),
              () => ref.invalidate(momentsProvider),
              (items) {
                final feed = [...drafts, ...items].where((p) {
                  if (topic != null && demoPostExtras[p.id]?.$1 != topic) {
                    return false;
                  }
                  return switch (tab) {
                    1 => p.author.gender == '女生',
                    2 => p.author.gender == '男生',
                    3 => following.contains(p.author.id),
                    _ => true,
                  };
                }).toList();
                return RefreshIndicator(
                  onRefresh: () => ref.refresh(momentsProvider.future),
                  child: ListView(
                    padding: EdgeInsets.zero,
                    physics: const AlwaysScrollableScrollPhysics(),
                    children: [
                      if (tab == 0 && useMock) ...[
                        const _Headline(),
                        SizedBox(
                          height: 34,
                          child: ListView.separated(
                            padding: const EdgeInsets.only(left: 16),
                            scrollDirection: Axis.horizontal,
                            itemCount: topics.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(width: 8),
                            itemBuilder: (context, i) => GestureDetector(
                              onTap: () => setState(
                                () => topic = topic == topics[i]
                                    ? null
                                    : topics[i],
                              ),
                              child: Container(
                                alignment: Alignment.center,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 13,
                                ),
                                decoration: BoxDecoration(
                                  color: topic == topics[i]
                                      ? const Color(0xff6731a4)
                                      : const Color(0xff281e47),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text.rich(
                                  TextSpan(
                                    children: [
                                      const TextSpan(
                                        text: '# ',
                                        style: TextStyle(
                                          fontSize: 17,
                                          color: Color(0xffc073ff),
                                        ),
                                      ),
                                      TextSpan(text: topics[i]),
                                    ],
                                  ),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 13,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                      if (feed.isEmpty)
                        Padding(
                          padding: const EdgeInsets.all(32),
                          child: RetryView(
                            '暂时没有动态',
                            () => setState(() {
                              tab = 0;
                              topic = null;
                            }),
                            label: '查看推荐',
                          ),
                        ),
                      for (final p in feed)
                        _Post(
                          p,
                          liked: liked.contains(p.id),
                          following: following.contains(p.author.id),
                          like: () => ref
                              .read(momentLikesProvider.notifier)
                              .toggle(p.id),
                          follow: () {
                            if (useMock) {
                              ref
                                  .read(followsProvider.notifier)
                                  .toggle(p.author.id);
                            } else {
                              notice(context, '暂未接入关注服务');
                            }
                          },
                        ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _Headline extends StatefulWidget {
  const _Headline();
  @override
  State<_Headline> createState() => _HeadlineState();
}

class _HeadlineState extends State<_Headline> {
  bool liked = false;
  late final Timer timer;
  int remaining = 21903;
  @override
  void initState() {
    super.initState();
    timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (remaining == 0) {
        timer.cancel();
        return;
      }
      setState(() => remaining--);
    });
  }

  @override
  void dispose() {
    timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    Widget person(int id, String name) => Expanded(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Portrait(id, 63),
          const SizedBox(height: 9),
          Text(
            name,
            style: const TextStyle(color: Color(0xffeb54f5), fontSize: 13),
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
    final duration = Duration(seconds: remaining).toString().split('.').first;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: Column(
        children: [
          SizedBox(
            height: 125,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Opacity(
                  opacity: .24,
                  child: Image.asset(
                    'assets/ui/bg_intention_header.webp',
                    width: 190,
                    fit: BoxFit.fitWidth,
                  ),
                ),
                Row(
                  children: [
                    person(8, '橘子汽水'),
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const CrownedPortrait(16, diameter: 79),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Image.asset(
                                  'assets/ui/ic_coin_14.webp',
                                  width: 14,
                                ),
                                const Text(
                                  ' 199999金币',
                                  style: TextStyle(fontSize: 12),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    person(15, '小晴天'),
                  ],
                ),
              ],
            ),
          ),
          Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.topCenter,
            children: [
              Container(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xff2a0e37), Color(0xff311752)],
                  ),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xff74356f)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Image.asset(
                          'assets/ui/ic_intention_header_title.webp',
                          width: 73,
                          semanticLabel: '心意头条',
                        ),
                        const Spacer(),
                        const Icon(Icons.schedule, size: 15),
                        Text(
                          ' $duration',
                          style: const TextStyle(fontSize: 12),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    const Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: '并对TA说：',
                            style: TextStyle(color: Colors.white60),
                          ),
                          TextSpan(
                            text: '愿你走过四季，有花香，有月色，有人陪你听完喜欢的歌。也愿每个平凡的日子，都藏着一点小小的惊喜。',
                          ),
                        ],
                      ),
                      style: TextStyle(fontSize: 16, height: 1.75),
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 6),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black26,
                        borderRadius: BorderRadius.circular(5),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          for (final line in ['今天的日落好美', '一起听歌吗？', '愿好心情天天都在'])
                            Text.rich(
                              TextSpan(
                                children: [
                                  const TextSpan(
                                    text: '晚星：',
                                    style: TextStyle(color: Color(0xffe550f6)),
                                  ),
                                  TextSpan(text: line),
                                ],
                              ),
                              style: const TextStyle(
                                fontSize: 12,
                                color: Colors.white60,
                                height: 1.8,
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Flexible(
                          flex: 8,
                          fit: FlexFit.tight,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: GestureDetector(
                              onTap: () => setState(() => liked = !liked),
                              child: Row(
                                children: [
                                  Icon(
                                    liked
                                        ? Icons.favorite
                                        : Icons.favorite_outline,
                                    size: 21,
                                    color: liked
                                        ? Colors.pinkAccent
                                        : Colors.white60,
                                  ),
                                  const SizedBox(width: 6),
                                  for (int i = 1; i <= 3; i++)
                                    Align(
                                      widthFactor: .76,
                                      child: Portrait(i, 19),
                                    ),
                                  Text(
                                    '  ${liked ? 101 : 100}人点赞',
                                    style: const TextStyle(
                                      color: Colors.white60,
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const Spacer(),
                        Image.asset(
                          'assets/ui/ic_tweet_comment.webp',
                          width: 17,
                        ),
                        const Text(
                          '  4168',
                          style: TextStyle(fontSize: 12, color: Colors.white60),
                        ),
                        const Spacer(),
                        GestureDetector(
                          onTap: () => notice(context, '演示版暂未开放表白'),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              vertical: 5,
                              horizontal: 12,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xff733a87),
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: const Text(
                              '更多表白',
                              style: TextStyle(fontSize: 13),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Positioned(
                top: -9,
                child: IgnorePointer(
                  child: Image.asset(
                    'assets/ui/ic_intention_header.webp',
                    width: 178,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Post extends StatelessWidget {
  const _Post(
    this.post, {
    required this.like,
    required this.follow,
    required this.liked,
    required this.following,
  });
  final Moment post;
  final bool liked, following;
  final VoidCallback like, follow;
  @override
  Widget build(BuildContext context) {
    final author = post.author;
    final local = post.id.startsWith('local-');
    final extra = useMock ? demoPostExtras[post.id] : null;
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.symmetric(vertical: 20),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: Colors.white10)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          GestureDetector(
            onTap: () => local
                ? context.go('/mine')
                : context.push('/user/${author.id}'),
            child: Avatar(author, size: 49, showOnline: false),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Wrap(
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 6,
                        children: [
                          Text(
                            author.name,
                            style: const TextStyle(fontSize: 15),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          if (useMock && !local)
                            Image.asset(
                              'assets/ui/ic_verified_success.webp',
                              height: 13,
                            ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 5),
                            decoration: BoxDecoration(
                              color: Colors.white10,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              '${author.gender == "女生" ? "♀" : "♂"}${author.age}',
                              style: const TextStyle(
                                fontSize: 11,
                                color: accent,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (!local)
                      GestureDetector(
                        onTap: () => showModalBottomSheet<void>(
                          context: context,
                          builder: (context) => SafeArea(
                            child: ListTile(
                              title: Text(following ? '取消关注' : '关注'),
                              onTap: () {
                                Navigator.pop(context);
                                follow();
                              },
                            ),
                          ),
                        ),
                        child: const Icon(
                          Icons.more_horiz,
                          color: Colors.white70,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 7),
                Text.rich(
                  TextSpan(
                    children: [
                      if (extra != null)
                        TextSpan(
                          text: '#${extra.$1} ',
                          style: const TextStyle(color: Color(0xff1facff)),
                        ),
                      TextSpan(text: post.text),
                    ],
                  ),
                  style: const TextStyle(fontSize: 15, height: 1.8),
                ),
                if (extra != null) ...[
                  const SizedBox(height: 10),
                  PhotoStrip([extra.$2], size: 192),
                ],
                Row(
                  children: [
                    Text(
                      TimeOfDay.fromDateTime(post.createdAt.toLocal())
                          .format(context),
                      style: const TextStyle(color: muted, fontSize: 12),
                    ),
                    const Spacer(),
                    IconButton(
                      onPressed: like,
                      icon: Icon(
                        liked ? Icons.favorite : Icons.favorite_border,
                        size: 19,
                        color: liked ? Colors.pinkAccent : muted,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
