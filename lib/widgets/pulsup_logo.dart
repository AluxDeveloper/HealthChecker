import 'dart:math' as math;

import 'package:cupertino_ui/cupertino_ui.dart';

/// Logo-ul PulsUp: o linie de puls (EKG) roșie, luminoasă, pe fundal negru.
/// Același desen e folosit și pentru iconița aplicației
/// (vezi `tool/render_icons_test.dart`).
class PulsUpLogo extends StatelessWidget {
  const PulsUpLogo({super.key, this.size = 112, this.background = true});

  final double size;

  /// Cu pătratul negru rotunjit în spate.
  final bool background;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'PulsUp',
      image: true,
      child: SizedBox.square(
        dimension: size,
        child: CustomPaint(
          painter: PulsUpLogoPainter(
            background: background
                ? LogoBackground.rounded
                : LogoBackground.none,
          ),
        ),
      ),
    );
  }
}

enum LogoBackground { none, rounded, square }

class PulsUpLogoPainter extends CustomPainter {
  const PulsUpLogoPainter({
    this.background = LogoBackground.rounded,
    this.scale = 1,
  });

  final LogoBackground background;

  /// Mărimea pulsului față de pătrat (mai mic pentru iconița adaptivă).
  final double scale;

  static const black = [
    Color(0xFF1C1C1E),
    Color(0xFF0A0A0A),
    Color(0xFF000000),
  ];
  static const red = Color(0xFFE5202E);
  static const redLight = Color(0xFFFF4D57);

  /// Puncte (x, y) ale pulsului, între 0 și 1, în jurul centrului.
  static const _pulse = <Offset>[
    Offset(0.10, 0.56),
    Offset(0.30, 0.56),
    Offset(0.36, 0.47),
    Offset(0.42, 0.56),
    Offset(0.46, 0.64),
    Offset(0.54, 0.20),
    Offset(0.62, 0.80),
    Offset(0.68, 0.56),
    Offset(0.90, 0.56),
  ];

  Path _path(Rect rect) {
    final side = rect.shortestSide * scale;
    final box = Rect.fromCenter(center: rect.center, width: side, height: side);
    final path = Path();
    for (var i = 0; i < _pulse.length; i++) {
      final p = box.topLeft + Offset(_pulse[i].dx, _pulse[i].dy) * side;
      i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
    }
    return path;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final s = size.shortestSide * scale;

    if (background != LogoBackground.none) {
      paintBackground(
        canvas,
        rect,
        rounded: background == LogoBackground.rounded,
      );
    }

    final path = _path(rect);
    Paint line(double width) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    // Strălucire roșie difuză în jurul liniei.
    canvas.drawPath(
      path,
      line(s * 0.14)
        ..color = red.withValues(alpha: 0.35)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, s * 0.06),
    );
    // Linia propriu-zisă, puțin mai deschisă în centru.
    canvas.drawPath(
      path,
      line(math.max(2, s * 0.07))
        ..shader = const LinearGradient(colors: [red, redLight, red])
            .createShader(rect),
    );
  }

  /// Fundalul negru, cu o lumină roșie discretă în centru.
  static void paintBackground(
    Canvas canvas,
    Rect rect, {
    required bool rounded,
  }) {
    final s = rect.shortestSide;
    final shape = rounded
        ? (Path()..addRRect(
            RRect.fromRectAndRadius(rect, Radius.circular(s * 0.225)),
          ))
        : (Path()..addRect(rect));
    canvas.save();
    canvas.clipPath(shape);
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: black,
        ).createShader(rect),
    );
    canvas.drawCircle(
      rect.center,
      s * 0.6,
      Paint()
        ..shader = RadialGradient(
          colors: [red.withValues(alpha: 0.18), red.withValues(alpha: 0)],
        ).createShader(Rect.fromCircle(center: rect.center, radius: s * 0.6)),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(PulsUpLogoPainter old) =>
      old.background != background || old.scale != scale;
}
