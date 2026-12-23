import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Tints the local ocean photograph, leaving the controls and avatars unchanged.
class RoomOcean extends StatelessWidget {
  const RoomOcean({super.key});
  @override
  Widget build(BuildContext context) => ClipRect(
    child: Stack(
      fit: StackFit.expand,
      children: [
        Transform.scale(
          scale: 1.065,
          alignment: Alignment.topCenter,
          child: ColorFiltered(
            // Keep the highlights on the water and lift the cyan midtones.
            colorFilter: const ColorFilter.matrix([
              .88, 0, 0, 0, 4, // red
              0, 1.10, 0, 0, -5, // green
              0, 0, 1.19, 0, -6, // blue
              0, 0, 0, 1, 0, // alpha
            ]),
            child: Image.asset('assets/ui/room_ocean.png', fit: BoxFit.cover),
          ),
        ),
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Color(0x20225e6a),
                Color(0x11206582),
                Color(0x940b1c26),
                Color(0x65082835),
              ],
              stops: [0, .39, .73, 1],
            ),
          ),
        ),
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: RadialGradient(
              center: Alignment(-.66, -.16),
              radius: .66,
              colors: [Color(0x5007caeb), Color(0x2600c4e7), Color(0x0000d6fc)],
              stops: [0, .43, 1],
            ),
          ),
        ),
      ],
    ),
  );
}

enum RoomRank {
  rookie('新人', 0xff238300, 0xff8eea20, 1),
  bronze('豪气初显', 0xff684330, 0xffffd79a, 5),
  gold('腰缠万贯', 0xff884120, 0xffffb827, 23),
  silver('初露锋芒', 0xff216383, 0xff89e3ff, 9),
  star('时代精英', 0xff822dd5, 0xffe18bff, 16),
  rose('名动一方', 0xffe71c73, 0xffff90d7, 33);

  const RoomRank(this.label, this.base, this.edge, this.level);
  final String label;
  final int base, edge, level;
}

class RoomBadge extends StatelessWidget {
  const RoomBadge(this.rank, {super.key, this.scale = 1});
  final RoomRank rank;
  final double scale;
  @override
  Widget build(BuildContext context) {
    final edge = Color(rank.edge);
    final base = Color(rank.base);
    final rookie = rank == RoomRank.rookie;
    return SizedBox(
      width: (rookie ? 32 : 50) * scale,
      height: 14 * scale,
      child: FittedBox(
        child: SizedBox(
          width: rookie ? 32 : 50,
          height: 14,
          child: Stack(
            alignment: Alignment.centerLeft,
            children: [
              Positioned(
                left: 1,
                right: 0,
                child: Container(
                  height: 11,
                  padding: const EdgeInsets.only(left: 12, right: 2),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [base, Color.lerp(base, edge, .33)!, base],
                    ),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: edge, width: .6),
                  ),
                  child: Text(
                    rank.label,
                    style: TextStyle(
                      fontSize: 7.6,
                      letterSpacing: 0,
                      height: 1,
                      color: Color.lerp(edge, Colors.white, .75),
                    ),
                  ),
                ),
              ),
              SizedBox.square(
                dimension: 13,
                child: CustomPaint(
                  painter: _Gem(base, edge),
                  child: Center(
                    child: rookie
                        ? const Icon(
                            Icons.star_rounded,
                            color: Colors.white,
                            size: 8,
                          )
                        : Text(
                            '${rank.level}',
                            style: TextStyle(
                              fontSize: rank.level < 10 ? 7 : 6,
                              height: 1,
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Gem extends CustomPainter {
  const _Gem(this.base, this.edge);
  final Color base, edge;
  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final path = Path()
      ..addPolygon(
        List.generate(
          6,
          (i) =>
              center +
              Offset.fromDirection(
                i * math.pi / 3 - math.pi / 2,
                size.width * .49,
              ),
        ),
        true,
      );
    canvas.drawPath(
      path,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Colors.white, edge, base, edge],
        ).createShader(Offset.zero & size),
    );
    canvas.drawCircle(center, size.width * .32, Paint()..color = base);
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = .6
        ..color = Colors.white70,
    );
  }

  @override
  bool shouldRepaint(_Gem old) => old.base != base || old.edge != edge;
}

/// Highlighted entry bubbles have a metallic rim and four small corner flourishes.
class ArrivalTrim extends CustomPainter {
  const ArrivalTrim();
  @override
  void paint(Canvas canvas, Size size) {
    final h = size.height;
    final rect = (Offset.zero & size).deflate(1);
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = h * .055
      ..shader = const LinearGradient(
        colors: [
          Color(0xffb78744),
          Color(0xffffebb8),
          Color(0xffa2784a),
          Color(0xffffd387),
        ],
      ).createShader(rect);
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, Radius.circular(h * .39)),
      stroke,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect.deflate(h * .07), Radius.circular(h * .31)),
      Paint()
        ..style = PaintingStyle.stroke
        ..color = const Color(0xfff7dcaa)
        ..strokeWidth = .45,
    );
    for (final right in [false, true]) {
      for (final bottom in [false, true]) {
        canvas.save();
        canvas.translate(right ? size.width : 0, bottom ? h : 0);
        canvas.scale((right ? -1 : 1) * h / 30, (bottom ? -1 : 1) * h / 30);
        for (int i = 0; i < 3; i++) {
          final leaf = Path()
            ..moveTo(5, 9)
            ..quadraticBezierTo(1, 7, -2, -2)
            ..quadraticBezierTo(5, 0, 5, 9);
          canvas.drawPath(
            leaf,
            Paint()
              ..color = i == 0
                  ? const Color(0xffe3a454)
                  : const Color(0xffffdd95),
          );
          canvas.translate(5, 9);
          canvas.rotate(.67);
          canvas.translate(-5, -9);
        }
        canvas.restore();
      }
    }
  }

  @override
  bool shouldRepaint(ArrivalTrim old) => false;
}

/// Star glints shared by the avatar frame and the gift catalogue.
class Glints extends CustomPainter {
  const Glints();
  @override
  void paint(Canvas canvas, Size size) {
    for (final (x, y, r) in [
      (.12, .21, .071),
      (.94, .45, .064),
      (.23, .9, .045),
      (.81, .12, .04),
      (.08, .68, .039),
    ]) {
      canvas.save();
      canvas.translate(size.width * x, size.height * y);
      final radius = size.shortestSide * r;
      canvas.drawCircle(
        Offset.zero,
        radius * .6,
        Paint()
          ..color = Colors.white70
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, radius * .6),
      );
      final shape = Path()..moveTo(0, -radius);
      for (int i = 0; i < 4; i++) {
        final a = i * math.pi / 2;
        final c = Offset.fromDirection(a - math.pi / 4, radius * .15);
        final p = Offset.fromDirection(a, radius);
        shape.quadraticBezierTo(c.dx, c.dy, p.dx, p.dy);
      }
      canvas.drawPath(shape, Paint()..color = Colors.white);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(Glints old) => false;
}

/// A local mic-state indicator, independent of the device microphone.
class SpeakingRings extends StatefulWidget {
  const SpeakingRings({super.key});
  @override
  State<SpeakingRings> createState() => _SpeakingRingsState();
}

class _SpeakingRingsState extends State<SpeakingRings>
    with SingleTickerProviderStateMixin {
  late final AnimationController phase = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1500),
  )..repeat();
  @override
  void dispose() {
    phase.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: CustomPaint(size: const Size.square(70), painter: _VoiceWave(phase)),
  );
}

class _VoiceWave extends CustomPainter {
  _VoiceWave(this.phase) : super(repaint: phase);
  final Animation<double> phase;
  @override
  void paint(Canvas canvas, Size size) {
    for (final offset in [0.0, .5]) {
      final t = (phase.value + offset) % 1;
      canvas.drawCircle(
        size.center(Offset.zero),
        28 + 7 * t,
        Paint()
          ..color = const Color(0xff72faff).withValues(alpha: (1 - t) * .85)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2 * (1 - t) + .6,
      );
    }
  }

  @override
  bool shouldRepaint(_VoiceWave old) => old.phase != phase;
}
