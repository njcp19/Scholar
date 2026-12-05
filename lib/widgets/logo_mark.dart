import 'package:flutter/material.dart';

/// Scholar Wallet logo drawn as a vector (no image file), so it stays sharp
/// on every screen size and density. Use it on the splash screen, login, etc.
class LogoMark extends StatelessWidget {
  const LogoMark({super.key, this.size = 96, this.background = false});

  /// Width and height in logical pixels.
  final double size;

  /// true = rounded blue tile (app icon look), false = mark only.
  final bool background;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Scholar Wallet logo',
      image: true,
      child: CustomPaint(
        size: Size.square(size),
        painter: _LogoPainter(background),
      ),
    );
  }
}

class _LogoPainter extends CustomPainter {
  _LogoPainter(this.background);
  final bool background;

  static const _goldA = Color(0xFFF4CD6E);
  static const _goldB = Color(0xFFDDA33B);

  Shader _gold(Rect r) => const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [_goldA, _goldB],
      ).createShader(r);

  @override
  void paint(Canvas c, Size s) {
    c.save();
    c.scale(s.width / 512);

    if (background) {
      const tile = Rect.fromLTWH(0, 0, 512, 512);
      c.drawRRect(
        RRect.fromRectAndRadius(tile, const Radius.circular(112)),
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF2A6FC9), Color(0xFF123F86)],
          ).createShader(tile),
      );
    }

    // Graduation cap
    final capTop = Path()
      ..moveTo(256, 78)
      ..lineTo(400, 146)
      ..lineTo(256, 214)
      ..lineTo(112, 146)
      ..close();
    c.drawPath(capTop, Paint()..shader = _gold(capTop.getBounds()));

    final capBase = Path()
      ..moveTo(176, 182)
      ..lineTo(176, 224)
      ..cubicTo(176, 250, 336, 250, 336, 224)
      ..lineTo(336, 182)
      ..lineTo(256, 220)
      ..close();
    c.drawPath(capBase, Paint()..color = const Color(0xFFC98A1B));

    final tassel = Paint()
      ..color = _goldA
      ..style = PaintingStyle.stroke
      ..strokeWidth = 10
      ..strokeCap = StrokeCap.round;
    c.drawLine(const Offset(394, 150), const Offset(394, 212), tassel);
    c.drawCircle(const Offset(394, 220), 12, Paint()..color = _goldA);

    // Wallet
    c.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(92, 248, 328, 190),
        const Radius.circular(40),
      ),
      Paint()..color = Colors.white,
    );
    final flap = Path()
      ..moveTo(92, 288)
      ..arcToPoint(const Offset(132, 248), radius: const Radius.circular(40))
      ..lineTo(380, 248)
      ..arcToPoint(const Offset(420, 288), radius: const Radius.circular(40))
      ..lineTo(420, 296)
      ..lineTo(92, 296)
      ..close();
    c.drawPath(flap, Paint()..color = const Color(0xFFDCE8F8));

    final clasp = RRect.fromRectAndRadius(
      const Rect.fromLTWH(304, 316, 132, 70),
      const Radius.circular(35),
    );
    c.drawRRect(clasp, Paint()..shader = _gold(clasp.outerRect));
    c.drawCircle(const Offset(340, 351), 12, Paint()..color = Colors.white);

    c.restore();
  }

  @override
  bool shouldRepaint(_LogoPainter old) => old.background != background;
}
