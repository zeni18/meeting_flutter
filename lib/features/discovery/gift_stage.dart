import 'dart:collection';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/network/api.dart';
import '../../shared/models.dart';
import '../../shared/providers.dart';
import '../../shared/widgets.dart';
import 'gift_svga_web.dart' if (dart.library.io) 'gift_svga.dart';
import 'room_gifts.dart';
import '../operations/ledger.dart';
import '../operations/hub.dart' show openCenter;

part 'gift_scene.dart';

void showSpendingReminder(BuildContext context, Book book, int cost) {
  if (!book.remind(cost) || !book.reminderMode.contains('弹窗通知')) return;
  showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: const Color(0xff281f3e),
      title: const Text('礼物打赏提醒'),
      content: Text('今日礼物打赏已达到 ${book.number("打赏提醒")} 金币，请理性消费。'),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('我知道了'),
        ),
      ],
    ),
  );
}

// The account ledger is the single source of truth for every gift surface.
typedef GiftWallet = ({
  int coins,
  int sent,
  Map<String, int> received,
  Map<String, int> posts,
});
final directGifts = NotifierProvider<DirectGifts, GiftWallet>(DirectGifts.new);

class DirectGifts extends Notifier<GiftWallet> {
  @override
  GiftWallet build() {
    ref.listen(ledgerProvider.select((b) => b.coins), (_, coins) {
      state = (
        coins: coins,
        sent: state.sent,
        received: state.received,
        posts: state.posts,
      );
    });
    return (
      coins: ref.read(ledgerProvider).coins,
      sent: 0,
      received: {},
      posts: {},
    );
  }

  bool _sending = false;
  Future<bool> send(
    Profile peer,
    RoomGift gift,
    String? post,
    Future<bool> Function(RoomGift)? deliver,
  ) async {
    if (_sending || gift.cost > state.coins) return false;
    _sending = true;
    try {
      if (deliver != null && !await deliver(gift)) return false;
      if (!ref.mounted) return false;
      final ledger = ref.read(ledgerProvider.notifier);
      // A private message is handled solely by its existing mock delivery path.
      final ok = deliver != null
          ? ledger.gift(
              gift.cost,
              '${gift.name} ×${gift.count}',
              '私聊 · ${peer.name}',
            )
          : await ledger.sendGift(
              gift.cost,
              gift.name,
              gift.count,
              1,
              '${post != null ? "动态" : "主页"} · ${peer.name}',
            );
      if (!ok || !ref.mounted) return false;
      final count = gift.count;
      state = (
        coins: ref.read(ledgerProvider).coins,
        sent: state.sent + count,
        received: {
          ...state.received,
          peer.id: (state.received[peer.id] ?? 0) + count,
        },
        posts: {...state.posts, ?post: (state.posts[post] ?? 0) + count},
      );
      return true;
    } finally {
      _sending = false;
    }
  }
}

final giftBroadcasts = NotifierProvider<GiftBroadcasts, bool>(
  GiftBroadcasts.new,
);

class GiftBroadcasts extends Notifier<bool> {
  @override
  bool build() => ref.read(ledgerProvider).on('开启全服特效', true);
  void toggle() {
    state = !state;
    ref.read(ledgerProvider.notifier).flag('开启全服特效', state);
  }
}

class GiftEvent {
  GiftEvent(
    this.gift,
    this.target, {
    required this.anchors,
    this.sender = '我',
    this.repeat,
    this.broadcast = false,
    this.source,
  });
  final RoomGift gift;
  final String target, sender;
  final List<GlobalKey> anchors;
  final VoidCallback? repeat;
  final bool broadcast;
  final String? source;

  bool matches(GiftEvent other) =>
      sender == other.sender &&
      target == other.target &&
      source == other.source &&
      gift.art == other.gift.art &&
      gift.recipient == other.gift.recipient &&
      gift.count == other.gift.count &&
      gift.syncWall == other.gift.syncWall;
}

class _Run {
  _Run(this.event);
  final GiftEvent event;
  int hits = 1;
  int get count => hits * event.gift.count;
}

// One playback lane per route and a separate, non-interactive app-wide lane.
class GiftStage extends ConsumerStatefulWidget {
  const GiftStage({required this.child, this.headlines = false, super.key});
  final Widget child;
  final bool headlines;

  static GiftStageState of(BuildContext context) =>
      context.findAncestorStateOfType<GiftStageState>()!;
  @override
  ConsumerState<GiftStage> createState() => GiftStageState();
}

class GiftStageState extends ConsumerState<GiftStage>
    with SingleTickerProviderStateMixin {
  final _queue = Queue<_Run>();
  late final AnimationController _clock =
      AnimationController(
        vsync: this,
        duration: Duration(milliseconds: widget.headlines ? 3200 : 2900),
        animationBehavior: AnimationBehavior.preserve,
      )..addStatusListener((status) {
        if (status == AnimationStatus.completed) {
          setState(_queue.removeFirst);
          if (_queue.isNotEmpty) _clock.forward(from: 0);
        }
      });

  Future<void> direct(
    Profile p, {
    GlobalKey? anchor,
    String? post,
    Future<bool> Function(RoomGift)? deliver,
  }) async {
    if (!useMock) return notice(context, '礼物服务暂未接入');
    if (p.id == ref.read(sessionProvider).user?.id) {
      return notice(context, '不能给自己送礼');
    }
    final balance = ref.read(directGifts).coins;
    final order = await showModalBottomSheet<RoomGift>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.transparent,
      builder: (_) => RoomGiftPanel(
        seats: [p.avatar],
        target: p.avatar,
        balance: balance,
        recharge: useMock
            ? () async {
                await openCenter(context, '我的钱包');
                return mounted ? ref.read(ledgerProvider).coins : 0;
              }
            : null,
        direct: true,
      ),
    );
    if (!mounted || order == null) return;
    Future<void> confirm() async {
      if (!mounted) return;
      final book = ref.read(ledgerProvider);
      final error = book.giftError(order.cost);
      if (error != null) {
        notice(context, error);
        return;
      }
      final sent = await ref
          .read(directGifts.notifier)
          .send(p, order, post, deliver);
      if (mounted && sent) {
        showSpendingReminder(context, book, order.cost);
        play(
          GiftEvent(
            order,
            p.name,
            source: post ?? p.id,
            anchors: [?anchor],
            repeat: confirm,
          ),
        );
      }
    }

    await confirm();
  }

  void play(GiftEvent event) {
    if (!mounted) return;
    if (event.broadcast && !widget.headlines && ref.read(giftBroadcasts)) {
      context.findAncestorStateOfType<GiftStageState>()?.play(event);
    }
    if (_queue.isNotEmpty && _queue.last.event.matches(event)) {
      setState(() => _queue.last.hits++);
      if (_queue.length == 1) _clock.forward(from: math.min(.24, _clock.value));
    } else {
      setState(() => _queue.add(_Run(event)));
      if (_queue.length == 1) _clock.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.headlines) {
      ref.listen(giftBroadcasts, (_, on) {
        if (!on && _queue.isNotEmpty) {
          _clock.stop();
          setState(_queue.clear);
        }
      });
    }
    final run = _queue.firstOrNull;
    final reduced = MediaQuery.disableAnimationsOf(context);
    return Stack(
      fit: StackFit.expand,
      children: [
        widget.child,
        if (run != null)
          Positioned.fill(
            child: SafeArea(
              child: Material(
                type: MaterialType.transparency,
                child: widget.headlines
                    ? IgnorePointer(
                        child: Align(
                          alignment: Alignment.topCenter,
                          child: _Headline(run, _clock, reduced),
                        ),
                      )
                    : _GiftScene(run, _clock, reduced, key: ObjectKey(run)),
              ),
            ),
          ),
      ],
    );
  }
}

class _Headline extends StatelessWidget {
  const _Headline(this.run, this.clock, this.reduced);
  final _Run run;
  final Animation<double> clock;
  final bool reduced;
  @override
  Widget build(BuildContext context) {
    final e = run.event;
    return AnimatedBuilder(
      animation: clock,
      builder: (_, child) {
        final t = clock.value;
        final dx = reduced
            ? 0.0
            : t < .18
            ? math.pow(1 - t / .18, 3).toDouble()
            : -math.pow(((t - .8) / .2).clamp(0, 1), 3).toDouble();
        return FractionalTranslation(translation: Offset(dx, 0), child: child);
      },
      child: Container(
        key: const Key('gift-headline'),
        constraints: const BoxConstraints(maxWidth: 480),
        margin: const EdgeInsets.fromLTRB(12, 8, 12, 0),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(26),
          gradient: const LinearGradient(
            colors: [Color(0xf035106d), Color(0xf098317c), Color(0xf0522279)],
          ),
          border: Border.all(color: const Color(0xffffd28d)),
          boxShadow: const [BoxShadow(color: Colors.black38, blurRadius: 10)],
        ),
        child: Row(
          children: [
            GiftArt(e.gift.art, 36),
            const SizedBox(width: 6),
            Expanded(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  '全服  ·  ${e.sender} 在${e.source}送给${e.target} ${e.gift.name} ×${run.count}',
                  style: const TextStyle(
                    color: Color(0xffffebad),
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
            const Icon(Icons.auto_awesome, size: 18, color: Color(0xffffda8c)),
          ],
        ),
      ),
    );
  }
}
