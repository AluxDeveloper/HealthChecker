import 'dart:math' as math;

import 'package:cupertino_ui/cupertino_ui.dart';
import '../models/nutrition.dart';

/// Card rotunjit, în culorile sistemului (deschis/închis).
class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.gradient,
    this.onTap,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final Gradient? gradient;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final card = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: gradient == null
            ? CupertinoColors.secondarySystemGroupedBackground.resolveFrom(
                context,
              )
            : null,
        gradient: gradient,
        borderRadius: BorderRadius.circular(20),
      ),
      child: child,
    );
    return onTap == null ? card : _Pressable(onTap: onTap!, child: card);
  }
}

/// Se micșorează ușor la apăsare (ca butoanele iOS).
class _Pressable extends StatefulWidget {
  const _Pressable({required this.onTap, required this.child});

  final VoidCallback onTap;
  final Widget child;

  @override
  State<_Pressable> createState() => _PressableState();
}

class _PressableState extends State<_Pressable> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => setState(() => _down = true),
      onTapCancel: () => setState(() => _down = false),
      onTapUp: (_) => setState(() => _down = false),
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: _down ? 0.97 : 1,
        duration: const Duration(milliseconds: 140),
        curve: Curves.easeOut,
        child: widget.child,
      ),
    );
  }
}

/// Titlu de secțiune mic, cu majuscule.
class SectionLabel extends StatelessWidget {
  const SectionLabel(this.text, {super.key, this.trailing});

  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 22, 20, 8),
      child: Row(
        children: [
          Expanded(
            child: Text(
              text.toUpperCase(),
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.6,
                color: CupertinoColors.secondaryLabel.resolveFrom(context),
              ),
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

/// Inel de progres animat, cu valoare în centru și etichetă dedesubt.
class StatRing extends StatelessWidget {
  const StatRing({
    super.key,
    required this.progress,
    required this.color,
    required this.value,
    required this.label,
    this.size = 74,
  });

  final double progress;
  final Color color;
  final String value;
  final String label;
  final double size;

  @override
  Widget build(BuildContext context) {
    final track = CupertinoColors.systemFill.resolveFrom(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: size,
          height: size,
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: progress.clamp(0, 1)),
            duration: const Duration(milliseconds: 1100),
            curve: Curves.easeOutCubic,
            builder: (context, v, _) => CustomPaint(
              painter: RingPainter(progress: v, color: color, track: track),
              child: Center(
                child: Text(
                  value,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: CupertinoColors.label.resolveFrom(context),
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          label,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w500,
            color: CupertinoColors.secondaryLabel.resolveFrom(context),
          ),
        ),
      ],
    );
  }
}

class RingPainter extends CustomPainter {
  RingPainter({
    required this.progress,
    required this.color,
    required this.track,
    this.stroke = 8,
  });

  final double progress;
  final Color color;
  final Color track;
  final double stroke;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = (size.shortestSide - stroke) / 2;
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..color = track,
    );
    if (progress <= 0) return;
    final rect = Rect.fromCircle(center: c, radius: r);
    canvas.drawArc(
      rect,
      -math.pi / 2,
      math.pi * 2 * progress,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round
        ..shader = SweepGradient(
          startAngle: -math.pi / 2,
          endAngle: math.pi * 1.5,
          colors: [color.withValues(alpha: 0.75), color],
          transform: const GradientRotation(-math.pi / 2),
        ).createShader(rect),
    );
    // capăt luminos
    if (progress >= 1) {
      canvas.drawCircle(
        c,
        r,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke
          ..color = color.withValues(alpha: 0.25)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
      );
    }
  }

  @override
  bool shouldRepaint(RingPainter old) =>
      old.progress != progress || old.color != color || old.track != track;
}

/// Număr care „urcă” de la 0 la [value].
class CountUp extends StatelessWidget {
  const CountUp({
    super.key,
    required this.value,
    required this.style,
    this.duration = const Duration(milliseconds: 1300),
    this.suffix = '',
  });

  final num value;
  final TextStyle style;
  final Duration duration;
  final String suffix;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: value.toDouble()),
      duration: duration,
      curve: Curves.easeOutExpo,
      builder: (context, v, _) => Text(
        '${value is int ? v.round() : v.toStringAsFixed(1)}$suffix',
        style: style,
      ),
    );
  }
}

/// Linia dispoziției pe zile, desenată progresiv, cu puncte colorate.
class MoodChart extends StatelessWidget {
  const MoodChart({
    super.key,
    required this.moods,
    required this.labels,
    this.color = const Color(0xFFFF8A80),
    this.textColor,
    this.height = 140,
  });

  final List<int?> moods;
  final List<String> labels;
  final Color color;
  final Color? textColor;
  final double height;

  @override
  Widget build(BuildContext context) {
    final text =
        textColor ?? CupertinoColors.secondaryLabel.resolveFrom(context);
    return SizedBox(
      height: height,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 1600),
        curve: Curves.easeInOutCubic,
        builder: (context, v, _) => CustomPaint(
          size: Size.infinite,
          painter: _MoodPainter(
            moods,
            labels,
            color,
            text,
            v,
            CupertinoTheme.of(context).textTheme.textStyle.fontFamily,
          ),
        ),
      ),
    );
  }
}

class _MoodPainter extends CustomPainter {
  _MoodPainter(
    this.moods,
    this.labels,
    this.color,
    this.text,
    this.progress,
    this.font,
  );

  final List<int?> moods;
  final List<String> labels;
  final Color color;
  final Color text;
  final double progress;
  final String? font;

  @override
  void paint(Canvas canvas, Size size) {
    const bottomPad = 22.0;
    final h = size.height - bottomPad;
    final n = moods.length;
    if (n == 0) return;
    final dx = size.width / n;
    Offset at(int i, int mood) =>
        Offset(dx * (i + 0.5), h - (mood - 1) / 4 * (h - 16) - 8);

    // grila
    for (var m = 1; m <= 5; m++) {
      final y = h - (m - 1) / 4 * (h - 16) - 8;
      canvas.drawLine(
        Offset(0, y),
        Offset(size.width, y),
        Paint()
          ..color = text.withValues(alpha: 0.12)
          ..strokeWidth = 1,
      );
    }
    for (var i = 0; i < n; i++) {
      final tp = TextPainter(
        text: TextSpan(
          text: labels[i],
          style: TextStyle(
            fontFamily: font,
            fontSize: 11,
            color: text,
            fontWeight: FontWeight.w500,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(dx * (i + 0.5) - tp.width / 2, size.height - 16));
    }

    final pts = <Offset>[];
    final colors = <Color>[];
    for (var i = 0; i < n; i++) {
      final m = moods[i];
      if (m == null) continue;
      pts.add(at(i, m));
      colors.add(color);
    }
    if (pts.isEmpty) return;

    final path = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (var i = 1; i < pts.length; i++) {
      final a = pts[i - 1];
      final b = pts[i];
      final mid = (a.dx + b.dx) / 2;
      path.cubicTo(mid, a.dy, mid, b.dy, b.dx, b.dy);
    }
    final metrics = path.computeMetrics().toList();
    final drawn = Path();
    for (final m in metrics) {
      drawn.addPath(m.extractPath(0, m.length * progress), Offset.zero);
    }
    // umplere sub linie
    if (pts.length > 1 && progress > 0.99) {
      final fill = Path.from(path)
        ..lineTo(pts.last.dx, h)
        ..lineTo(pts.first.dx, h)
        ..close();
      canvas.drawPath(
        fill,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [color.withValues(alpha: 0.3), color.withValues(alpha: 0)],
          ).createShader(Rect.fromLTWH(0, 0, size.width, h)),
      );
    }
    canvas.drawPath(
      drawn,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round
        ..color = color,
    );
    for (var i = 0; i < pts.length; i++) {
      final appear = ((progress * pts.length) - i).clamp(0.0, 1.0);
      if (appear <= 0) continue;
      canvas.drawCircle(
        pts[i],
        6.5 * appear,
        Paint()..color = const Color(0xFFFFFFFF),
      );
      canvas.drawCircle(pts[i], 4.5 * appear, Paint()..color = colors[i]);
    }
  }

  @override
  bool shouldRepaint(_MoodPainter old) => old.progress != progress;
}

/// Hartă de căldură a zilelor (ca la GitHub): fiecare pătrățel e o zi,
/// colorat după cât din plan a fost respectat. Apar pe rând.
class ActivityHeatmap extends StatelessWidget {
  const ActivityHeatmap({
    super.key,
    required this.scores,
    required this.color,
    this.weeks = 12,
  });

  /// Scorurile (0..1 sau null = fără date), de la cea mai veche la azi;
  /// lungimea = weeks * 7, aliniat pe săptămâni (prima coloană începe luni).
  final List<double?> scores;
  final Color color;
  final int weeks;

  @override
  Widget build(BuildContext context) {
    final empty = CupertinoColors.systemFill.resolveFrom(context);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 1200),
      builder: (context, v, _) => LayoutBuilder(
        builder: (context, c) {
          const gap = 4.0;
          final cell = math.min((c.maxWidth - gap * (weeks - 1)) / weeks, 22.0);
          return SizedBox(
            height: cell * 7 + gap * 6,
            child: CustomPaint(
              size: Size(c.maxWidth, cell * 7 + gap * 6),
              painter: _HeatPainter(scores, color, empty, cell, gap, weeks, v),
            ),
          );
        },
      ),
    );
  }
}

class _HeatPainter extends CustomPainter {
  _HeatPainter(
    this.scores,
    this.color,
    this.empty,
    this.cell,
    this.gap,
    this.weeks,
    this.progress,
  );

  final List<double?> scores;
  final Color color;
  final Color empty;
  final double cell;
  final double gap;
  final int weeks;
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final total = scores.length;
    final width = weeks * cell + (weeks - 1) * gap;
    final x0 = (size.width - width) / 2;
    for (var i = 0; i < total; i++) {
      final col = i ~/ 7;
      final row = i % 7;
      final appear = ((progress * (weeks + 3)) - col).clamp(0.0, 1.0);
      if (appear <= 0) continue;
      final s = scores[i];
      final c = s == null || s <= 0
          ? empty
          : Color.lerp(color.withValues(alpha: 0.28), color, s.clamp(0, 1))!;
      final rect = Rect.fromLTWH(
        x0 + col * (cell + gap),
        row * (cell + gap),
        cell,
        cell,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: rect.center,
            width: cell * appear,
            height: cell * appear,
          ),
          Radius.circular(cell * 0.28),
        ),
        Paint()..color = c,
      );
    }
  }

  @override
  bool shouldRepaint(_HeatPainter old) =>
      old.progress != progress || old.scores != scores;
}

/// Indicator compact: etichetă, valoare mare și o bară subțire de progres.
class MetricTile extends StatelessWidget {
  const MetricTile({
    super.key,
    required this.label,
    required this.value,
    required this.progress,
    required this.color,
    this.unit = '',
  });

  final String label;
  final String value;
  final String unit;
  final double progress;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final secondary = CupertinoColors.secondaryLabel.resolveFrom(context);
    return AppCard(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: secondary,
            ),
          ),
          const SizedBox(height: 6),
          Text.rich(
            TextSpan(
              children: [
                TextSpan(text: value),
                if (unit.isNotEmpty)
                  TextSpan(
                    text: unit,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: secondary,
                    ),
                  ),
              ],
            ),
            maxLines: 1,
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.4,
              color: CupertinoColors.label.resolveFrom(context),
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: 10),
          ProgressLine(progress: progress, color: color),
        ],
      ),
    );
  }
}

/// Bară de progres subțire, animată.
class ProgressLine extends StatelessWidget {
  const ProgressLine({
    super.key,
    required this.progress,
    required this.color,
    this.height = 4,
  });

  final double progress;
  final Color color;
  final double height;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(height),
      child: SizedBox(
        height: height,
        child: Stack(
          children: [
            Positioned.fill(
              child: ColoredBox(
                color: CupertinoColors.systemFill.resolveFrom(context),
              ),
            ),
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: progress.clamp(0.0, 1.0)),
              duration: const Duration(milliseconds: 900),
              curve: Curves.easeOutCubic,
              builder: (context, v, _) => FractionallySizedBox(
                widthFactor: v,
                heightFactor: 1,
                child: ColoredBox(color: color),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Coloane mici (una pe zi) pentru scorul zilelor; ziua curentă e conturată.
class DayBars extends StatelessWidget {
  const DayBars({
    super.key,
    required this.scores,
    required this.labels,
    required this.color,
    this.highlightLast = true,
    this.height = 64,
  });

  /// 0..1 sau null (fără date).
  final List<double?> scores;
  final List<String> labels;
  final Color color;
  final bool highlightLast;
  final double height;

  @override
  Widget build(BuildContext context) {
    final track = CupertinoColors.systemFill.resolveFrom(context);
    final secondary = CupertinoColors.secondaryLabel.resolveFrom(context);
    final label = CupertinoColors.label.resolveFrom(context);
    final n = scores.length;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 1000),
      curve: Curves.easeOutCubic,
      builder: (context, v, _) => Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (var i = 0; i < n; i++)
            Expanded(
              child: Column(
                children: [
                  Container(
                    height: height,
                    margin: EdgeInsets.symmetric(horizontal: n > 10 ? 2 : 5),
                    alignment: Alignment.bottomCenter,
                    decoration: BoxDecoration(
                      color: track,
                      borderRadius: BorderRadius.circular(6),
                      border: highlightLast && i == n - 1
                          ? Border.all(color: color.withValues(alpha: 0.6))
                          : null,
                    ),
                    child: FractionallySizedBox(
                      heightFactor: (scores[i] ?? 0).clamp(0.0, 1.0) * v,
                      widthFactor: 1,
                      child: Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(6),
                          gradient: LinearGradient(
                            begin: Alignment.bottomCenter,
                            end: Alignment.topCenter,
                            colors: [color.withValues(alpha: 0.55), color],
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    labels[i],
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: highlightLast && i == n - 1
                          ? FontWeight.w700
                          : FontWeight.w500,
                      color: highlightLast && i == n - 1 ? label : secondary,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// Semnul unei rețete: un pătrat cu colțuri rotunjite, colorat după masă,
/// cu inițiala rețetei (în loc de emoji).
class RecipeMark extends StatelessWidget {
  const RecipeMark({super.key, required this.recipe, this.size = 44});

  final Recipe recipe;
  final double size;

  static Color tint(MealSlot slot) => switch (slot) {
    MealSlot.breakfast => const Color(0xFFD08A2E),
    MealSlot.lunch => const Color(0xFF14A38B),
    MealSlot.snack => const Color(0xFF6B8E23),
    MealSlot.dinner => const Color(0xFF4A5BDB),
  };

  @override
  Widget build(BuildContext context) {
    final slot = MealSlot.values.firstWhere(
      recipe.slots.contains,
      orElse: () => MealSlot.lunch,
    );
    final c = tint(slot);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(size * 0.3),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [c.withValues(alpha: 0.22), c.withValues(alpha: 0.10)],
        ),
      ),
      child: Center(
        child: Text(
          recipe.name.characters.first.toUpperCase(),
          style: TextStyle(
            fontSize: size * 0.42,
            fontWeight: FontWeight.w700,
            color: c,
          ),
        ),
      ),
    );
  }
}
