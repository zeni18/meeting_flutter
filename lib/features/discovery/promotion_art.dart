import 'package:material_ui/material_ui.dart';

enum Promo {
  chat,
  karaoke,
  games,
  billiards,
  blocks,
  melon,
  shield,
  microphone,
  star,
}

class PromoArt extends StatelessWidget {
  const PromoArt(this.type, {super.key, this.size = 34});
  final Promo type;
  final double size;
  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(size), painter: _PromoPainter(type));
}

class _PromoPainter extends CustomPainter {
  const _PromoPainter(this.type);
  final Promo type;
  @override
  bool shouldRepaint(_PromoPainter oldDelegate) => type != oldDelegate.type;

  @override
  void paint(Canvas c, Size size) {
    c.scale(size.width / 48, size.height / 48);
    final white = Paint()..color = Colors.white;
    Paint enamel(Rect rect, int light, int dark) =>
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(light), Color(dark)],
          ).createShader(rect);
    void orb(double x, double y, double r, int color) {
      final center = Offset(x, y);
      c.drawCircle(
        center,
        r,
        Paint()
          ..shader = RadialGradient(
            center: const Alignment(-.47, -.5),
            radius: .86,
            colors: [
              Colors.white,
              Color(color),
              Color.lerp(Color(color), Colors.black, .31)!,
            ],
            stops: const [0, .55, 1],
          ).createShader(Rect.fromCircle(center: center, radius: r)),
      );
    }

    void pill(
      double x,
      double y,
      double w,
      double h,
      double radius,
      int a,
      int b,
    ) {
      final r = Rect.fromLTWH(x, y, w, h);
      c.drawRRect(
        RRect.fromRectAndRadius(r, Radius.circular(radius)),
        enamel(r, a, b),
      );
    }

    void line(double x, double y, double a, double b, double w, int color) {
      c.drawLine(
        Offset(x, y),
        Offset(a, b),
        Paint()
          ..color = Color(color)
          ..strokeCap = StrokeCap.round
          ..strokeWidth = w,
      );
    }

    void turn(double x, double y, double angle) {
      c.translate(x, y);
      c.rotate(angle);
      c.translate(-x, -y);
    }

    const rect = Rect.fromLTWH(4, 4, 40, 40);
    switch (type) {
      case Promo.chat:
        c.drawPath(
          Path()
            ..moveTo(6, 27)
            ..lineTo(4, 36)
            ..lineTo(14, 32)
            ..close(),
          Paint()..color = const Color(0xffd9a6ff),
        );
        orb(17, 21, 15, 0xffe6b4ff);
        c.drawPath(
          Path()
            ..moveTo(43, 31)
            ..lineTo(46, 43)
            ..lineTo(34, 39)
            ..close(),
          Paint()..color = const Color(0xff9b63ff),
        );
        orb(30, 26, 15, 0xffba8aff);
      case Promo.karaoke:
      case Promo.microphone:
        final pink = type == Promo.karaoke;
        turn(24, 24, pink ? -.21 : .44);
        pill(
          19,
          19,
          10,
          27,
          5,
          pink ? 0xffff7aaf : 0xffffa120,
          pink ? 0xffec1b8c : 0xfff23097,
        );
        orb(24, 16, 13, pink ? 0xffff76be : 0xffffc04c);
        pill(8, 15, 32, 6, 3, 0xffffffff, 0xffdaacff);
        pill(21, 28, 3, 8, 1.5, 0xffffffff, 0xffffd7ab);
        c.drawCircle(const Offset(23, 39), 1.3, white);
      case Promo.games:
        c.drawPath(
          Path()
            ..moveTo(4, 23)
            ..cubicTo(8, 8, 11, 12, 24, 12)
            ..cubicTo(37, 12, 42, 8, 45, 25)
            ..cubicTo(51, 46, 39, 45, 32, 34)
            ..lineTo(16, 34)
            ..cubicTo(8, 46, -2, 44, 4, 23),
          enamel(rect, 0xffffffff, 0xff879cff),
        );
        line(10, 23, 20, 23, 4, 0xff5866d9);
        line(15, 18, 15, 28, 4, 0xff5866d9);
        orb(32, 24, 3.6, 0xffee57b4);
        orb(38, 19, 3.5, 0xff63eaff);
      case Promo.billiards:
        c.translate(3, 0);
        c.scale(.89);
        turn(24, 24, -.66);
        line(5, 6, 5, 43, 4, 0xffe5a64a);
        line(5, 5, 5, 16, 4, 0xfffff7af);
        orb(32, 15, 10, 0xffffcd24);
        orb(33, 34, 10, 0xfffd5b32);
        orb(21, 27, 11, 0xff44305e);
        c.drawCircle(const Offset(22, 27), 7, white);
        final ring = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..color = const Color(0xff331f4e);
        c.drawCircle(const Offset(22, 25), 2, ring);
        c.drawCircle(const Offset(22, 29), 2.3, ring);
      case Promo.blocks:
        turn(24, 24, -.42);
        for (final (x, y, color) in [
          (4.0, 18.0, 0xff02dbee),
          (4.0, 31.0, 0xffffa822),
          (17.0, 5.0, 0xfff143d3),
          (17.0, 18.0, 0xff57e987),
          (17.0, 31.0, 0xff56ccf2),
          (30.0, 18.0, 0xffffa72a),
          (30.0, 31.0, 0xfffb4976),
        ]) {
          pill(x, y, 12, 12, 3, 0xffffffff, color);
          pill(x + 1, y + 2, 10, 9, 2, color, color);
        }
      case Promo.melon:
        orb(12, 16, 7, 0xffff8184);
        orb(36, 13, 9, 0xffff5640);
        orb(23, 26, 17, 0xff60d942);
        for (final x in [17.0, 29.0]) {
          c.drawCircle(
            Offset(x, 26),
            2,
            Paint()..color = const Color(0xff43164c),
          );
        }
        c.drawArc(
          const Rect.fromLTWH(19, 26, 8, 7),
          0,
          3.14,
          false,
          Paint()
            ..color = const Color(0xff58234c)
            ..strokeWidth = 1.7
            ..style = PaintingStyle.stroke,
        );
      case Promo.shield:
        c.drawOval(
          const Rect.fromLTWH(-16, 39, 59, 7),
          enamel(rect, 0xfff5ffff, 0xff87b4ff),
        );
        c.drawOval(
          const Rect.fromLTWH(-14, 40, 55, 5),
          enamel(rect, 0xff90b4ff, 0xfffcfdff),
        );
        turn(24, 24, .25);
        final shield = Path()
          ..moveTo(24, 5)
          ..quadraticBezierTo(30, 10, 41, 11)
          ..quadraticBezierTo(42, 34, 24, 42)
          ..quadraticBezierTo(6, 34, 7, 11)
          ..quadraticBezierTo(18, 10, 24, 5);
        c.drawShadow(shield, const Color(0xff0033cc), 5, true);
        c.drawPath(shield, enamel(rect, 0xffecffff, 0xff54a9ff));
        c.translate(24, 24);
        c.scale(.87);
        c.translate(-24, -24);
        c.drawPath(shield, enamel(rect, 0xff95f4ff, 0xff504cff));
        line(16, 23, 22, 28, 4, 0xffffffff);
        line(22, 28, 32, 18, 4, 0xffffffff);
      case Promo.star:
        c.drawPath(
          Path()
            ..moveTo(24, 1)
            ..lineTo(32, 14)
            ..lineTo(47, 17)
            ..lineTo(37, 29)
            ..lineTo(39, 44)
            ..lineTo(24, 38)
            ..lineTo(9, 44)
            ..lineTo(11, 29)
            ..lineTo(1, 17)
            ..lineTo(16, 14)
            ..close(),
          enamel(rect, 0xfffff9af, 0xffff9d00),
        );
        line(17, 22, 17, 25, 3, 0xff65292d);
        line(30, 22, 30, 25, 3, 0xff65292d);
        c.drawArc(
          const Rect.fromLTWH(20, 25, 8, 7),
          0,
          3.14,
          false,
          Paint()
            ..color = const Color(0xffbb4144)
            ..strokeWidth = 2
            ..style = PaintingStyle.stroke,
        );
    }
  }
}
