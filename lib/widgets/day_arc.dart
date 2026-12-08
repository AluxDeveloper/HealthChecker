import 'dart:math' as math;

import 'package:cupertino_ui/cupertino_ui.dart';

/// Un moment din zi pus pe arc (o masă sau o sarcină).
@immutable
class ArcEvent {
  const ArcEvent({required this.at, required this.done, required this.color});

  final DateTime at;
  final bool done;
  final Color color;
}

/// Ziua ca drumul soarelui: un arc de la 06:00 la 24:00, cu partea trecută
/// colorată, fiecare masă și sarcină ca un punct pe arc și „soarele” la ora
/// actuală. Dintr-o privire vezi ce a trecut, ce ai făcut și ce urmează.
class DayArc extends StatelessWidget {
  const DayArc({
    super.key,
    required this.events,
    required this.now,
    required this.accent,
    this.height = 132,
  });

  final List<ArcEvent> events;
  final DateTime now;
  final Color accent;
  final double height;

  static const startHour = 6;
  static const endHour = 24;

  /// Poziția (0..1) a unei ore pe arc.
  static double position(DateTime t) {
    final m = t.hour * 60 + t.minute - startHour * 60;
    return (m / ((endHour - startHour) * 60)).clamp(0.0, 1.0);
  }

  @override
  Widget build(BuildContext context) {
    final track = CupertinoColors.systemFill.resolveFrom(context);
    final label = CupertinoColors.tertiaryLabel.resolveFrom(context);
    final card = CupertinoColors.secondarySystemGroupedBackground.resolveFrom(
      context,
    );
    final missed = CupertinoColors.systemGrey.resolveFrom(context);
    final font = CupertinoTheme.of(context).textTheme.textStyle.fontFamily;
    return SizedBox(
      height: height,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 1400),
        curve: Curves.easeOutCubic,
        builder: (context, v, _) => CustomPaint(
          size: Size.infinite,
          painter: _ArcPainter(
            events: events,
            now: position(now),
            accent: accent,
            track: track,
            label: label,
            card: card,
            missed: missed,
            font: font,
            progress: v,
          ),
        ),
      ),
    );
  }
}

class _ArcPainter extends CustomPainter {
  _ArcPainter({
    required this.events,
    required this.now,
    required this.accent,
    required this.track,
    required this.label,
    required this.card,
    required this.missed,
    required this.font,
    required this.progress,
  });

  final List<ArcEvent> events;
  final double now;
  final Color accent;
  final Color track;
  final Color label;
  final Color card;
  final Color missed;
  final String? font;
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    const pad = 14.0;
    const labelH = 18.0;
    final baseY = size.height - labelH - 4;
    final cx = size.width / 2;
    final rx = cx - pad;
    final ry = baseY - 12;

    Offset at(double u) {
      final a = math.pi * (1 - u);
      return Offset(cx + rx * math.cos(a), baseY - ry * math.sin(a));
    }

    Path arc(double from, double to) {
      final p = Path();
      const steps = 80;
      for (var i = 0; i <= steps; i++) {
        final u = from + (to - from) * i / steps;
        final o = at(u);
        i == 0 ? p.moveTo(o.dx, o.dy) : p.lineTo(o.dx, o.dy);
      }
      return p;
    }

    // Orizontul.
    canvas.drawLine(
      Offset(pad - 6, baseY),
      Offset(size.width - pad + 6, baseY),
      Paint()
        ..color = track
        ..strokeWidth = 1,
    );

    // Tot arcul, punctat.
    final full = arc(0, 1);
    for (final m in full.computeMetrics()) {
      var d = 0.0;
      while (d < m.length) {
        canvas.drawPath(
          m.extractPath(d, math.min(d + 3, m.length)),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2
            ..strokeCap = StrokeCap.round
            ..color = track,
        );
        d += 7;
      }
    }

    // Partea trecută a zilei.
    final elapsed = now * progress;
    if (elapsed > 0) {
      final bounds = Rect.fromLTWH(0, 0, size.width, size.height);
      canvas.drawPath(
        arc(0, elapsed),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..strokeCap = StrokeCap.round
          ..shader = LinearGradient(
            colors: [accent.withValues(alpha: 0.15), accent],
          ).createShader(bounds),
      );
    }

    // Ore.
    for (final h in const [6, 12, 18, 24]) {
      final u = (h - DayArc.startHour) / (DayArc.endHour - DayArc.startHour);
      final x = at(u).dx;
      final tp = TextPainter(
        text: TextSpan(
          text: h == 24 ? '00' : h.toString().padLeft(2, '0'),
          style: TextStyle(
            fontFamily: font,
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: label,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(x - tp.width / 2, baseY + 6));
    }

    // Evenimentele.
    for (final e in events) {
      final u = DayArc.position(e.at);
      final appear = ((progress * 1.25) - u).clamp(0.0, 0.25) / 0.25;
      if (appear <= 0) continue;
      final o = at(u);
      final past = u < now;
      final r = 5.5 * appear;
      if (e.done) {
        canvas.drawCircle(o, r + 2, Paint()..color = card);
        canvas.drawCircle(o, r, Paint()..color = e.color);
      } else {
        canvas.drawCircle(o, r, Paint()..color = card);
        canvas.drawCircle(
          o,
          r,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2
            ..color = past ? missed.withValues(alpha: 0.7) : e.color,
        );
      }
    }

    // „Soarele”: ora actuală.
    if (progress > 0.05) {
      final o = at(elapsed);
      canvas.drawCircle(
        o,
        20,
        Paint()
          ..shader = RadialGradient(
            colors: [
              accent.withValues(alpha: 0.35),
              accent.withValues(alpha: 0),
            ],
          ).createShader(Rect.fromCircle(center: o, radius: 20)),
      );
      canvas.drawCircle(o, 7.5, Paint()..color = accent);
      canvas.drawCircle(o, 3, Paint()..color = const Color(0xFFFFFFFF));
    }
  }

  @override
  bool shouldRepaint(_ArcPainter old) =>
      old.progress != progress ||
      old.now != now ||
      old.events != events ||
      old.accent != accent;
}
