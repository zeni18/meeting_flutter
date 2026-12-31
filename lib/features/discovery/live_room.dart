import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart' show phoneOverlay;
import '../../core/network/api.dart';
import '../../shared/models.dart';
import '../../shared/providers.dart';
import '../../shared/social.dart';
import '../../shared/widgets.dart';
import 'room_gifts.dart';
import 'gift_stage.dart';
import '../operations/ledger.dart';
import '../rtc/voice.dart';
import '../operations/hub.dart' show openCenter;
import 'room_art.dart';
import 'room_composer.dart';

final roomFavoritesProvider =
    NotifierProvider.autoDispose<RoomFavorites, Map<String, bool>>(
      RoomFavorites.new,
    );

class RoomFavorites extends Notifier<Map<String, bool>> {
  @override
  Map<String, bool> build() => {};
  void toggle(Lounge room) =>
      state = {...state, room.id: !(state[room.id] ?? room.favorite)};
}

class _Line {
  const _Line(
    this.name,
    this.text, {
    this.rank,
    this.premium = false,
    this.sticker = false,
    this.colored = false,
  });
  final String name, text;
  final RoomRank? rank;
  final bool premium, sticker, colored;
}

const _pink = Color(0xffec31fa);
const _action = LinearGradient(colors: [Color(0xfff52fff), Color(0xff7947ff)]);
const _panel = LinearGradient(
  colors: [Color(0xff3c1048), Color(0xff201541), Color(0xff22174b)],
);
Widget _art(String name, double size) => Image.asset(
  'assets/ui/$name.webp',
  width: size,
  height: size,
  excludeFromSemantics: true,
);
BoxDecoration _pill([Color color = const Color(0x33000000)]) =>
    BoxDecoration(color: color, borderRadius: BorderRadius.circular(80));
TextStyle _style(double size, [Color color = Colors.white]) => TextStyle(
  fontSize: size,
  height: 1.22,
  letterSpacing: 0,
  color: color,
  fontWeight: FontWeight.w400,
);

class _Session {
  _Session(this.room, this.voice) {
    if (voice != null) {
      seats = List.filled(9, null);
      locked.add(0);
      lines.clear();
      return;
    }
    seats = [
      room.avatar,
      for (final offset in [1, 2]) (room.avatar + offset - 1) % 6 + 1,
      null,
      room.participants >= 7 ? (room.avatar + 3) % 6 + 1 : null,
      (room.avatar + 2) % 6 + 1,
      null,
      null,
      room.participants >= 7 ? (room.avatar + 4) % 6 + 1 : null,
    ];
  }
  final Lounge room;
  final RtcSession? voice;
  int get participants => voice?.count ?? room.participants;
  int audienceAvatar(int index) {
    if (index == 0) return 7;
    return seats
            .whereType<int>()
            .where((id) => id != 7)
            .elementAtOrNull(index - 1) ??
        index + 16;
  }

  void syncVoice() {
    final rtc = voice;
    if (rtc == null) return;
    muted = rtc.muted;
    speaker = rtc.playback;
    seats.fillRange(0, seats.length, null);
    for (final entry in rtc.seats.entries) {
      seats[entry.key] = entry.value.userId == rtc.userId ? 7 : 8 + entry.key;
    }
  }

  late final List<int?> seats;
  final locked = {6, 7};
  final lines = <_Line>[
    const _Line('听风的人', '进入了房间', rank: RoomRank.gold, premium: true),
    const _Line('星河', '进入了房间', rank: RoomRank.bronze),
    const _Line('七月', '进入了房间', colored: true),
    const _Line('晚风轻轻', '进入了房间', rank: RoomRank.bronze),
    const _Line('月光里的橘子', '进入了房间', rank: RoomRank.rookie, colored: true),
    const _Line('一颗小橙子', '进入了房间', rank: RoomRank.rookie, colored: true),
    const _Line('海边的晚风', '进入了房间', rank: RoomRank.rookie),
    const _Line('快乐的小麦', '', rank: RoomRank.rookie, sticker: true),
  ];
  bool speaker = true, muted = true;
  final wall = <int, List<RoomGift>>{};
  int get mine => seats.indexOf(7);
  String name(int id) => voice != null
      ? (id == 7 ? '我' : '${id - 8}号麦')
      : id > 7
      ? const [
          '时光',
          '星河',
          '半夏',
          '一颗小橙子',
          '七月',
          '蓝色气泡',
          '木棉',
          '雨声',
          '风铃',
          '北辰',
          '海盐',
          '小麦',
        ][(id - 8) % 12]
      : const ['', '小满', '南音', '晚星', '可可', '青禾', '阿梨', '听风的人'][id];
  void add(String text, {int sender = 7}) {
    lines.add(_Line(name(sender), text, rank: RoomRank.rookie));
    if (lines.length > 150) lines.removeAt(0);
  }
}

final _minimized = NotifierProvider.autoDispose<_Minimized, _Session?>(
  _Minimized.new,
);

class _Minimized extends Notifier<_Session?> {
  @override
  _Session? build() => null;
  void set(_Session? value) => state = value;
}

class RoomDock extends ConsumerWidget {
  const RoomDock({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(_minimized);
    if (session == null) return const SizedBox.shrink();
    return Material(
      color: const Color(0xff431955),
      borderRadius: BorderRadius.circular(32),
      elevation: 6,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            tooltip: '回到房间',
            onPressed: () =>
                context.push('/rooms/${Uri.encodeComponent(session.room.id)}'),
            icon: Portrait(session.room.avatar, 38),
          ),
          IconButton(
            tooltip: '关闭小窗',
            onPressed: () {
              unawaited(session.voice?.close());
              ref.read(_minimized.notifier).set(null);
            },
            icon: const Icon(Icons.close, size: 18),
          ),
        ],
      ),
    );
  }
}

class LiveRoomPage extends ConsumerWidget {
  const LiveRoomPage(this.id, {super.key});
  final String id;
  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    resizeToAvoidBottomInset: false,
    body: Result(
      ref.watch(roomsProvider),
      () => ref.invalidate(roomsProvider),
      (rows) {
        final room = rows.where((r) => r.id == id).firstOrNull;
        if (room == null || !useMock) {
          return RetryView(
            room == null ? '房间不存在' : '实时语音房尚未接入',
            () => context.go('/rooms'),
            label: '返回大厅',
          );
        }
        if (rtcEnabled) {
          final voice = ref.read(voiceProvider);
          if (voice.busy && voice.current!.call) {
            return RetryView(
              '请先结束一对一通话',
              () => context.go('/rooms'),
              label: '返回大厅',
            );
          }
        }
        return _LiveRoom(room, key: ValueKey(id));
      },
    ),
  );
}

class _LiveRoom extends ConsumerStatefulWidget {
  const _LiveRoom(this.room, {super.key});
  final Lounge room;
  @override
  ConsumerState<_LiveRoom> createState() => _LiveRoomState();
}

class _LiveRoomState extends ConsumerState<_LiveRoom> {
  late final _Session live;
  final scroll = ScrollController();
  bool menu = false;
  bool docked = false;
  String? _lastError;
  int promo = 1;
  Timer? rotation;
  final anchors = List.generate(9, (_) => GlobalKey());
  @override
  void initState() {
    super.initState();
    rotation = Timer.periodic(const Duration(seconds: 5), (_) {
      if (!menu &&
          ModalRoute.of(context)?.isCurrent == true &&
          !MediaQuery.disableAnimationsOf(context)) {
        setState(() => promo = (promo + 1) % 5);
      }
    });
    final previous = ref.read(_minimized);
    live = previous != null && previous.room.id == widget.room.id
        ? previous
        : _Session(
            widget.room,
            rtcEnabled
                ? ref.read(voiceProvider).open(RtcScene.live, widget.room.id)
                : null,
          );
    live.syncVoice();
    live.voice?.addListener(_voiceChanged);
    if (previous != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && ref.read(_minimized) == previous) {
          ref.read(_minimized.notifier).set(null);
        }
      });
    }
  }

  void _voiceChanged() {
    if (!mounted) return;
    setState(live.syncVoice);
    final rtc = live.voice!;
    if (!rtc.ended && rtc.error != null && rtc.error != _lastError) {
      notice(context, rtc.error!);
    }
    _lastError = rtc.error;
  }

  @override
  void dispose() {
    live.voice?.removeListener(_voiceChanged);
    if (!docked) unawaited(live.voice?.close());
    rotation?.cancel();
    scroll.dispose();
    super.dispose();
  }

  void send(String text) {
    if (!mounted || text.trim().isEmpty) return;
    setState(() => live.add(text.trim()));
    if (scroll.hasClients) scroll.jumpTo(0);
  }

  Future<void> leave() async {
    if (menu) {
      setState(() => menu = false);
      return;
    }
    final minimize = await showDialog<bool>(
      context: context,
      useSafeArea: false,
      barrierColor: Colors.black54,
      builder: (ctx) => Align(
        alignment: const Alignment(0, -.095),
        child: FractionallySizedBox(
          widthFactor: .79,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 360),
            child: Material(
              type: MaterialType.transparency,
              child: Container(
                padding: const EdgeInsets.fromLTRB(15, 23, 15, 14),
                decoration: BoxDecoration(
                  gradient: _panel,
                  borderRadius: BorderRadius.circular(24),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      child: Text(
                        '退出房间后将不再收听房间语音，确定退出吗？',
                        style: _style(16.75).copyWith(height: 1.45),
                      ),
                    ),
                    const SizedBox(height: 18),
                    Row(
                      children: [
                        for (final mini in [false, true]) ...[
                          if (mini) const SizedBox(width: 10),
                          Expanded(
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                gradient: mini ? _action : null,
                                color: mini ? null : Colors.white10,
                                borderRadius: BorderRadius.circular(28),
                              ),
                              child: TextButton(
                                onPressed: () => Navigator.pop(ctx, mini),
                                style: TextButton.styleFrom(
                                  foregroundColor: Colors.white,
                                  minimumSize: const Size(0, 42),
                                  tapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                ).copyWith(overlayColor: phoneOverlay),
                                child: Text(
                                  mini ? '最小化' : '退出房间',
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    if (!mounted || minimize == null) return;
    docked = minimize;
    if (minimize) {
      ref.read(_minimized.notifier).set(live);
    } else {
      unawaited(live.voice?.close());
    }
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/rooms');
    }
  }

  Future<void> gift([int? target]) async {
    if (live.voice != null) return notice(context, '实时语音联调暂不支持送礼');
    final result = await showModalBottomSheet<RoomGift>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.transparent,
      builder: (_) => RoomGiftPanel(
        seats: live.seats,
        balance: ref.read(ledgerProvider).coins,
        recharge: useMock
            ? () async {
                await openCenter(context, '我的钱包');
                return mounted ? ref.read(ledgerProvider).coins : 0;
              }
            : null,
        target: target,
      ),
    );
    if (!mounted || result == null) return;
    await deliver(result);
  }

  Future<void> deliver(RoomGift result, {int sender = 7}) async {
    if (!mounted) return;
    final mine = sender == 7;
    final target = result.recipient;
    final receivers = [
      for (final id in live.seats.whereType<int>())
        if (id != sender && (target == null || id == target)) id,
    ];
    final expected = giftOrder(
      result.art,
      result.count,
      target,
      people: receivers.length,
    );
    if (receivers.isEmpty || expected.cost != result.cost) {
      notice(context, '麦位已变化，请重新选择');
      return;
    }
    if (mine) {
      final b = ref.read(ledgerProvider);
      final error = b.giftError(result.cost);
      if (error != null) return notice(context, error);
      final ledger = ref.read(ledgerProvider.notifier);
      final ok = await ledger.sendGift(
        result.cost,
        result.name,
        result.count,
        receivers.length,
        '房间 · ${live.room.title}',
      );
      if (!mounted) return;
      if (!ok) return notice(context, ledger.failure ?? '赠送失败');
      showSpendingReminder(context, b, result.cost);
    }
    if (result.syncWall) {
      for (final id in receivers) {
        (live.wall[id] ??= []).add(result);
      }
    }
    final recipient = target == null ? '全麦' : live.name(target);
    final line = '送给$recipient ${result.name} ×${result.count}';
    if (mine) {
      send(line);
    } else {
      setState(() => live.add(line, sender: sender));
      if (scroll.hasClients) scroll.jumpTo(0);
    }
    GiftStage.of(context).play(
      GiftEvent(
        result,
        recipient,
        sender: mine ? '我' : live.name(sender),
        source: live.room.title,
        broadcast: broadcastGifts.contains(result.art),
        anchors: [for (final id in receivers) anchors[live.seats.indexOf(id)]],
        repeat: mine ? () => deliver(result) : null,
      ),
    );
  }

  // Long-press the gift button for an opt-in, non-billable room event burst.
  void demoGifts() {
    if (live.voice != null) return;
    final host = live.seats.first!;
    for (final (sender, art) in [(8, 8), (8, 8), (9, 10), (10, 15)]) {
      deliver(giftOrder(art, 1, host), sender: sender);
    }
  }

  Future<void> compose({bool emoji = false}) async {
    final message = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xff241438),
      builder: (_) => RoomComposer(emoji),
    );
    if (message != null) send(message);
  }

  void seat(int pos) {
    final rtc = live.voice;
    if (rtc != null && !rtc.active) return notice(context, '正在连接语音房');
    if (live.locked.contains(pos)) {
      notice(context, '该麦位已锁定');
      return;
    }
    final id = live.seats[pos];
    final self = id == 7;
    if (rtc != null && id != null && !self) {
      return notice(context, '该麦位已有人');
    }
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xff29144b),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 22),
            if (id != null) Portrait(id, 58),
            const SizedBox(height: 8),
            Text(id == null ? '$pos号麦' : live.name(id), style: _style(18)),
            if (live.wall.containsKey(id))
              SizedBox(
                height: 50,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  children: [
                    const Center(child: Text('心意墙  ')),
                    for (final sent in live.wall[id]!)
                      Row(
                        children: [
                          GiftArt(sent.art, 36),
                          Text(' ×${sent.count}   '),
                        ],
                      ),
                  ],
                ),
              ),
            const SizedBox(height: 10),
            if (id == null || self)
              ListTile(
                title: Text(
                  self
                      ? '下麦'
                      : live.mine < 0
                      ? '申请上麦'
                      : '换到该麦位',
                  textAlign: TextAlign.center,
                ),
                onTap: () {
                  Navigator.pop(ctx);
                  if (rtc != null) {
                    if (!self && ref.read(ledgerProvider).teen) {
                      return notice(context, '青少年模式下不可上麦');
                    }
                    unawaited(rtc.moveTo(self ? 0 : pos));
                    return;
                  }
                  setState(() {
                    if (live.mine >= 0) live.seats[live.mine] = null;
                    if (!self) live.seats[pos] = 7;
                    live.muted = true;
                  });
                  send(self ? '下麦了' : '已上$pos号麦');
                },
              )
            else ...[
              ListTile(
                title: const Text('查看资料', textAlign: TextAlign.center),
                onTap: () {
                  Navigator.pop(ctx);
                  context.push('/user/u$id');
                },
              ),
              ListTile(
                title: const Text('送礼物', textAlign: TextAlign.center),
                onTap: () {
                  Navigator.pop(ctx);
                  gift(id);
                },
              ),
            ],
            ListTile(
              title: const Text('取消', textAlign: TextAlign.center),
              onTap: () => Navigator.pop(ctx),
            ),
          ],
        ),
      ),
    );
  }

  void members([int tab = 1]) {
    if (live.voice != null) {
      notice(
        context,
        '房间在线 ${live.participants} 人，麦上 ${live.voice!.seats.length} 人',
      );
      return;
    }
    final ids = live.seats.whereType<int>().toSet();
    final people = [
      ...ids,
      if (!ids.contains(7)) 7,
      for (int i = 1; i <= live.room.participants; i++)
        if (i != 7 && !ids.contains(i)) i,
    ];
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.only(bottom: 48),
        child: FractionallySizedBox(
          heightFactor: .85,
          child: DefaultTabController(
            length: 2,
            initialIndex: tab,
            child: Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xff3a053f), Color(0xff25125a)],
                ),
                borderRadius: BorderRadius.vertical(top: Radius.circular(13)),
              ),
              child: Column(
                children: [
                  const SizedBox(height: 38),
                  const TabBar(
                    isScrollable: true,
                    tabAlignment: TabAlignment.center,
                    dividerColor: Colors.transparent,
                    indicatorColor: Colors.white,
                    labelColor: Colors.white,
                    indicatorSize: TabBarIndicatorSize.label,
                    indicatorPadding: EdgeInsets.symmetric(horizontal: 24),
                    indicatorWeight: 3,
                    labelPadding: EdgeInsets.symmetric(horizontal: 11),
                    unselectedLabelStyle: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                    unselectedLabelColor: Colors.white70,
                    labelStyle: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w400,
                    ),
                    tabs: [
                      Tab(height: 40, text: '房间贵族'),
                      Tab(height: 40, text: '在线成员'),
                    ],
                  ),
                  Expanded(
                    child: TabBarView(
                      children: [
                        for (final list in [people.take(3).toList(), people])
                          ListView.builder(
                            padding: const EdgeInsets.only(top: 4),
                            itemCount: math.min(
                              live.room.participants,
                              list.length,
                            ),
                            itemBuilder: (_, i) {
                              final id = list[i];
                              Widget badge(String label, Color color) =>
                                  Container(
                                    margin: const EdgeInsets.only(right: 6),
                                    decoration: _pill(color),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 5,
                                      vertical: 1,
                                    ),
                                    child: Text(label, style: _style(8)),
                                  );
                              return ListTile(
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                ),
                                horizontalTitleGap: 11,
                                minTileHeight: 64,
                                leading: SizedBox.square(
                                  dimension: 56,
                                  child: Stack(
                                    alignment: Alignment.center,
                                    children: [
                                      Portrait(
                                        id <= 7 ? id : (id - 8) % 6 + 1,
                                        46,
                                      ),
                                      if (i == 0 || i == 2 || i == 7)
                                        _frame(i == 0 ? 3 : 1, 56),
                                    ],
                                  ),
                                ),
                                title: Text(
                                  live.name(id),
                                  style: _style(
                                    15,
                                    i == 0
                                        ? Colors.amber
                                        : i < 4
                                        ? _pink
                                        : Colors.white,
                                  ),
                                ),
                                subtitle: Padding(
                                  padding: const EdgeInsets.only(top: 8),
                                  child: Align(
                                    alignment: Alignment.centerLeft,
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          if (i == 1)
                                            badge('管理', Colors.deepOrange),
                                          Container(
                                            margin: const EdgeInsets.only(
                                              right: 6,
                                            ),
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 2,
                                              vertical: 1,
                                            ),
                                            decoration: _pill(
                                              const Color(0xff23bcdc),
                                            ),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                const Icon(
                                                  Icons.verified_user_outlined,
                                                  color: Colors.white,
                                                  size: 10,
                                                ),
                                                Text('实名', style: _style(7.5)),
                                              ],
                                            ),
                                          ),
                                          for (final rank in switch (i) {
                                            0 => [
                                              RoomRank.star,
                                              RoomRank.gold,
                                              RoomRank.rose,
                                            ],
                                            5 => [RoomRank.rose, RoomRank.gold],
                                            6 => [
                                              RoomRank.silver,
                                              RoomRank.bronze,
                                            ],
                                            8 => [RoomRank.silver],
                                            _ => <RoomRank>[],
                                          })
                                            Padding(
                                              padding: const EdgeInsets.only(
                                                right: 6,
                                              ),
                                              child: RoomBadge(
                                                rank,
                                                scale: .94,
                                              ),
                                            ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                                trailing: i != 0 && ids.contains(id)
                                    ? Text(
                                        '已上麦',
                                        style: _style(12, Colors.white38),
                                      )
                                    : null,
                                onTap: id >= 7
                                    ? null
                                    : () {
                                        Navigator.pop(ctx);
                                        context.push('/user/u$id');
                                      },
                              );
                            },
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget header() {
    final room = live.room;
    final favorite = ref.watch(roomFavoritesProvider)[room.id] ?? room.favorite;
    return Row(
      children: [
        Container(
          height: 36,
          padding: const EdgeInsets.only(left: 21, right: 6),
          decoration: const BoxDecoration(
            color: Colors.black12,
            borderRadius: BorderRadius.horizontal(right: Radius.circular(30)),
          ),
          child: Row(
            children: [
              ConstrainedBox(
                constraints: const BoxConstraints.tightFor(width: 112),
                child: Transform.translate(
                  offset: const Offset(0, -3),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        room.title,
                        style: _style(13),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        'ID：${room.id} 人气${(room.popularity / 1000).toStringAsFixed(1)}k',
                        style: _style(9, Colors.white60),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 6),
              GestureDetector(
                onTap: () =>
                    ref.read(roomFavoritesProvider.notifier).toggle(room),
                child: Container(
                  decoration: _pill(Colors.black12),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  child: Text(favorite ? '已收藏' : '收藏', style: _style(11)),
                ),
              ),
            ],
          ),
        ),
        const Spacer(),
        GestureDetector(
          onTap: () => members(0),
          child: SizedBox(
            width: 115,
            height: 38,
            child: Stack(
              alignment: Alignment.centerLeft,
              children: [
                const Portrait(3, 26),
                Positioned(
                  bottom: 2,
                  left: 1,
                  child: Container(
                    decoration: _pill(const Color(0xfff4c393)),
                    padding: const EdgeInsets.symmetric(horizontal: 3),
                    child: Text(
                      '贵宾席',
                      style: _style(6, const Color(0xff4e281a)),
                    ),
                  ),
                ),
                for (int i = 2; i >= 0; i--)
                  Positioned(
                    left: 36 + i * 23,
                    top: 2,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        Portrait([2, 4, 1][i], 26),
                        _art('ic_room_rank_${i + 1}', 33),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 5),
        GestureDetector(
          key: const Key('room-menu'),
          onTap: () => setState(() => menu = true),
          child: _art('ic_room_more', 30),
        ),
        const SizedBox(width: 10),
      ],
    );
  }

  Widget _frame(int tile, double size) => SizedBox.square(
    dimension: size,
    child: ClipRect(
      child: OverflowBox(
        minWidth: 2 * size,
        maxWidth: 2 * size,
        minHeight: 2 * size,
        maxHeight: 2 * size,
        alignment: Alignment(tile.isEven ? -1 : 1, tile < 2 ? -1 : 1),
        child: Image.asset(
          'assets/ui/room_frames.png',
          fit: BoxFit.fill,
          excludeFromSemantics: true,
        ),
      ),
    ),
  );

  Widget slot(int index) {
    final id = live.seats[index];
    final empty = id == null;
    final self = id == 7;
    final mute = self
        ? live.muted
        : live.voice?.seats[index]?.muted ??
              (index == 2 || index == 4 || index == 8);
    final highlighted = index == 0 || index == 5;
    final locked = live.locked.contains(index);
    final hot = index == 4;
    return GestureDetector(
      key: Key('seat-$index'),
      behavior: HitTestBehavior.opaque,
      onTap: () => seat(index),
      child: SizedBox(
        width: 93.75,
        height: 101,
        child: Column(
          children: [
            SizedBox.square(
              dimension: 70,
              child: Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.center,
                children: [
                  if (empty)
                    _art(
                      locked ? 'room_seat_lock_v2' : 'room_seat_waiting_v2',
                      55,
                    )
                  else ...[
                    if ((self || live.voice != null) &&
                        !mute &&
                        !MediaQuery.disableAnimationsOf(context))
                      const SpeakingRings(key: Key('speaking-rings')),
                    if (index == 1 || self && !mute)
                      Container(
                        width: 56,
                        height: 56,
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: SweepGradient(
                            colors: [_pink, Colors.cyan, _pink],
                          ),
                          boxShadow: [
                            BoxShadow(color: Colors.pinkAccent, blurRadius: 6),
                          ],
                        ),
                      ),
                    Portrait(
                      id,
                      key: anchors[index],
                      highlighted
                          ? 51
                          : index == 1
                          ? 52
                          : 55,
                    ),
                    if (index == 1)
                      Container(
                        width: 55,
                        height: 55,
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Colors.transparent,
                              Colors.transparent,
                              Color(0xb2ef32da),
                            ],
                            stops: [0, .54, 1],
                          ),
                        ),
                      ),
                    if (highlighted)
                      CustomPaint(
                        foregroundPainter: const Glints(),
                        child: _frame(index == 0 ? 0 : 1, index == 0 ? 70 : 66),
                      ),
                    if (index == 5)
                      const Positioned(
                        bottom: 6,
                        right: 2,
                        child: GiftArt(2, 20),
                      ),
                    if (hot)
                      Positioned(
                        top: 0,
                        right: 0,
                        child: _art('ic_popularity_king', 24),
                      ),
                    if (mute)
                      Positioned(
                        bottom: 8,
                        right: 9,
                        child: _art('ic_silence_room', 14),
                      ),
                  ],
                ],
              ),
            ),
            if (empty)
              Text(
                index == 0 ? '房主' : '$index号麦',
                style: _style(11, Colors.white54),
              )
            else if (index == 0)
              ShaderMask(
                shaderCallback: (rect) => const LinearGradient(
                  colors: [
                    Color(0xffffd054),
                    Color(0xffff8548),
                    Color(0xffea27f7),
                  ],
                ).createShader(rect),
                child: Text('${live.name(id)}老师', style: _style(11)),
              )
            else
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Flexible(
                    child: Text(
                      self || live.voice != null
                          ? live.name(id)
                          : switch (index) {
                              4 => '${live.name(id)}爱听歌',
                              8 => '${live.name(id)}呀',
                              _ => live.name(id),
                            },
                      style: _style(
                        11,
                        highlighted || index == 2 || index == 4
                            ? _pink
                            : Colors.white,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (index == 2)
                    const Icon(Icons.favorite, color: _pink, size: 10),
                ],
              ),
            if (!empty && live.voice == null)
              Container(
                decoration: _pill(Colors.black12),
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _art(
                      'ic_room_seat_charm_${index == 0 || index == 8 ? "male" : "female"}',
                      9,
                    ),
                    const SizedBox(width: 2),
                    Text(
                      index == 0 || self || index == 8
                          ? '0'
                          : index == 4
                          ? '1485'
                          : '495',
                      style: _style(8),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget audience() => Container(
    key: const Key('audience-strip'),
    decoration: BoxDecoration(
      color: Colors.black12,
      borderRadius: BorderRadius.circular(9),
    ),
    padding: const EdgeInsets.symmetric(horizontal: 8),
    child: Row(
      children: [
        Expanded(
          child: GestureDetector(
            onTap: () => members(),
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: math.min(live.participants, 16),
              separatorBuilder: (_, _) => const SizedBox(width: 2),
              itemBuilder: (_, i) => Stack(
                alignment: Alignment.center,
                children: [
                  SizedBox.square(
                    dimension: 34,
                    child: Center(
                      child: live.voice != null
                          ? Portrait(live.audienceAvatar(i), 28)
                          : i % 8 == 5
                          ? const GiftArt(12, 18)
                          : Portrait([2, 5, 4, 3, 1, 6, 7, 8][i % 8], 28),
                    ),
                  ),
                  if (live.voice == null &&
                      i % 8 != 5 &&
                      i % 8 != 6 &&
                      i % 4 != 3)
                    _frame([1, 2, 3, 0, 3, 2, 1, 0][i % 8], 34),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: 5),
        GestureDetector(
          onTap: () => members(),
          child: Container(
            width: 30,
            height: 30,
            alignment: Alignment.center,
            decoration: _pill(Colors.white10),
            child: Text(
              '${live.participants}人\n围观',
              textAlign: TextAlign.center,
              style: _style(8),
            ),
          ),
        ),
        const SizedBox(width: 8),
        GestureDetector(
          onTap: () => notice(context, '本地演示，不发送邀请'),
          child: Container(
            width: 30,
            height: 30,
            decoration: _pill(Colors.white10),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _art('ic_room_invite_13', 13),
                Text('邀请', style: _style(8)),
              ],
            ),
          ),
        ),
      ],
    ),
  );

  // Measured from the top safe area on a 375-wide canvas.
  Widget stage() => SizedBox(
    width: 375,
    height: 407,
    child: Stack(
      children: [
        Positioned(left: 0, right: 0, top: 11, child: header()),
        Positioned(
          left: 12,
          top: 55,
          child: GestureDetector(
            onTap: () => notice(context, '点击空麦位上麦，点击自己的头像下麦。仅本地演示，不采集声音。'),
            child: Container(
              decoration: _pill(),
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
              child: Text('玩法', style: _style(12)),
            ),
          ),
        ),
        Positioned(top: 54, left: (375 - 93.75) / 2, child: slot(0)),
        for (int i = 1; i <= 8; i++)
          Positioned(
            top: 156 + (i - 1) ~/ 4 * 102.5,
            left: (i - 1) % 4 * 93.75,
            child: slot(i),
          ),
        Positioned(
          top: 362,
          height: 40,
          left: 15,
          right: 15,
          child: audience(),
        ),
      ],
    ),
  );

  Widget tools() => Container(
    height: 110,
    padding: const EdgeInsets.only(left: 6),
    decoration: const BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xff261159), Color(0xff3b063e)],
      ),
      borderRadius: BorderRadius.vertical(bottom: Radius.circular(10)),
    ),
    child: Row(
      children: [
        for (final (icon, title) in [
          ('report', '举报房间'),
          ('feedback', '问题反馈'),
          ('exit', '退出房间'),
        ])
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () {
              setState(() => menu = false);
              if (icon == 'exit') {
                leave();
              } else {
                notice(context, '本地演示，未提交$title');
              }
            },
            child: SizedBox(
              width: 73,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _art('ic_room_menu_${icon}_50', 52),
                  const SizedBox(height: 6),
                  Text(title, style: _style(12, Colors.white60)),
                ],
              ),
            ),
          ),
      ],
    ),
  );

  Widget feed(double scale) {
    final style = _style(13 * scale).copyWith(height: 1.14);
    return Stack(
      children: [
        Positioned.fill(
          left: 20 * scale,
          top: 12 * scale,
          right: 96 * scale,
          bottom: 35 * scale,
          child: ShaderMask(
            shaderCallback: (r) => const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Colors.transparent, Colors.white, Colors.white],
              stops: [0, .17, 1],
            ).createShader(r),
            blendMode: BlendMode.dstIn,
            child: ListView.builder(
              key: const Key('room-feed'),
              controller: scroll,
              reverse: true,
              padding: EdgeInsets.zero,
              itemCount: live.lines.length + 1,
              itemBuilder: (_, i) {
                final line = live.lines.reversed.elementAtOrNull(i);
                return Align(
                  alignment: Alignment.centerLeft,
                  child: Padding(
                    padding: EdgeInsets.only(
                      top: 6 * scale,
                      left: line?.premium == true ? 2 : 0,
                    ),
                    child: CustomPaint(
                      foregroundPainter: line?.premium == true
                          ? const ArrivalTrim()
                          : null,
                      child: Container(
                        padding: EdgeInsets.symmetric(
                          vertical: 5 * scale,
                          horizontal: 9 * scale,
                        ),

                        decoration: BoxDecoration(
                          color: line?.premium == true
                              ? const Color(0x91295051)
                              : Colors.black26,
                          borderRadius: BorderRadius.circular(12 * scale),
                        ),
                        child: line == null
                            ? Text(
                                live.voice == null
                                    ? '欢迎来到${live.room.title}，请文明交流。当前为本地模拟房间，不会录音、扣费或对外发送消息。'
                                    : '欢迎来到${live.room.title}。开麦后房间内的人可听见你，公屏消息仅本机可见。',
                                style: style.copyWith(
                                  color: Colors.amberAccent,
                                ),
                              )
                            : Text.rich(
                                TextSpan(
                                  style: style,
                                  children: [
                                    if (line.rank case final rank?)
                                      WidgetSpan(
                                        alignment: PlaceholderAlignment.middle,
                                        child: Padding(
                                          padding: EdgeInsets.only(
                                            right: 4 * scale,
                                          ),
                                          child: RoomBadge(rank, scale: scale),
                                        ),
                                      ),
                                    TextSpan(
                                      text: '${line.name}：',
                                      style: style.copyWith(
                                        color: line.colored
                                            ? _pink
                                            : Colors.white,
                                      ),
                                    ),
                                    if (line.sticker)
                                      WidgetSpan(
                                        alignment: PlaceholderAlignment.middle,
                                        child: GiftArt(2, 25 * scale),
                                      )
                                    else
                                      TextSpan(text: line.text),
                                  ],
                                ),
                              ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
        Positioned(
          bottom: 6 * scale,
          right: 13 * scale,
          child: GestureDetector(
            onTap: () => setState(() => promo = (promo + 1) % 5),
            onHorizontalDragEnd: (d) => setState(
              () => promo =
                  (promo + (d.velocity.pixelsPerSecond.dx > 0 ? 4 : 1)) % 5,
            ),
            child: Column(
              children: [
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 300),
                  child: SizedBox(
                    key: ValueKey(promo),
                    height: 62 * scale,
                    width: 66 * scale,
                    child: Stack(
                      alignment: Alignment.topCenter,
                      children: [
                        CustomPaint(
                          foregroundPainter: const Glints(),
                          child: GiftArt([7, 3, 2, 5, 12][promo], 56 * scale),
                        ),
                        Positioned(
                          bottom: 0,
                          child: Text(
                            ['麋鹿竞速', '圣诞奇遇记', '温暖小熊', '平安喵', '欢乐派对'][promo],
                            style: _style(12 * scale, const Color(0xffffe543))
                                .copyWith(
                                  fontWeight: FontWeight.w900,
                                  shadows: [
                                    for (int i = 0; i < 8; i++)
                                      Shadow(
                                        color: const Color(0xffc42b07),
                                        offset: Offset.fromDirection(
                                          i * math.pi / 4,
                                          1.4 * scale,
                                        ),
                                      ),
                                  ],
                                ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                SizedBox(height: 8 * scale),
                Row(
                  children: [
                    for (int i = 0; i < 5; i++)
                      Container(
                        width: 5 * scale,
                        height: 5 * scale,
                        margin: EdgeInsets.symmetric(horizontal: 2 * scale),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: i == promo ? Colors.white : Colors.white38,
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget bar() {
    final unread = ref.watch(unreadProvider).messageTotal;
    Widget action(String label, String icon, VoidCallback tap) => Semantics(
      label: label,
      button: true,
      child: GestureDetector(
        key: Key(label),
        onTap: tap,
        onLongPress: label == '礼物' ? demoGifts : null,
        child: _art(icon, 36),
      ),
    );
    return SizedBox(
      width: 375,
      height: 52,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 15),
        child: Row(
          children: [
            action('公屏发言', 'ic_send_message', () => compose()),
            const SizedBox(width: 7),
            action('表情', 'ic_face', () => compose(emoji: true)),
            const Spacer(),
            if (live.mine >= 0) ...[
              action(
                '麦克风',
                'ic_room_mic_${live.muted ? "off" : "on"}',
                live.voice?.toggleMicrophone ??
                    () => setState(() => live.muted = !live.muted),
              ),
              const SizedBox(width: 7),
            ],
            action(
              '扬声器',
              'ic_room_speaker_${live.speaker ? "on" : "off"}',
              live.voice?.toggleOutput ??
                  () => setState(() => live.speaker = !live.speaker),
            ),
            const SizedBox(width: 7),
            Stack(
              clipBehavior: Clip.none,
              children: [
                GestureDetector(
                  key: const Key('房间消息'),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(builder: (_) => const _Messages()),
                  ),
                  child: _art('ic_msg_btn', 36),
                ),
                if (unread > 0)
                  Positioned(
                    top: 0,
                    right: -4,
                    child: IgnorePointer(child: CountBadge(unread, pink: true)),
                  ),
              ],
            ),
            const SizedBox(width: 7),
            action('礼物', 'ic_send_gift_btn', () => gift()),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(_minimized);
    final rtc = live.voice;
    if (rtc != null && rtc.ended) {
      return RetryView(
        rtc.error ?? '语音房已断开',
        () => context.canPop() ? context.pop() : context.go('/rooms'),
        label: '返回大厅',
      );
    }
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) leave();
      },
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (live.room.category == '一起聊天')
            const RoomOcean()
          else
            Image.asset(
              'assets/ui/bg_live_room_default.webp',
              fit: BoxFit.cover,
            ),
          SafeArea(
            child: LayoutBuilder(
              builder: (_, box) {
                final width = math.min(
                  box.maxWidth,
                  math.min(540.0, box.maxHeight * 375 / 590),
                );
                final scale = width / 375;
                return Center(
                  child: SizedBox(
                    width: width,
                    child: Column(
                      children: [
                        SizedBox(
                          height: 407 * scale,
                          width: width,
                          child: FittedBox(child: stage()),
                        ),
                        Expanded(child: feed(scale)),
                        SizedBox(height: 11 * scale),
                        SizedBox(
                          height: 52 * scale,
                          width: width,
                          child: FittedBox(child: bar()),
                        ),
                        SizedBox(height: 5 * scale),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          if (rtc != null && (!rtc.active || rtc.reconnecting))
            SafeArea(
              child: Align(
                alignment: const Alignment(0, -.7),
                child: Text(rtc.reconnecting ? '正在重新连接…' : '正在连接语音房…'),
              ),
            ),
          if (menu) ...[
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => setState(() => menu = false),
            ),
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: ColoredBox(
                color: const Color(0xff261159),
                child: SafeArea(bottom: false, child: tools()),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _Messages extends ConsumerWidget {
  const _Messages();
  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    appBar: AppBar(title: const Text('消息')),
    body: Result(
      ref.watch(conversationsProvider),
      () => ref.invalidate(conversationsProvider),
      (items) => ListView(
        children: [
          for (final item in items)
            ListTile(
              leading: Avatar(item.peer),
              title: Text(item.peer.name),
              onTap: () {
                ref.read(unreadProvider.notifier).read(item.peer.id);
                context.push('/chat/${item.peer.id}');
              },
            ),
        ],
      ),
    ),
  );
}
