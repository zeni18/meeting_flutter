part of 'order_call.dart';

// Android rounds dimensions independently before ConstraintLayout positions
// each view. Keep the same rounding for icons, baselines and packed chains.
class _Metrics {
  const _Metrics(this.density);
  final double density;
  double dp(num value) => (value * density).round() / density;
  // Android's solver adds half a pixel and truncates, including above y=0.
  double anchor(double value) => (value * density + .5).toInt() / density;
  double get balanceHeight => dp(21.45);
  double get labelHeight => dp(19.25);
  double get titleOffset => dp(4.36);
  double get nickHeight => dp(21);
  double get timeHeight => dp(17.8);
  double get timeTop => balanceHeight + dp(4);

  Widget text(
    String value,
    double sp, {
    bool bold = false,
    Color color = Colors.white,
  }) {
    final (height, baseline) = switch (sp) {
      16 => (balanceHeight, dp(16.73)),
      14 => (nickHeight, dp(17.1)),
      13 when bold => (timeHeight, dp(13.82)),
      13 => (labelHeight, dp(15.27)),
      12 => (timeHeight, dp(14.55)),
      _ => (dp(16), dp(13.09)),
    };
    return SizedBox(
      height: height,
      child: Baseline(
        baseline: baseline,
        baselineType: TextBaseline.alphabetic,
        child: Text(
          value,
          textAlign: TextAlign.center,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: dp(sp),
            height: 1,
            letterSpacing: 0,
            color: color,
            fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
            fontFamily: bold ? 'BadgeDigits' : null,
          ),
        ),
      ),
    );
  }
}

Widget _art(String name, double size) => Image.asset(
  'assets/ui/$name.${name == 'ic_calling_game' ? 'png' : 'webp'}',
  key: ValueKey(name),
  width: size,
  height: size,
  fit: BoxFit.fill,
  excludeFromSemantics: true,
  filterQuality: FilterQuality.low,
  gaplessPlayback: true,
);

Widget _button(String label, VoidCallback action, Widget child) => Semantics(
  label: label,
  button: true,
  child: GestureDetector(
    key: Key('call-$label'),
    behavior: HitTestBehavior.opaque,
    onTap: action,
    child: child,
  ),
);

class _CallSurface extends StatelessWidget {
  const _CallSurface({
    required this.call,
    required this.coins,
    required this.selfName,
    required this.selfAvatar,
    required this.recipient,
    required this.onHangUp,
    required this.onMinimize,
    required this.onCompose,
    required this.onGift,
    required this.onGames,
  });
  final _Conversation call;
  final String selfName;
  final int coins, selfAvatar;
  final GlobalKey recipient;
  final VoidCallback onHangUp, onMinimize, onGift, onGames;
  final ValueChanged<bool> onCompose;

  @override
  Widget build(BuildContext context) {
    final m = _Metrics(MediaQuery.devicePixelRatioOf(context));
    final d = m.dp;
    final voice = call.voice;
    final connected = voice.active;
    final incoming = call.incoming;
    return LayoutBuilder(
      builder: (context, box) {
        final width = box.maxWidth, height = box.maxHeight;
        final buttonSize = d(62);
        final small = d(35);
        final margin = d(16);
        final step =
            small + ((width - margin * 2 - 7 * small) / 6).clamp(0.0, d(10));
        final tagTop = m.titleOffset;
        final top = d(108);
        final pairedTop = tagTop + d(80);
        final size = d(100);
        final left = d((width - size * 2 - d(5)) * .5);
        final lower = height - d(8) - small;
        final pairBelow = pairedTop + size + m.labelHeight;
        final scoreTop = pairBelow + d(12);
        final toolbarTop = m.anchor(
          (m.timeTop + m.timeHeight + tagTop - d(55)) / 2,
        );
        final double sliderWidth = (width - d(32)).clamp(d(60), d(300));
        final sliderTop = d((height - d(60)) * .75);

        Widget bigButton(
          String label,
          String icon,
          double bias,
          VoidCallback action,
        ) => Positioned(
          left: d((width - buttonSize) * bias),
          bottom: d(60),
          width: buttonSize,
          child: _button(
            label,
            action,
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _art(icon, buttonSize),
                SizedBox(height: d(12)),
                m.text(label, 13),
              ],
            ),
          ),
        );

        Widget smallButton(
          String label,
          String asset,
          int index,
          VoidCallback action, {
          bool end = false,
        }) => Positioned(
          left: end ? null : margin + index * step,
          right: end ? margin + index * step : null,
          bottom: d(8),
          child: _button(label, action, _art(asset, small)),
        );

        Widget profile(bool caller) {
          final peer = caller == incoming;
          final x = left + (caller ? 0 : size + d(5));
          return Positioned(
            left: x,
            top: pairedTop,
            width: size,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Portrait(
                  peer ? 2 : selfAvatar,
                  size,
                  key: peer ? recipient : null,
                ),
                m.text(peer ? call.peer : selfName, 13),
              ],
            ),
          );
        }

        return Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned(
              left: d(12),
              top: 0,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    height: m.balanceHeight,
                    child: Padding(
                      padding: EdgeInsets.only(
                        top:
                            ((m.balanceHeight - d(16)) * m.density / 2)
                                .floor() /
                            m.density,
                      ),
                      child: Align(
                        alignment: Alignment.topCenter,
                        child: _art('ic_coin_normal', d(16)),
                      ),
                    ),
                  ),
                  SizedBox(width: d(4)),
                  m.text(coins.toString(), 16, bold: true),
                  SizedBox(width: d(6)),
                  Padding(
                    padding: EdgeInsets.only(top: tagTop),
                    child: m.text('我的金币', 11, color: const Color(0xffeeeeee)),
                  ),
                ],
              ),
            ),
            if (!connected) ...[
              Positioned(
                left: 0,
                right: 0,
                top: top,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Portrait(2, d(120)),
                    SizedBox(height: d(3)),
                    ConstrainedBox(
                      constraints: BoxConstraints(maxWidth: width - d(64)),
                      child: m.text(call.peer, 14),
                    ),
                  ],
                ),
              ),
              if (!incoming)
                bigButton('取消通话', 'btn_hang_up', .5, onHangUp)
              else if (!call.slide) ...[
                bigButton('拒绝', 'btn_hang_up', .26, onHangUp),
                bigButton('接听', 'btn_answer', .74, voice.answer),
              ] else ...[
                Positioned(
                  top: sliderTop,
                  left: d((width - sliderWidth) * .5),
                  width: sliderWidth,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _SlideAnswer(onAccept: voice.answer, height: d(60)),
                      SizedBox(height: d(20)),
                      m.text('向右滑到正确位置接听', 14),
                    ],
                  ),
                ),
                Positioned(
                  top: d(-8.73),
                  right: 0,
                  child: _button(
                    '拒绝',
                    onHangUp,
                    Row(
                      children: [
                        Padding(
                          padding: EdgeInsets.all(d(8)),
                          child: _art('btn_hang_up', d(41) - 2 * d(8)),
                        ),
                        Padding(
                          padding: EdgeInsets.only(bottom: d(.73)),
                          child: m.text('拒绝', 13),
                        ),
                        SizedBox(width: d(16)),
                      ],
                    ),
                  ),
                ),
              ],
            ] else ...[
              Positioned(
                top: m.timeTop,
                left: d(12),
                child: m.text(call.duration, 13, bold: true),
              ),
              Positioned(
                top: tagTop,
                left: 0,
                right: 0,
                height: d(320),
                child: const IgnorePointer(child: CallEffect()),
              ),
              profile(true),
              profile(false),
              Positioned(
                top: scoreTop,
                left: 0,
                right: 0,
                child: Center(
                  child: m.text('陪伴值 0', 12, color: const Color(0xffeeeeee)),
                ),
              ),
              if (voice.reconnecting ||
                  voice.error != null ||
                  !voice.peerOnline)
                Positioned(
                  top: scoreTop + m.timeHeight + d(8),
                  left: 0,
                  right: 0,
                  child: Center(
                    child: m.text(
                      voice.error ??
                          (voice.reconnecting ? '正在重新连接…' : '等待对方进入…'),
                      14,
                    ),
                  ),
                ),
              if (call.lines.isNotEmpty && lower > scoreTop + d(70))
                Positioned(
                  top: scoreTop + d(60),
                  bottom: small + d(16),
                  left: margin,
                  right: margin,
                  child: ListView.builder(
                    padding: EdgeInsets.zero,
                    itemCount: call.lines.length,
                    itemBuilder: (_, i) => Align(
                      alignment: Alignment.centerLeft,
                      child: Container(
                        margin: const EdgeInsets.only(bottom: 6),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black26,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Text(
                          '我（仅本机）  ${call.lines[i]}',
                          style: const TextStyle(
                            fontSize: 14,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              Positioned(
                top: toolbarTop,
                right: d(6),
                child: _button(
                  '挂断',
                  onHangUp,
                  Padding(
                    padding: EdgeInsets.all(d(10)),
                    child: _art('btn_hang_up', d(55) - 2 * d(10)),
                  ),
                ),
              ),
              smallButton('消息', 'ic_calling_msg', 0, () => onCompose(false)),
              smallButton('表情', 'ic_calling_face', 1, () => onCompose(true)),
              smallButton('礼物', 'ic_calling_gift', 2, onGift),
              smallButton('游戏', 'ic_calling_game', 3, onGames),
              smallButton(
                voice.muted ? '取消静音' : '静音',
                voice.muted ? 'ic_mic_close' : 'ic_mic_open',
                2,
                voice.toggleMicrophone,
                end: true,
              ),
              smallButton(
                voice.handsFree ? '听筒' : '免提',
                voice.handsFree ? 'ic_route_speaker' : 'ic_route_earphone',
                1,
                voice.toggleOutput,
                end: true,
              ),
              smallButton('缩小通话', 'ic_call_zoom_out', 0, onMinimize, end: true),
            ],
          ],
        );
      },
    );
  }
}

class _SlideAnswer extends StatefulWidget {
  const _SlideAnswer({required this.height, required this.onAccept});
  final double height;
  final VoidCallback onAccept;

  @override
  State<_SlideAnswer> createState() => _SlideState();
}

class _SlideState extends State<_SlideAnswer> {
  double offset = 0;
  bool dragging = false;
  void reset() => setState(() {
    dragging = false;
    offset = 0;
  });
  @override
  Widget build(BuildContext context) => SizedBox(
    height: widget.height,
    child: LayoutBuilder(
      builder: (_, box) {
        final distance = box.maxWidth - widget.height;
        return Semantics(
          button: true,
          label: '向右滑动接听',
          onTap: widget.onAccept,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: const Color(0x4d000000),
              borderRadius: BorderRadius.circular(160),
            ),
            child: Stack(
              children: [
                AnimatedPositioned(
                  left: offset,
                  top: 0,
                  duration: dragging
                      ? Duration.zero
                      : const Duration(milliseconds: 180),
                  child: GestureDetector(
                    key: const Key('call-slider'),
                    onHorizontalDragStart: (_) =>
                        setState(() => dragging = true),
                    onHorizontalDragUpdate: (event) => setState(
                      () => offset = (offset + event.delta.dx).clamp(
                        0.0,
                        distance,
                      ),
                    ),
                    onHorizontalDragCancel: reset,
                    onHorizontalDragEnd: (_) {
                      if (offset >= distance * .9) widget.onAccept();
                      reset();
                    },
                    child: _art('ic_slide_accept', widget.height),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}

class _CallReminder extends StatelessWidget {
  const _CallReminder(this.name);
  final String name;
  @override
  Widget build(BuildContext context) => AspectRatio(
    aspectRatio: 350 / 78,
    child: DecoratedBox(
      decoration: const BoxDecoration(
        image: DecorationImage(
          image: AssetImage('assets/ui/bg_call_remind.webp'),
          fit: BoxFit.fill,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.only(left: 12, right: 10),
        child: Row(
          children: [
            const Portrait(2, 50),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white, fontSize: 14),
                  ),
                  const SizedBox(height: 5),
                  const Text(
                    '邀请你语音通话…',
                    style: TextStyle(color: Color(0xffdbc0ef), fontSize: 12),
                  ),
                ],
              ),
            ),
            DecoratedBox(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(50),
              ),
              child: const Padding(
                padding: EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                child: Text(
                  '去接听',
                  style: TextStyle(fontSize: 13, color: Color(0xffee60f8)),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
