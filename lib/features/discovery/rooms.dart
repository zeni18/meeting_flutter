import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../shared/models.dart';
import '../../shared/providers.dart';
import '../../shared/widgets.dart';
import 'frame.dart';
import 'live_room.dart';
import 'promotion_art.dart';

const _entries = [
  ('一起聊天', '交个朋友', Promo.chat, 0xff9729a4, 0xff452447),
  ('一起K歌', '在线KTV', Promo.karaoke, 0xffb03776, 0xff802048),
  ('一起玩游戏', '快速组队', Promo.games, 0xff5795dd, 0xff592394),
  ('桌球', '欢乐碰撞', Promo.billiards, 0xff278e77, 0xff185441),
  ('方块大师', '经典怀旧', Promo.blocks, 0xff3264a2, 0xff235278),
  ('合成大西瓜', '专门解压', Promo.melon, 0xff13b7c6, 0xff0794b1),
];

class RoomPage extends ConsumerStatefulWidget {
  const RoomPage({super.key});
  @override
  ConsumerState<RoomPage> createState() => _RoomState();
}

class _RoomState extends ConsumerState<RoomPage> {
  String filter = '热门';
  void select(String next) =>
      setState(() => filter = next == filter ? '热门' : next);
  bool matches(Lounge r, Map<String, bool> favorites) => switch (filter) {
    '热门' => true,
    '游戏' => r.playing || _entries.skip(2).any((e) => e.$1 == r.category),
    '好友在玩' => r.friends,
    '收藏' => favorites[r.id] ?? r.favorite,
    '我的房间' => r.owned,
    _ => filter == r.category,
  };
  @override
  Widget build(BuildContext context) => DiscoveryFrame(
    refresh: () => ref.refresh(roomsProvider.future),
    promotion: GridView.count(
      shrinkWrap: true,
      primary: false,
      physics: const NeverScrollableScrollPhysics(),
      padding: EdgeInsets.zero,
      crossAxisCount: 3,
      mainAxisSpacing: 8,
      crossAxisSpacing: 9,
      childAspectRatio: 2.18,
      children: [
        for (final entry in _entries)
          GestureDetector(
            onTap: () => select(entry.$1),
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
                border: filter == entry.$1
                    ? Border.all(color: Colors.white)
                    : null,
                gradient: LinearGradient(
                  colors: [Color(entry.$4), Color(entry.$5)],
                ),
              ),
              child: Stack(
                children: [
                  Positioned(right: 3, bottom: 0, child: PromoArt(entry.$3)),
                  Positioned(
                    top: 5,
                    left: 6,
                    right: 3,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          entry.$1,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          entry.$2,
                          style: const TextStyle(
                            fontSize: 10,
                            color: Colors.white60,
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
    categories: CategoryBar(
      const ['热门', '游戏', '好友在玩', '收藏'],
      filter,
      select,
      height: 49,
      GestureDetector(
        onTap: () => select('我的房间'),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
          decoration: BoxDecoration(
            color: filter == '我的房间'
                ? const Color(0xffa541bb)
                : const Color(0xff562473),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Row(
            children: [
              Image.asset('assets/ui/ic_home_my_room.webp', width: 13),
              const SizedBox(width: 4),
              const Text('我的房间', style: TextStyle(fontSize: 12)),
            ],
          ),
        ),
      ),
    ),
    body: Result(
      ref.watch(roomsProvider),
      () => ref.invalidate(roomsProvider),
      (rows) {
        final favorites = ref.watch(roomFavoritesProvider);
        final rooms = rows.where((r) => matches(r, favorites));
        if (rooms.isEmpty) {
          return RetryView('暂无房间', () => select('热门'), label: '查看热门');
        }
        return GridView.count(
          shrinkWrap: true,
          primary: false,
          physics: const NeverScrollableScrollPhysics(),
          padding: const EdgeInsets.only(top: 6),
          crossAxisCount: 2,
          crossAxisSpacing: 10,
          mainAxisSpacing: 16,
          childAspectRatio: 480 / 408,
          children: [for (final r in rooms) _RoomCard(r)],
        );
      },
    ),
  );
}

class MyRoomsPage extends ConsumerWidget {
  const MyRoomsPage({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    appBar: AppBar(title: const Text('我的房间')),
    body: Result(
      ref.watch(roomsProvider),
      () => ref.invalidate(roomsProvider),
      (items) {
        final owned = items.where((r) => r.owned);
        if (owned.isEmpty) return const Center(child: Text('暂无房间'));
        return GridView.extent(
          padding: const EdgeInsets.all(16),
          maxCrossAxisExtent: 240,
          childAspectRatio: 480 / 408,
          crossAxisSpacing: 10,
          mainAxisSpacing: 16,
          children: [for (final room in owned) _RoomCard(room)],
        );
      },
    ),
  );
}

class _RoomCard extends StatelessWidget {
  const _RoomCard(this.room);
  final Lounge room;
  @override
  Widget build(BuildContext context) {
    final r = room;
    final hot = r.popularity >= 1000
        ? '${r.popularity ~/ 1000}k'
        : '${r.popularity}';
    final color = const [
      Color(0xff392433),
      Color(0xff412749),
      Color(0xff232d41),
    ][r.avatar % 3];
    return GestureDetector(
      onTap: () => context.push('/rooms/${Uri.encodeComponent(r.id)}'),
      child: LayoutBuilder(
        builder: (context, box) => Stack(
          children: [
            Positioned.fill(
              top: 7,
              child: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [color, const Color(0xff211928)],
                  ),
                  border: Border.all(color: Colors.white10),
                  borderRadius: BorderRadius.circular(20),
                ),
              ),
            ),
            Positioned(left: 12, child: Portrait(r.avatar, box.maxWidth * .33)),
            if (r.playing)
              Positioned(
                top: 8,
                right: 10,
                child: Container(
                  color: Colors.black26,
                  padding: const EdgeInsets.all(4),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.graphic_eq,
                        color: Color(0xffffdb68),
                        size: 13,
                      ),
                      Text(' 游戏中', style: TextStyle(fontSize: 10)),
                    ],
                  ),
                ),
              ),
            Positioned(
              left: 12,
              right: 12,
              top: box.maxHeight * .45,
              child: Text(
                r.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 15),
              ),
            ),
            Positioned(
              left: 10,
              right: 10,
              bottom: 10,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Row(
                  children: [
                    const Icon(
                      Icons.local_fire_department_outlined,
                      color: Colors.white70,
                      size: 16,
                    ),
                    Text(
                      '$hot人气',
                      style: const TextStyle(
                        fontSize: 12,
                        color: Colors.white70,
                      ),
                    ),
                    const SizedBox(width: 12),
                    const Icon(
                      Icons.graphic_eq,
                      color: Colors.white70,
                      size: 14,
                    ),
                    Text(
                      ' ${r.participants}人在玩',
                      style: const TextStyle(
                        fontSize: 12,
                        color: Colors.white70,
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
