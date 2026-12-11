import 'dart:math' as math;

import 'package:cupertino_ui/cupertino_ui.dart';

/// Logo-ul Vita: sfera asistentului (turcoaz → albastru) cu un „V” alb,
/// pe fundalul bleumarin al aplicației. Același desen e folosit și pentru
/// iconița aplicației (vezi `tool/render_icons_test.dart`).
class VitaLogo extends StatelessWidget {
  const VitaLogo({super.key, this.size = 112, this.background = true});

  final double size;

  /// Cu pătratul bleumarin rotunjit în spate.
  final bool background;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Vita',
      image: true,
      child: SizedBox.square(
        dimension: size,
        child: CustomPaint(
          painter: VitaLogoPainter(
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

class VitaLogoPainter extends CustomPainter {
  const VitaLogoPainter({
    this.background = LogoBackground.rounded,
    this.orbScale = 1,
  });

  final LogoBackground background;

  /// Mărimea sferei față de pătrat (mai mică pentru iconița adaptivă).
  final double orbScale;

  static const navy = [Color(0xFF0B2545), Color(0xFF13315C), Color(0xFF1D4E89)];
  static const teal = Color(0xFF14A38B);
  static const mint = Color(0xFF5FD4B5);
  static const blue = Color(0xFF2F6FD6);

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    final rect = Offset.zero & size;
    final c = rect.center;

    if (background != LogoBackground.none) {
      paintBackground(
        canvas,
        rect,
        rounded: background == LogoBackground.rounded,
      );
    }

    final r = s * 0.30 * orbScale;

    // Halou turcoaz în jurul sferei.
    canvas.drawCircle(
      c,
      r * 1.6,
      Paint()
        ..shader = RadialGradient(
          colors: [
            mint.withValues(alpha: 0.30),
            teal.withValues(alpha: 0.10),
            teal.withValues(alpha: 0),
          ],
          stops: const [0.5, 0.75, 1],
        ).createShader(Rect.fromCircle(center: c, radius: r * 1.6)),
    );

    final body = Rect.fromCircle(center: c, radius: r);
    canvas.save();
    canvas.clipPath(Path()..addOval(body));
    canvas.drawRect(
      body,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [mint, teal, blue],
        ).createShader(body),
    );
    // Lumini interioare, ca la sfera din aplicație.
    for (final (color, dx, dy) in [
      (mint, -0.35, -0.30),
      (blue, 0.45, 0.40),
      (teal, 0.10, 0.05),
    ]) {
      final p = c + Offset(dx, dy) * r;
      canvas.drawCircle(
        p,
        r * 0.9,
        Paint()
          ..shader = RadialGradient(
            colors: [color.withValues(alpha: 0.85), color.withValues(alpha: 0)],
          ).createShader(Rect.fromCircle(center: p, radius: r * 0.9)),
      );
    }
    final shade = c + Offset(r * 0.45, r * 0.55);
    canvas.drawCircle(
      shade,
      r * 1.1,
      Paint()
        ..shader = RadialGradient(
          colors: [
            const Color(0xFF000000).withValues(alpha: 0.25),
            const Color(0x00000000),
          ],
        ).createShader(Rect.fromCircle(center: shade, radius: r * 1.1)),
    );
    final hi = c + Offset(-r * 0.34, -r * 0.44);
    canvas.drawCircle(
      hi,
      r * 0.7,
      Paint()
        ..shader = RadialGradient(
          colors: [
            const Color(0xFFFFFFFF).withValues(alpha: 0.5),
            const Color(0x00FFFFFF),
          ],
        ).createShader(Rect.fromCircle(center: hi, radius: r * 0.7)),
    );
    canvas.restore();

    // Margine fină, ca de sticlă.
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1, s * 0.006)
        ..color = const Color(0xFFFFFFFF).withValues(alpha: 0.35),
    );

    // „V”-ul: alb, cu capete rotunjite, cu o umbră discretă.
    final v = Path()
      ..moveTo(c.dx - r * 0.42, c.dy - r * 0.30)
      ..lineTo(c.dx, c.dy + r * 0.40)
      ..lineTo(c.dx + r * 0.42, c.dy - r * 0.30);
    final stroke = r * 0.20;
    canvas.drawPath(
      v.shift(Offset(0, r * 0.05)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = const Color(0xFF0B2545).withValues(alpha: 0.25)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * 0.05),
    );
    canvas.drawPath(
      v,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = const Color(0xFFFFFFFF),
    );
  }

  /// Fundalul bleumarin, cu o lumină turcoaz discretă în centru.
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
          colors: navy,
        ).createShader(rect),
    );
    canvas.drawCircle(
      rect.center,
      s * 0.62,
      Paint()
        ..shader = RadialGradient(
          colors: [teal.withValues(alpha: 0.22), teal.withValues(alpha: 0)],
        ).createShader(Rect.fromCircle(center: rect.center, radius: s * 0.62)),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(VitaLogoPainter old) =>
      old.background != background || old.orbScale != orbScale;
}
