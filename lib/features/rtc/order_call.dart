import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../shared/providers.dart';
import '../../shared/widgets.dart';
import '../discovery/gift_stage.dart';
import '../discovery/promotion_art.dart';
import '../discovery/room_composer.dart';
import '../discovery/room_gifts.dart';
import '../operations/ledger.dart';
import 'call_effect_stub.dart' if (dart.library.io) 'call_effect.dart';
import 'voice.dart';

part 'call_surface.dart';
part 'call_result.dart';

/// One order keeps the same media session when its screen is minimized.
class _Conversation {
  _Conversation(
    this.voice,
    this.peer, {
    required this.incoming,
    this.slide = false,
  });
  final RtcSession voice;
  final String peer;
  final bool incoming, slide;
  final elapsed = Stopwatch();
  final lines = <String>[];

  String get duration {
    final time = elapsed.elapsed;
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(time.inMinutes)}:${two(time.inSeconds % 60)}';
  }

  Future<void> show(NavigatorState navigator) async {
    await navigator.push<void>(
      MaterialPageRoute(builder: (_) => GiftStage(child: _OrderCall(this))),
    );
  }
}

class _Dock extends Notifier<_Conversation?> {
  @override
  _Conversation? build() {
    ref.onDispose(() => _voice?.removeListener(_checkEnd));
    return null;
  }

  RtcSession? _voice;

  void _checkEnd() {
    if (_voice?.ended == true) {
      state?.elapsed.stop();
      set(null);
    }
  }

  void set(_Conversation? value) {
    _voice?.removeListener(_checkEnd);
    _voice = value?.voice;
    _voice?.addListener(_checkEnd);
    state = value;
  }
}

final _dock = NotifierProvider<_Dock, _Conversation?>(_Dock.new);

/// Foreground invitation discovery. No IM, push or system call permissions.
class IncomingCalls extends ConsumerStatefulWidget {
  const IncomingCalls({
    super.key,
    required this.navigator,
    required this.child,
  });
  final GlobalKey<NavigatorState> navigator;
  final Widget child;
  @override
  ConsumerState<IncomingCalls> createState() => _IncomingState();
}

class _IncomingState extends ConsumerState<IncomingCalls> {
  Timer? _timer;
  bool _reading = false;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 3), (_) => _check());
  }

  bool get _available =>
      mounted &&
      ref.read(sessionProvider).user != null &&
      WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed &&
      !ref.read(ledgerProvider).teen &&
      !ref.read(voiceProvider).busy;

  Future<void> _check() async {
    if (_reading || !_available) return;
    final http = ref.read(voiceProvider).client;
    if (http == null) return;
    _reading = true;
    try {
      final incoming = await http.get('/rtc/incoming');
      final navigator = widget.navigator.currentState;
      if (!_available || incoming['status'] != 'ringing' || navigator == null) {
        return;
      }
      final id = incoming['orderId'] as String;
      final order = ref
          .read(ledgerProvider)
          .rows
          .where((r) => r.id == id)
          .firstOrNull;
      final voice = ref
          .read(voiceProvider)
          .open(RtcScene.call, id, invitation: incoming['sessionId'] as String);
      await _Conversation(
        voice,
        order?.detail.split(' · ').first ?? '陪伴师',
        incoming: true,
        slide:
            incoming['answerMode'] == 'slide' ||
            const bool.fromEnvironment('RTC_SLIDE_ANSWER'),
      ).show(navigator);
    } catch (_) {
      // The next foreground poll retries. Do not present a stale invitation.
    } finally {
      _reading = false;
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final call = ref.watch(_dock);
    final ringing = call?.voice.status == RtcStatus.incoming;
    return Stack(
      fit: StackFit.expand,
      children: [
        widget.child,
        if (call != null)
          Positioned(
            left: ringing ? 12.5 : null,
            right: ringing ? 12.5 : 14,
            top: MediaQuery.paddingOf(context).top + (ringing ? 8 : 65),
            child: ListenableBuilder(
              listenable: call.voice,
              builder: (context, _) {
                if (call.voice.ended) return const SizedBox.shrink();
                return Material(
                  color: Colors.transparent,
                  child: GestureDetector(
                    key: const Key('call-restore'),
                    onTap: () {
                      final navigator = widget.navigator.currentState;
                      if (navigator == null || call.voice.ended) return;
                      ref.read(_dock.notifier).set(null);
                      unawaited(call.show(navigator));
                    },
                    child: Semantics(
                      button: true,
                      label: ringing ? '去接听' : '回到通话',
                      child: ringing
                          ? _CallReminder(call.peer)
                          : Image.asset(
                              'assets/ui/ic_calling.webp',
                              width: 56,
                              height: 56,
                            ),
                    ),
                  ),
                );
              },
            ),
          ),
      ],
    );
  }
}

void callOrder(BuildContext context, WidgetRef ref, FlowItem row) {
  if (ref.read(ledgerProvider).teen) return notice(context, '青少年模式下不可发起通话');
  if (ref.read(voiceProvider).busy) return notice(context, '请先退出当前语音房或通话');
  final voice = ref.read(voiceProvider).open(RtcScene.call, row.id);
  unawaited(
    _Conversation(
      voice,
      row.detail.split(' · ').first,
      incoming: false,
    ).show(Navigator.of(context, rootNavigator: true)),
  );
}

class _OrderCall extends ConsumerStatefulWidget {
  const _OrderCall(this.call);
  final _Conversation call;
  @override
  ConsumerState<_OrderCall> createState() => _CallState();
}

class _CallState extends ConsumerState<_OrderCall> {
  _Conversation get call => widget.call;
  RtcSession get voice => call.voice;
  final _recipient = GlobalKey();
  Timer? _clock;
  bool _minimized = false, _leaving = false;

  @override
  void initState() {
    super.initState();
    voice.addListener(_changed);
    _updateClock();
  }

  void _updateClock() {
    if (voice.ended) {
      _clock?.cancel();
      call.elapsed.stop();
    } else if (voice.active && voice.peerOnline) {
      call.elapsed.start();
      _clock ??= Timer.periodic(
        const Duration(seconds: 1),
        (_) => setState(() {}),
      );
    }
  }

  void _changed() {
    if (!mounted || _leaving) return;
    setState(_updateClock);
    if (voice.ended && call.elapsed.elapsedMicroseconds > 0) _end();
  }

  void _minimize() {
    if (_leaving || (!voice.active && voice.status != RtcStatus.incoming)) {
      return;
    }
    _minimized = true;
    _leaving = true;
    ref.read(_dock.notifier).set(call);
    Navigator.pop(context);
  }

  void _end() {
    if (_leaving) return;
    _leaving = true;
    final connected =
        call.elapsed.isRunning || call.elapsed.elapsedMicroseconds > 0;
    call.elapsed.stop();
    _clock?.cancel();
    unawaited(voice.close());
    final navigator = Navigator.of(context);
    if (connected && ref.read(sessionProvider).user != null) {
      // Remove any open composer or gift sheet along with the completed call.
      final route = ModalRoute.of(context);
      navigator.popUntil(
        (candidate) => candidate == route || candidate.isFirst,
      );
      navigator.pop();
      showModalBottomSheet<void>(
        context: navigator.overlay!.context,
        isScrollControlled: true,
        useRootNavigator: true,
        backgroundColor: Colors.transparent,
        builder: (_) => _CallResult(call),
      );
    } else {
      navigator.pop();
    }
  }

  @override
  void dispose() {
    voice.removeListener(_changed);
    if (!_minimized) unawaited(voice.close());
    _clock?.cancel();
    super.dispose();
  }

  Future<void> _compose(bool emoji) async {
    final text = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xff241438),
      builder: (_) => RoomComposer(emoji),
    );
    if (!mounted || text == null || voice.ended) return;
    setState(() {
      call.lines.add(text);
      if (call.lines.length > 100) call.lines.removeAt(0);
    });
  }

  Future<void> _gift() async {
    final gift = await showModalBottomSheet<RoomGift>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => RoomGiftPanel(
        seats: const [2],
        target: 2,
        direct: true,
        balance: ref.read(ledgerProvider).coins,
      ),
    );
    if (!mounted || gift == null || voice.ended) return;
    GiftStage.of(context)
        .play(GiftEvent(gift, call.peer, anchors: [_recipient]));
    notice(context, '仅在本机预览礼物，未发送或扣款');
  }

  void _games() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xff281f3e),
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                '选择游戏',
                style: TextStyle(fontSize: 17, color: Colors.white),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  for (final (title, type) in const [
                    ('桌球', Promo.billiards),
                    ('方块大师', Promo.blocks),
                    ('合成大西瓜', Promo.melon),
                  ])
                    Expanded(
                      child: TextButton(
                        onPressed: () {
                          Navigator.pop(context);
                          if (mounted) notice(this.context, '通话内游戏暂未接入');
                        },
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            PromoArt(type, size: 50),
                            const SizedBox(height: 10),
                            Text(
                              title,
                              style: const TextStyle(
                                fontSize: 12,
                                color: Colors.white,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  const Spacer(),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final coins = ref.watch(ledgerProvider.select((book) => book.coins));
    final self = ref.read(sessionProvider).user;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (popped, _) {
        if (popped) return;
        if (voice.active || voice.status == RtcStatus.incoming) {
          _minimize();
        } else {
          _end();
        }
      },
      child: Scaffold(
        resizeToAvoidBottomInset: false,
        backgroundColor: const Color(0xff281f3e),
        body: ColoredBox(
          color: const Color(0x1a000000),
          child: SafeArea(
            child: voice.ended && !_leaving
                ? RetryView(voice.error ?? '通话已结束', _end, label: '关闭')
                : _CallSurface(
                    call: call,
                    coins: coins,
                    selfName: self?.name ?? '我',
                    selfAvatar: self?.avatar ?? 7,
                    recipient: _recipient,
                    onHangUp: _end,
                    onMinimize: _minimize,
                    onCompose: _compose,
                    onGift: _gift,
                    onGames: _games,
                  ),
          ),
        ),
      ),
    );
  }
}
