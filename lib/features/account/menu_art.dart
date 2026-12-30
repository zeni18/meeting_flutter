import 'package:material_ui/material_ui.dart';

import '../../shared/widgets.dart';

const minePanel = Color(0xff2e0c47);
const mineInk = Color(0xffeae6ff);

/// The menu atlas has six rows of four 115px cells. Row five ends in an empty cell.
/// The guide icons have a separate row. Flutter paints menu titles and tip text.
class MineIcon extends StatelessWidget {
  const MineIcon(this.index, this.u, {this.guide = false, super.key});
  final int index;
  final double u;
  final bool guide;
  @override
  Widget build(BuildContext context) {
    final columns = guide ? 3 : 4;
    final rows = guide ? 1 : 6;
    final side = (guide ? 144 : 115) * u;
    return SizedBox.square(
      dimension: side,
      child: ClipRect(
        child: OverflowBox(
          minWidth: columns * side,
          maxWidth: columns * side,
          minHeight: rows * side,
          maxHeight: rows * side,
          alignment: Alignment(
            (index % columns) * 2 / (columns - 1) - 1,
            rows == 1 ? 0 : (index ~/ columns) * 2 / (rows - 1) - 1,
          ),
          child: Image.asset(
            guide ? 'assets/ui/mine_guides.png' : 'assets/ui/mine_menu.png',
            fit: BoxFit.fill,
            excludeFromSemantics: true,
            filterQuality: FilterQuality.low,
          ),
        ),
      ),
    );
  }
}

class MinePortrait extends StatelessWidget {
  const MinePortrait(this.avatar, this.frame, this.u, {super.key});
  final int avatar;
  final String frame;
  final double u;
  @override
  Widget build(BuildContext context) {
    final gold = frame == '皇冠头像框';
    final other = !gold && frame.endsWith('头像框');
    return SizedBox.square(
      dimension: 270 * u,
      child: Stack(
        alignment: Alignment.center,
        children: [
          if (other)
            Container(
              width: 199 * u,
              height: 199 * u,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  colors: [
                    Color(0xfff0c1ff),
                    Color(0xff773ffe),
                    Color(0xffff4da4),
                  ],
                ),
              ),
            ),
          Portrait(avatar, 188 * u),
          if (gold) ...[
            Positioned.fill(child: CustomPaint(painter: const _Feathers())),
            Positioned.fill(
              child: Image.asset(
                'assets/ui/mine_rim.png',
                excludeFromSemantics: true,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// The transparent rim stops outside the face. Paint the inner ring and wing
// highlights independently so they can overlap any profile photo.
class _Feathers extends CustomPainter {
  const _Feathers();
  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 270);
    const center = Offset(135, 135);
    const copper = Color(0xffcd6813),
        gold = Color(0xffffb42b),
        light = Color(0xfffef4b2),
        white = Colors.white;
    final bounds = Rect.fromCircle(center: center, radius: 100);
    canvas.drawCircle(
      center,
      96,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 11
        ..shader = const SweepGradient(
          colors: [gold, copper, light, gold, light, white, gold, light, gold],
        ).createShader(bounds),
    );
    canvas.drawCircle(
      center,
      91,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..color = light,
    );
    void inlay(Path path, List<Color> colors) {
      canvas.drawPath(
        path,
        Paint()
          ..shader = LinearGradient(colors: colors)
              .createShader(path.getBounds()),
      );
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..strokeJoin = StrokeJoin.round
          ..color = white,
      );
    }

    for (final mirror in [false, true]) {
      canvas.save();
      if (mirror) {
        canvas.translate(270, 0);
        canvas.scale(-1, 1);
      }
      inlay(
        Path()
          ..moveTo(45, 163)
          ..quadraticBezierTo(31, 145, 36, 133)
          ..cubicTo(46, 125, 47, 116, 42, 108)
          ..cubicTo(54, 117, 67, 145, 45, 163),
        [gold, copper, white, light, gold],
      );
      inlay(
        Path()
          ..moveTo(44, 144)
          ..cubicTo(57, 121, 38, 108, 51, 88)
          ..cubicTo(52, 105, 88, 124, 47, 158)
          ..quadraticBezierTo(59, 144, 54, 127)
          ..quadraticBezierTo(52, 143, 44, 144),
        [light, gold, white, gold, light],
      );
      inlay(
        Path()
          ..moveTo(53, 143)
          ..cubicTo(73, 114, 37, 102, 76, 71)
          ..cubicTo(56, 111, 89, 104, 53, 143),
        [light, gold, white, gold],
      );
      inlay(
        Path()
          ..moveTo(65, 103)
          ..cubicTo(52, 70, 77, 67, 98, 64)
          ..cubicTo(74, 72, 84, 95, 65, 103),
        [light, white, light],
      );
      canvas.restore();
    }
    inlay(
      Path()
        ..moveTo(126, 34)
        ..lineTo(135, 23)
        ..lineTo(144, 34)
        ..lineTo(135, 49)
        ..close(),
      [copper, light, white, gold, copper],
    );
  }

  @override
  bool shouldRepaint(_Feathers oldDelegate) => false;
}

class MineMedal extends StatelessWidget {
  const MineMedal.verified(this.u, {super.key})
    : asset = 'verified',
      label = '实名',
      width = 94,
      level = null;
  const MineMedal.noble(this.u, {super.key})
    : asset = 'noble',
      label = '男爵',
      width = 96,
      level = null;
  const MineMedal.wealth(this.u, this.level, {super.key})
    : asset = 'wealth',
      label = '腰缠万贯',
      width = 159;
  final String asset, label;
  final double u;
  final int width;
  final int? level;

  @override
  Widget build(BuildContext context) => Semantics(
    label: level == null ? label : '豪气 $level 级 $label',
    excludeSemantics: true,
    child: SizedBox(
      width: width * u,
      height: 46 * u,
      child: Stack(
        children: [
          Positioned.fill(
            child: Image.asset('assets/ui/mine_$asset.png', fit: BoxFit.fill),
          ),
          if (level != null)
            Positioned(
              left: 31 * u,
              top: 18 * u,
              width: 29 * u,
              height: 24 * u,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  '$level',
                  textScaler: TextScaler.noScaling,
                  style: TextStyle(
                    fontSize: 22 * u,
                    fontWeight: FontWeight.bold,
                    fontFamily: 'BadgeDigits',
                    color: Colors.white,
                    letterSpacing: 0,
                    height: 1,
                    shadows: const [
                      Shadow(color: Color(0xff883c02), blurRadius: 2),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    ),
  );
}
