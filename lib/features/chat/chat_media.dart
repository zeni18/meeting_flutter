part of 'chat.dart';

ImageProvider _photoSource(String url) {
  if (url.startsWith('asset:')) return AssetImage(url.substring(6));
  if (kIsWeb) return NetworkImage(url);
  return FileImage(File.fromUri(Uri.parse(url)));
}

class _ChatPhoto extends StatelessWidget {
  const _ChatPhoto(this.url, this.s);
  final String url;
  final double s;
  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: () => Navigator.push(
      context,
      MaterialPageRoute<void>(builder: (_) => _PhotoViewer(url)),
    ),
    child: ClipRRect(
      borderRadius: BorderRadius.circular(10 * s),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: 152 * s, maxHeight: 186 * s),
        child: Image(
          image: ResizeImage.resizeIfNeeded(512, null, _photoSource(url)),
          fit: BoxFit.contain,
          semanticLabel: '查看聊天图片',
          errorBuilder: (_, error, stack) =>
              Text('图片已失效', style: _font(12 * s, Colors.white54)),
        ),
      ),
    ),
  );
}

class _PhotoViewer extends StatelessWidget {
  const _PhotoViewer(this.url, {this.confirm = false});
  final String url;
  final bool confirm;
  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.black,
    body: SafeArea(
      child: Column(
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: IconButton(
              tooltip: '关闭图片',
              onPressed: () => Navigator.pop(context),
              icon: const Icon(Icons.close, color: Colors.white),
            ),
          ),
          Expanded(
            child: Center(
              child: Image(
                image: _photoSource(url),
                errorBuilder: (_, error, stack) => const Text('图片加载失败'),
                frameBuilder: (context, child, frame, sync) {
                  if (frame == null) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  return Column(
                    children: [
                      Expanded(
                        child: InteractiveViewer(
                          maxScale: 5,
                          child: SizedBox.expand(
                            child: FittedBox(fit: BoxFit.contain, child: child),
                          ),
                        ),
                      ),
                      if (confirm)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(22, 14, 22, 22),
                          child: Row(
                            children: [
                              TextButton(
                                onPressed: () => Navigator.pop(context),
                                child: const Text('取消'),
                              ),
                              const Spacer(),
                              FilledButton(
                                key: const Key('confirm-photo'),
                                onPressed: () => Navigator.pop(context, true),
                                child: const Text('发送图片'),
                              ),
                            ],
                          ),
                        ),
                    ],
                  );
                },
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

class _VoiceClip extends ConsumerWidget {
  const _VoiceClip(this.url, this.seconds, this.s, {this.mine = false});
  final String url;
  final int seconds;
  final double s;
  final bool mine;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final playing = ref.watch(playingProvider) == url;
    return Semantics(
      button: true,
      label: playing ? '停止语音' : '播放语音 $seconds 秒',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () async {
          try {
            await ref.read(playingProvider.notifier).toggle(url);
          } catch (_) {
            if (context.mounted) notice(context, '语音暂时无法播放');
          }
        },
        child: SizedBox(
          width: (66 + seconds.clamp(1, 60) * 1.65) * s,
          height: 20 * s,
          child: Row(
            textDirection: mine ? TextDirection.rtl : TextDirection.ltr,
            children: [
              if (playing)
                Icon(
                  Icons.stop_circle_outlined,
                  size: 18 * s,
                  color: Colors.white,
                )
              else
                Icon(
                  Icons.play_arrow_rounded,
                  size: 18 * s,
                  color: Colors.white,
                ),
              Expanded(child: _Waveform(s, playing: playing)),
              SizedBox(width: 7 * s),
              Text('$seconds″', style: _font(13 * s, Colors.white)),
            ],
          ),
        ),
      ),
    );
  }
}

class _Waveform extends StatefulWidget {
  const _Waveform(this.s, {this.playing = false, this.level});
  final double s;
  final bool playing;
  final double? level;
  @override
  State<_Waveform> createState() => _WaveformState();
}

class _WaveformState extends State<_Waveform>
    with SingleTickerProviderStateMixin {
  late final AnimationController motion = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 850),
  );
  @override
  void initState() {
    super.initState();
    if (widget.playing) motion.repeat();
  }

  @override
  void didUpdateWidget(_Waveform oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.playing == widget.playing) return;
    if (widget.playing) {
      motion.repeat();
    } else {
      motion.reset();
    }
  }

  @override
  void dispose() {
    motion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const peaks = [.25, .47, .85, .55, .35, .7, .95, .3, .5, .75, .45];
    return LayoutBuilder(
      builder: (_, box) {
        final n = (box.maxWidth / (widget.s * 4)).floor().clamp(1, 60);
        return AnimatedBuilder(
          animation: motion,
          builder: (_, child) => Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              for (int i = 0; i < n; i++)
                Container(
                  width: 2 * widget.s,
                  height:
                      box.maxHeight *
                      (.12 +
                          .85 *
                              peaks[(i +
                                      (motion.value * peaks.length).floor()) %
                                  peaks.length] *
                              (widget.level ?? 1)),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _HoldToRecord extends ConsumerStatefulWidget {
  const _HoldToRecord(
    this.s,
    this.onRecorded, {
    this.enabled = true,
    this.label = '按住说话',
  });
  final double s;
  final bool enabled;
  final String label;
  final void Function(String, int) onRecorded;
  @override
  ConsumerState<_HoldToRecord> createState() => _HoldToRecordState();
}

class _HoldToRecordState extends ConsumerState<_HoldToRecord>
    with WidgetsBindingObserver {
  ChatCapture? capture;
  bool held = false, cancelling = false, recording = false, finishing = false;
  int ticks = 0;
  double amplitude = 0;
  Timer? ticker;
  StreamSubscription<double>? levels;
  OverlayEntry? hud;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) finish(discard: true);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    held = false;
    clearHud();
    if (recording) unawaited(finish(discard: true));
    super.dispose();
  }

  void clearHud() {
    ticker?.cancel();
    levels?.cancel();
    levels = null;
    hud?.remove();
    hud?.dispose();
    hud = null;
  }

  bool get active =>
      mounted && held && (ModalRoute.of(context)?.isCurrent ?? false);
  Future<void> begin() async {
    if (!widget.enabled || capture != null || finishing) return;
    if (!useMock) {
      notice(context, '语音上传尚未接入');
      return;
    }
    held = true;
    cancelling = false;
    amplitude = 0;
    ticks = 0;
    final mic = ref.read(mediaDeviceProvider).createCapture();
    capture = mic;
    try {
      if (!await mic.hasPermission(request: false)) {
        if (!active) return;
        final granted = await mic.hasPermission(request: true);
        if (mounted) {
          notice(context, granted ? '已允许麦克风，请重新按住说话' : '请允许使用麦克风后再录音');
        }
        return;
      }
      if (!active) return;
      await ref.read(playingProvider.notifier).stop();
      if (!active) return;
      await mic.start();
      if (!mounted || !active) {
        await mic.cancel();
        return;
      }
      levels = mic.level.listen(
        (value) {
          amplitude = value;
        },
        onError: (_) {
          amplitude = 0;
        },
      );
      recording = true;
      hud = OverlayEntry(
        builder: (_) => _RecordHud(
          s: widget.s,
          cancelling: cancelling,
          seconds: ticks ~/ 10,
          level: amplitude,
        ),
      );
      Overlay.of(context).insert(hud!);
      ticker = Timer.periodic(const Duration(milliseconds: 100), (timer) {
        ticks = timer.tick;
        if (ticks >= 600) {
          finish();
          return;
        }
        hud?.markNeedsBuild();
      });
      setState(() {});
    } catch (_) {
      recording = false;
      clearHud();
      if (mounted) notice(context, '录音启动失败，请检查麦克风是否可用');
    } finally {
      if (!recording) {
        capture = null;
        await mic.dispose();
      }
    }
  }

  Future<void> finish({bool discard = false}) async {
    held = false;
    final mic = capture;
    if (mic == null || !recording || finishing) return;
    finishing = true;
    recording = false;
    final cancel = discard || cancelling;
    final short = ticks < 10;
    clearHud();
    if (mounted && !discard) setState(() {});
    try {
      if (cancel || short) {
        await mic.cancel();
        if (short && !cancel && mounted) notice(context, '说话时间太短');
        return;
      }
      final url = await mic.stop();
      if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
      if (url == null) {
        notice(context, '录音保存失败');
        return;
      }
      widget.onRecorded(url, (ticks / 10).round().clamp(1, 60));
    } catch (_) {
      if (mounted && !cancel) notice(context, '录音保存失败，请重试');
    } finally {
      capture = null;
      finishing = false;
      await mic.dispose();
      if (mounted) setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
    key: const Key('hold-record'),
    behavior: HitTestBehavior.opaque,
    onLongPressStart: (_) => begin(),
    onLongPressMoveUpdate: (details) {
      final next = details.offsetFromOrigin.dy < -52 * widget.s;
      if (next == cancelling) return;
      setState(() => cancelling = next);
      hud?.markNeedsBuild();
    },
    onLongPressCancel: () => finish(discard: true),
    onLongPressEnd: (_) => finish(),
    child: Center(
      child: Text(
        recording ? (cancelling ? '松开取消' : '松开发送') : widget.label,
        style: _font(14 * widget.s),
      ),
    ),
  );
}

class _RecordHud extends StatelessWidget {
  const _RecordHud({
    required this.s,
    required this.seconds,
    required this.cancelling,
    required this.level,
  });
  final double s, level;
  final int seconds;
  final bool cancelling;
  @override
  Widget build(BuildContext context) => Positioned.fill(
    child: IgnorePointer(
      child: Material(
        color: const Color(0x30000000),
        child: Center(
          child: Container(
            width: 178 * s,
            height: 158 * s,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20 * s),
              color: const Color(0xf7261739),
              border: Border.all(color: const Color(0x30ef82ff)),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (cancelling)
                  Icon(
                    Icons.undo_rounded,
                    color: const Color(0xffff748f),
                    size: 44 * s,
                  )
                else
                  SizedBox(
                    height: 44 * s,
                    width: 112 * s,
                    child: _Waveform(s * 1.4, level: level),
                  ),
                SizedBox(height: 10 * s),
                Text(
                  seconds >= 50
                      ? '还剩${60 - seconds}秒'
                      : '00:${seconds.toString().padLeft(2, '0')}',
                  style: _font(18 * s, Colors.white),
                ),
                SizedBox(height: 12 * s),
                Text(
                  cancelling ? '松开手指，取消发送' : '手指上滑，取消发送',
                  style: _font(
                    13 * s,
                    cancelling ? const Color(0xffff748f) : _pink,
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
