part of 'gift_stage.dart';

const _tints = [
  0xffffb131,
  0xff70ffc6,
  0xffff8497,
  0xffffd358,
  0xffff83e3,
  0xffffba81,
  0xffff6696,
  0xffffbd5b,
  0xffff406b,
  0xffba8bff,
  0xffffc03e,
  0xffc596ff,
  0xff58e4ff,
  0xff5eeaff,
  0xffff8dc0,
  0xffff87e9,
];

class _GiftScene extends StatefulWidget {
  const _GiftScene(this.run, this.clock, this.reduced, {super.key});
  final _Run run;
  final Animation<double> clock;
  final bool reduced;
  @override
  State<_GiftScene> createState() => _GiftSceneState();
}

class _GiftSceneState extends State<_GiftScene> {
  // Read rendered anchors after layout, including the room's FittedBox transform.
  List<Offset> destinations(Size size) {
    final box = context.findRenderObject() as RenderBox?;
    final points = <Offset>[];
    if (box != null && box.hasSize) {
      for (final key in widget.run.event.anchors) {
        final target = key.currentContext?.findRenderObject();
        if (target is! RenderBox || !target.attached || !target.hasSize) {
          continue;
        }
        final point = box.globalToLocal(
          target.localToGlobal(target.size.center(Offset.zero)),
        );
        if ((Offset.zero & size).contains(point)) points.add(point);
      }
    }
    if (points.isEmpty) points.add(Offset(size.width * .5, 32));
    return points;
  }

  @override
  Widget build(BuildContext context) {
    final run = widget.run;
    final event = run.event;
    final art = event.gift.art;
    final tint = Color(_tints[art]);
    final clock = widget.clock;
    final reduced = widget.reduced;
    return LayoutBuilder(
      builder: (_, constraints) {
        final size = constraints.biggest;
        final center = size.center(Offset.zero);
        final scale = math.min(
          1.35,
          math.min(size.width / 375, size.height / 600),
        );
        final diameter = 152 * scale;
        return Stack(
          fit: StackFit.expand,
          children: [
            IgnorePointer(
              child: RepaintBoundary(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (!reduced) ...[
                      CustomPaint(painter: _Glow(clock, tint, art)),
                      Center(
                        child: SizedBox(
                          width: math.min(size.width, 540),
                          height: size.height,
                          child: GiftSvga(art, clock),
                        ),
                      ),
                    ],
                    AnimatedBuilder(
                      animation: clock,
                      builder: (_, child) {
                        final t = reduced ? .4 : clock.value;
                        final enter = Curves.easeOutBack.transform(
                          (t / .23).clamp(0, 1),
                        );
                        final exit = ((t - .59) / .09).clamp(0.0, 1.0);
                        final spin = t * math.pi * 4;
                        final drift = Offset(
                          switch (art) {
                            7 => 24 * math.sin(spin),
                            12 => 15 * math.cos(spin),
                            15 =>
                              230 *
                                  math
                                      .pow(1 - (t / .31).clamp(0, 1), 2)
                                      .toDouble(),
                            _ => 0.0,
                          },
                          switch (art) {
                            2 || 5 || 7 => -16 * math.sin(spin).abs(),
                            10 => -145 * (1 - enter),
                            15 =>
                              -130 *
                                  math
                                      .pow(1 - (t / .31).clamp(0, 1), 2)
                                      .toDouble(),
                            _ => 66 * (1 - enter) + 5 * math.sin(spin),
                          },
                        );
                        final angle = switch (art) {
                          1 || 4 => -.9 * (1 - enter),
                          8 || 11 => .12 * math.sin(spin),
                          12 => .18 * math.sin(spin),
                          _ => .045 * math.sin(spin),
                        };
                        final start = center + drift * scale;
                        return Stack(
                          children: [
                            if (exit < 1)
                              Positioned.fromRect(
                                rect: Rect.fromCenter(
                                  center: start,
                                  width: diameter,
                                  height: diameter,
                                ),
                                child: Transform.rotate(
                                  angle: angle,
                                  child: Transform.scale(
                                    scale: enter * (1 - exit * .79),
                                    child: GiftArt(
                                      art,
                                      diameter,
                                      key: ValueKey('gift-hero-$art'),
                                    ),
                                  ),
                                ),
                              ),
                            if (t > .64)
                              for (final (i, end) in destinations(size).indexed)
                                _flight(i, art, center, end, t, tint, scale),
                            if (t < .78)
                              Positioned(
                                top: center.dy + diameter * .59,
                                left: 16,
                                right: 16,
                                child: Opacity(
                                  opacity: math.min(
                                    (t / .15).clamp(0.0, 1.0),
                                    ((.78 - t) / .13).clamp(0.0, 1.0),
                                  ),
                                  child: child,
                                ),
                              ),
                          ],
                        );
                      },
                      child: Center(child: _combo(tint)),
                    ),
                  ],
                ),
              ),
            ),
            if (event.repeat != null && size.height >= 300)
              Positioned(
                right: math.max(14, (size.width - 500) / 2),
                bottom: math.min(164 * scale, size.height * .28),
                child: _repeat(tint),
              ),
          ],
        );
      },
    );
  }

  Widget _combo(Color tint) {
    final run = widget.run;
    final event = run.event;
    final reduced = widget.reduced;
    return Container(
      constraints: const BoxConstraints(maxWidth: 340),
      padding: const EdgeInsets.fromLTRB(15, 2, 15, 3),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            const Color(0xee241632),
            Color.lerp(const Color(0xff2a143c), tint, .28)!,
          ],
        ),
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: tint, width: 1.2),
        boxShadow: [
          BoxShadow(color: tint.withValues(alpha: .28), blurRadius: 14),
        ],
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '${event.sender} → ${event.target}   ${event.gift.name}  ',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
            TweenAnimationBuilder<double>(
              key: ValueKey(run.count),
              tween: Tween(begin: reduced ? 1.0 : 1.55, end: 1.0),
              duration: const Duration(milliseconds: 330),
              curve: Curves.easeOutBack,
              builder: (_, v, child) => Transform.scale(scale: v, child: child),
              child: Text(
                '×${run.count}',
                key: const Key('gift-combo-count'),
                style: const TextStyle(
                  fontFamily: 'BadgeDigits',
                  fontSize: 28,
                  fontWeight: FontWeight.w900,
                  fontStyle: FontStyle.italic,
                  color: Color(0xffffdf82),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _repeat(Color tint) {
    final event = widget.run.event;
    final reduced = widget.reduced;
    final clock = widget.clock;
    return Semantics(
      button: true,
      label: '连送${event.gift.name}，每次${event.gift.cost}模拟金币',
      child: GestureDetector(
        key: const Key('gift-repeat'),
        onTap: event.repeat,
        child: Container(
          width: 64,
          height: 64,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xffffb438), Color(0xfff3307a), Color(0xff9526ea)],
            ),
            boxShadow: [
              BoxShadow(color: tint.withValues(alpha: .45), blurRadius: 14),
            ],
          ),
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (!reduced)
                AnimatedBuilder(
                  animation: clock,
                  builder: (_, _) => CircularProgressIndicator(
                    value: 1 - clock.value,
                    strokeWidth: 3,
                    color: const Color(0xffffecad),
                  ),
                ),
              Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      '连送',
                      style: TextStyle(
                        fontSize: 16,
                        color: Colors.white,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    Text(
                      '×${event.gift.count}',
                      style: const TextStyle(fontSize: 12, color: Colors.white),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _flight(
    int i,
    int art,
    Offset start,
    Offset end,
    double time,
    Color color,
    double scale,
  ) {
    if (time < .64 + i * .008) return const SizedBox.shrink();
    final p = ((time - .64 - i * .008) / .22).clamp(0.0, 1.0);
    final fade = ((1 - time) / .08).clamp(0.0, 1.0);
    final at =
        Offset.lerp(start, end, p)! +
        Offset((i.isEven ? -1 : 1) * 36, -68) * (scale * 4 * p * (1 - p));
    final d = (40 - 12 * p) * scale;
    return Positioned.fromRect(
      rect: Rect.fromCenter(center: at, width: d, height: d),
      child: Opacity(
        opacity: fade,
        child: DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(
              colors: [
                Colors.white.withValues(alpha: .72),
                color.withValues(alpha: .45),
                color.withValues(alpha: 0),
              ],
            ),
            boxShadow: [
              BoxShadow(
                color: color.withValues(alpha: .35),
                blurRadius: 10,
                spreadRadius: p == 1 ? 10 * (1 - fade) : 1,
              ),
            ],
          ),
          child: GiftArt(art, d, key: ValueKey('gift-flight-$i')),
        ),
      ),
    );
  }
}

class _Glow extends CustomPainter {
  _Glow(this.clock, this.color, this.art) : super(repaint: clock);
  final Animation<double> clock;
  final Color color;
  final int art;
  @override
  void paint(Canvas canvas, Size size) {
    final t = clock.value;
    final alpha = math.min(t * 7, (.83 - t) * 5).clamp(0.0, 1.0);
    if (alpha == 0) return;
    final center = size.center(Offset.zero);
    final radius = math.min(size.shortestSide * .52, 240.0);
    final paint = Paint()..color = Colors.black.withValues(alpha: .28 * alpha);
    canvas.drawRect(Offset.zero & size, paint);
    paint.shader = RadialGradient(
      colors: [
        color.withValues(alpha: .87 * alpha),
        color.withValues(alpha: .35 * alpha),
        color.withValues(alpha: 0),
      ],
    ).createShader(Rect.fromCircle(center: center, radius: radius));
    paint.color = Colors.white;
    canvas.drawCircle(center, radius, paint);
    paint.shader = null;
    canvas.translate(center.dx, center.dy);
    for (var i = 0; i < 24; i++) {
      final a = math.pi * i / 12 + t * (art.isEven ? 1 : -1);
      final pulse = math.sin(i * 17 + t * 14).abs();
      final d =
          radius *
          (.43 + .43 * ((i * 13 + art) % 24) / 24 + .08 * math.sin(t * 8 + i));
      final x = d * math.cos(a), y = d * math.sin(a);
      paint.color = Color.lerp(
        color,
        Colors.white,
        pulse,
      )!.withValues(alpha: alpha * pulse);
      final r = 1 + 4 * pulse;
      canvas.drawPath(
        Path()
          ..moveTo(x - r, y)
          ..quadraticBezierTo(x, y, x, y - 1.6 * r)
          ..quadraticBezierTo(x, y, x + r, y)
          ..quadraticBezierTo(x, y, x, y + 1.6 * r)
          ..quadraticBezierTo(x, y, x - r, y),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_Glow old) => old.art != art || old.clock != clock;
}
