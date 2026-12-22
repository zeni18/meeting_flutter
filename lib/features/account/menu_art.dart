import 'package:material_ui/material_ui.dart';

/// Menu glyphs use the same 36-unit canvas so the two icon weights align.
enum MenuArt {
  wallet,
  member,
  crown,
  tasks,
  microphone,
  invite,
  shirt,
  gift,
  level,
  bond,
  guard,
  room,
  feed,
  garden,
  orders,
  reply,
  sound,
  blocked,
  duel,
  score,
  youth,
  support,
  settings,
}

class MenuPainter extends CustomPainter {
  const MenuPainter(this.art);
  final MenuArt art;
  @override
  bool shouldRepaint(MenuPainter oldDelegate) => oldDelegate.art != art;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 36, size.height / 36);
    const center = Offset(18, 18);
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = 1.9
      ..color = const Color(0xffbcaccd);
    final white = Paint()..color = Colors.white;
    Paint fill(int a, int b, [int? c]) => Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(a), Color(b), if (c != null) Color(c)],
      ).createShader(const Rect.fromLTWH(2, 2, 32, 32));
    void box(
      double x,
      double y,
      double w,
      double h,
      double radius,
      Paint paint,
    ) => canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(x, y, w, h),
        Radius.circular(radius),
      ),
      paint,
    );
    void line(double a, double b, double c, double d) =>
        canvas.drawLine(Offset(a, b), Offset(c, d), stroke);
    void path(Path p) => canvas.drawPath(p, stroke);
    void mirror(void Function() draw) {
      draw();
      canvas.save();
      canvas.translate(36, 0);
      canvas.scale(-1, 1);
      draw();
      canvas.restore();
    }

    switch (art) {
      case MenuArt.wallet:
        box(1, 5, 34, 27, 7, fill(0xffff94ff, 0xffa31cff, 0xff6d23e9));
        box(20, 15, 15, 9, 3, fill(0xff9722fd, 0xffbc67ff, 0xfffa9dff));
        canvas.drawCircle(const Offset(24, 19.5), 1.6, white);
      case MenuArt.member:
        canvas.drawPath(
          Path()
            ..moveTo(10, 5)
            ..lineTo(25, 5)
            ..quadraticBezierTo(27, 5, 33, 15)
            ..lineTo(20, 31)
            ..quadraticBezierTo(18, 33, 16, 31)
            ..lineTo(3, 16)
            ..quadraticBezierTo(2, 15, 10, 5),
          fill(0xfffff193, 0xffffa100, 0xffffea77),
        );
        stroke
          ..color = Colors.white
          ..strokeWidth = 3;
        path(
          Path()
            ..moveTo(12, 16)
            ..lineTo(18, 21)
            ..lineTo(24, 16),
        );
      case MenuArt.crown:
        canvas.drawPath(
          Path()
            ..moveTo(3, 12)
            ..quadraticBezierTo(2, 8, 11, 14)
            ..lineTo(17, 5)
            ..quadraticBezierTo(18, 3, 20, 6)
            ..lineTo(25, 14)
            ..quadraticBezierTo(35, 7, 33, 13)
            ..lineTo(30, 27)
            ..quadraticBezierTo(29, 32, 18, 32)
            ..quadraticBezierTo(7, 32, 6, 27)
            ..close(),
          fill(0xffffeb91, 0xffffae30, 0xffed6a3b),
        );
        stroke
          ..color = Colors.white
          ..strokeWidth = 2.6;
        canvas.drawCircle(const Offset(18, 21), 4, stroke);
      case MenuArt.tasks:
        box(4, 5, 28, 27, 5, fill(0xffffba65, 0xffff5c36, 0xffffdd6a));
        stroke.color = Colors.white;
        path(
          Path()
            ..moveTo(9, 13)
            ..lineTo(11, 15)
            ..lineTo(14, 11),
        );
        line(18, 13, 26, 13);
        canvas.drawCircle(const Offset(11, 22), 2.5, stroke);
        line(18, 22, 26, 22);
      case MenuArt.microphone:
        canvas.drawCircle(
          const Offset(18, 16),
          15,
          fill(0xfffff4fd, 0xfffc6ffc, 0xff7027ff),
        );
        box(14, 7, 8, 16, 4, white);
        stroke.color = Colors.white;
        path(
          Path()
            ..moveTo(10, 16)
            ..cubicTo(10, 29, 26, 29, 26, 16),
        );
        stroke
          ..color = const Color(0xfffb79ff)
          ..strokeWidth = 3;
        line(18, 26, 18, 32);
        line(12, 32, 24, 32);
      case MenuArt.invite:
        box(4, 2, 28, 32, 7, fill(0xffff9778, 0xffff2927, 0xffff9c67));
        stroke.color = const Color(0xffffd698);
        path(
          Path()
            ..moveTo(5, 10)
            ..quadraticBezierTo(18, 17, 31, 10),
        );
        canvas.drawCircle(const Offset(18, 14), 6, white);
        stroke
          ..color = const Color(0xffff8c54)
          ..strokeWidth = 1.5;
        line(15, 11, 18, 14);
        line(21, 11, 18, 14);
        line(18, 14, 18, 17);
        line(15, 15, 21, 15);
      case MenuArt.shirt:
        canvas.drawPath(
          Path()
            ..moveTo(10, 4)
            ..quadraticBezierTo(18, 10, 26, 4)
            ..lineTo(35, 13)
            ..lineTo(29, 20)
            ..lineTo(26, 18)
            ..lineTo(26, 29)
            ..quadraticBezierTo(26, 32, 23, 32)
            ..lineTo(13, 32)
            ..quadraticBezierTo(10, 32, 10, 29)
            ..lineTo(10, 18)
            ..lineTo(7, 20)
            ..lineTo(1, 13)
            ..close(),
          fill(0xffff94f5, 0xffda409d, 0xffff8c78),
        );
        stroke.color = Colors.white;
        path(
          Path()
            ..moveTo(14, 13)
            ..quadraticBezierTo(18, 20, 22, 13),
        );
      case MenuArt.gift:
        final violet = fill(0xffd761ff, 0xff7f11f8, 0xffb05bff);
        box(5, 13, 26, 19, 3, violet);
        box(1, 10, 34, 5, 2.5, violet);
        mirror(() => canvas.drawCircle(const Offset(13, 9), 5, violet));
        stroke
          ..color = const Color(0xffffbbff)
          ..strokeWidth = 3;
        line(18, 19, 18, 27);
      case MenuArt.level:
        path(
          Path()
            ..moveTo(14, 6)
            ..quadraticBezierTo(18, -1, 22, 6)
            ..quadraticBezierTo(31, 4, 30, 13)
            ..quadraticBezierTo(37, 18, 30, 23)
            ..quadraticBezierTo(30, 31, 22, 30)
            ..quadraticBezierTo(18, 37, 14, 30)
            ..quadraticBezierTo(5, 31, 6, 23)
            ..quadraticBezierTo(-1, 18, 6, 13)
            ..quadraticBezierTo(5, 4, 14, 6),
        );
        path(
          Path()
            ..moveTo(10, 15)
            ..lineTo(10, 21)
            ..lineTo(14, 21)
            ..moveTo(16, 15)
            ..lineTo(19, 21)
            ..lineTo(22, 15),
        );
        line(25, 17, 27, 17);
        line(26, 16, 26, 18);
      case MenuArt.bond:
        mirror(
          () => path(
            Path()
              ..moveTo(19, 31)
              ..cubicTo(4, 32, -4, -4, 15, 7)
              ..cubicTo(27, 14, 29, 30, 19, 31),
          ),
        );
      case MenuArt.guard:
        mirror(
          () => path(
            Path()
              ..moveTo(18, 11)
              ..cubicTo(11, -3, 0, 14, 18, 23)
              ..lineTo(18, 31)
              ..moveTo(4, 15)
              ..quadraticBezierTo(6, 23, 14, 26),
          ),
        );
      case MenuArt.room:
        path(
          Path()
            ..moveTo(5, 14)
            ..lineTo(18, 5)
            ..lineTo(31, 14)
            ..lineTo(31, 31)
            ..lineTo(22, 31)
            ..lineTo(22, 21)
            ..lineTo(14, 21)
            ..lineTo(14, 31)
            ..lineTo(5, 31)
            ..close(),
        );
      case MenuArt.feed:
      case MenuArt.reply:
        path(
          Path()
            ..moveTo(22, 31)
            ..lineTo(16, 27)
            ..lineTo(8, 27)
            ..quadraticBezierTo(5, 27, 5, 24)
            ..lineTo(5, 8)
            ..quadraticBezierTo(5, 5, 8, 5)
            ..lineTo(28, 5)
            ..quadraticBezierTo(31, 5, 31, 8)
            ..lineTo(31, 24)
            ..quadraticBezierTo(31, 27, 27, 27),
        );
        if (art == MenuArt.feed) {
          line(12, 12, 17, 12);
          line(12, 19, 23, 19);
        } else {
          path(
            Path()
              ..moveTo(16, 10)
              ..lineTo(11, 14)
              ..lineTo(16, 18)
              ..moveTo(11, 14)
              ..quadraticBezierTo(24, 13, 24, 22),
          );
        }
      case MenuArt.garden:
        mirror(
          () => path(
            Path()
              ..moveTo(18, 5)
              ..lineTo(14, 11)
              ..lineTo(6, 9)
              ..quadraticBezierTo(4, 24, 18, 24)
              ..lineTo(18, 31)
              ..moveTo(6, 27)
              ..quadraticBezierTo(13, 28, 15, 31),
          ),
        );
      case MenuArt.orders:
        box(6, 5, 24, 25, 3, stroke);
        line(12, 13, 24, 13);
        line(12, 18, 24, 18);
        line(12, 23, 24, 23);
      case MenuArt.sound:
        canvas.drawCircle(center, 14, stroke);
        for (final (i, h) in [2, 5, 8, 4, 2].indexed) {
          line(10 + i * 4, 18.0 - h, 10 + i * 4, 18.0 + h);
        }
      case MenuArt.blocked:
        canvas.drawCircle(const Offset(18, 11), 6, stroke);
        path(
          Path()
            ..moveTo(5, 30)
            ..quadraticBezierTo(7, 19, 16, 19),
        );
        canvas.drawCircle(const Offset(25, 24), 6, stroke);
        line(21, 20, 29, 28);
      case MenuArt.duel:
        mirror(
          () => path(
            Path()
              ..moveTo(4, 5)
              ..lineTo(11, 8)
              ..lineTo(26, 23)
              ..lineTo(23, 26)
              ..lineTo(8, 11)
              ..close()
              ..moveTo(20, 28)
              ..lineTo(28, 20)
              ..moveTo(25, 25)
              ..lineTo(31, 31),
          ),
        );
      case MenuArt.score:
      case MenuArt.settings:
        path(
          Path()
            ..moveTo(18, 3)
            ..lineTo(31, 10)
            ..lineTo(31, 26)
            ..lineTo(18, 33)
            ..lineTo(5, 26)
            ..lineTo(5, 10)
            ..close(),
        );
        if (art == MenuArt.settings) {
          canvas.drawCircle(center, 6, stroke);
        } else {
          line(18, 18, 18, 27);
          line(10, 14, 18, 18);
          line(26, 14, 18, 18);
        }
      case MenuArt.youth:
        mirror(
          () => path(
            Path()
              ..moveTo(18, 19)
              ..quadraticBezierTo(4, 20, 4, 7)
              ..quadraticBezierTo(17, 6, 18, 19)
              ..lineTo(18, 31),
          ),
        );
      case MenuArt.support:
        mirror(() {
          path(
            Path()
              ..moveTo(7, 18)
              ..quadraticBezierTo(7, 5, 18, 5),
          );
          box(4, 17, 6, 8, 3, stroke);
        });
        path(
          Path()
            ..moveTo(28, 25)
            ..quadraticBezierTo(27, 31, 18, 31),
        );
    }
  }
}
