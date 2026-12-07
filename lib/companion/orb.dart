import 'dart:math' as math;

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import 'brain.dart';

/// Cele trei culori ale sferei pentru o stare.
@immutable
class OrbPalette {
  const OrbPalette(this.a, this.b, this.c);

  final Color a;
  final Color b;
  final Color c;

  /// Culoarea „semnătură” (pentru text și accente).
  Color get accent => a;

  static OrbPalette lerp(OrbPalette x, OrbPalette y, double t) => OrbPalette(
    Color.lerp(x.a, y.a, t)!,
    Color.lerp(x.b, y.b, t)!,
    Color.lerp(x.c, y.c, t)!,
  );

  /// Fiecare stare are o atmosferă proprie, discretă.
  static OrbPalette of(AvatarMood mood) => switch (mood) {
    AvatarMood.happy => const OrbPalette(
      Color(0xFF14A38B),
      Color(0xFF5FD4B5),
      Color(0xFF2F6FD6),
    ),
    AvatarMood.thinking => const OrbPalette(
      Color(0xFF4A5BDB),
      Color(0xFF8FA6FF),
      Color(0xFF2BB3C8),
    ),
    AvatarMood.encouraging => const OrbPalette(
      Color(0xFFE07A3F),
      Color(0xFFF4B57A),
      Color(0xFFC2416B),
    ),
    AvatarMood.celebrating => const OrbPalette(
      Color(0xFF16A34A),
      Color(0xFFE8C468),
      Color(0xFF14A38B),
    ),
    AvatarMood.sleepy => const OrbPalette(
      Color(0xFF3B3FA8),
      Color(0xFF7C7FE0),
      Color(0xFF1B2059),
    ),
    AvatarMood.worried => const OrbPalette(
      Color(0xFF9A5BB8),
      Color(0xFFD594B0),
      Color(0xFF5B6BD6),
    ),
    AvatarMood.curious => const OrbPalette(
      Color(0xFF2F7FD6),
      Color(0xFF7CC8F0),
      Color(0xFF14A38B),
    ),
  };
}

/// Asistentul: o sferă de lumină care „respiră” și își schimbă culorile
/// după starea zilei. Nu are față și nu vorbește; sfaturile apar ca text
/// lângă ea.
///
/// Atingere = următorul sfat; ținut apăsat = [onLongPress] (de ex.
/// exercițiul de respirație). [scale] e controlat din afară la respirația
/// ghidată; [idleBreath] oprește respirația lentă proprie.
class PresenceOrb extends StatefulWidget {
  const PresenceOrb({
    super.key,
    required this.mood,
    this.size = 120,
    this.onTap,
    this.onLongPress,
    this.haptics = true,
    this.scale = 1,
    this.idleBreath = true,
    this.child,
    this.semanticLabel,
  });

  final AvatarMood mood;
  final double size;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final bool haptics;
  final double scale;
  final bool idleBreath;
  final Widget? child;
  final String? semanticLabel;

  @override
  State<PresenceOrb> createState() => _PresenceOrbState();
}

class _PresenceOrbState extends State<PresenceOrb>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker(_tick);
  final _time = ValueNotifier<double>(0);
  final List<double> _ripples = [];
  late OrbPalette _from = OrbPalette.of(widget.mood);
  late OrbPalette _to = _from;
  double _blendStart = -10;
  double _press = 0;
  bool _down = false;
  bool _motion = true;

  static const _blend = 0.7;

  void _tick(Duration d) {
    final t = d.inMicroseconds / 1e6;
    _ripples.removeWhere((r) => t - r > 1.4);
    final target = _down ? 1.0 : 0.0;
    _press += (target - _press) * 0.25;
    _time.value = t;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _motion = !MediaQuery.disableAnimationsOf(context);
    if (_motion && !_ticker.isActive) _ticker.start();
    if (!_motion && _ticker.isActive) _ticker.stop();
  }

  @override
  void didUpdateWidget(PresenceOrb old) {
    super.didUpdateWidget(old);
    if (old.mood != widget.mood) {
      _from = _palette(_time.value);
      _to = OrbPalette.of(widget.mood);
      _blendStart = _motion ? _time.value : -10;
      if (!_motion) setState(() {});
    }
  }

  OrbPalette _palette(double t) {
    final k = ((t - _blendStart) / _blend).clamp(0.0, 1.0);
    if (k >= 1) return _to;
    return OrbPalette.lerp(_from, _to, Curves.easeInOut.transform(k));
  }

  @override
  void dispose() {
    _ticker.dispose();
    _time.dispose();
    super.dispose();
  }

  void _tap() {
    if (widget.haptics) HapticFeedback.lightImpact();
    if (_motion) _ripples.add(_time.value);
    widget.onTap?.call();
  }

  @override
  Widget build(BuildContext context) {
    final interactive = widget.onTap != null || widget.onLongPress != null;
    final orb = SizedBox.square(
      dimension: widget.size,
      child: ValueListenableBuilder<double>(
        valueListenable: _time,
        builder: (context, t, child) => CustomPaint(
          painter: _OrbPainter(
            t: _motion ? t : 0,
            palette: _motion ? _palette(t) : _to,
            ripples: [for (final r in _ripples) t - r],
            scale:
                widget.scale *
                (1 - _press * 0.05) *
                (widget.idleBreath && _motion
                    ? 1 + 0.022 * math.sin(t * 2 * math.pi / 6)
                    : 1),
          ),
          child: child,
        ),
        child: widget.child == null ? null : Center(child: widget.child),
      ),
    );
    if (!interactive) {
      return Semantics(label: widget.semanticLabel, child: orb);
    }
    return Semantics(
      button: true,
      label: widget.semanticLabel,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => _down = true,
        onTapCancel: () => _down = false,
        onTapUp: (_) => _down = false,
        onTap: widget.onTap == null ? null : _tap,
        onLongPress: widget.onLongPress == null
            ? null
            : () {
                _down = false;
                if (widget.haptics) HapticFeedback.mediumImpact();
                widget.onLongPress!();
              },
        child: orb,
      ),
    );
  }
}

class _OrbPainter extends CustomPainter {
  _OrbPainter({
    required this.t,
    required this.palette,
    required this.ripples,
    required this.scale,
  });

  final double t;
  final OrbPalette palette;
  final List<double> ripples;
  final double scale;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide * 0.36 * scale;

    // Halou exterior, foarte discret.
    canvas.drawCircle(
      c,
      r * 1.45,
      Paint()
        ..shader = RadialGradient(
          colors: [
            palette.a.withValues(alpha: 0.28),
            palette.b.withValues(alpha: 0.08),
            palette.a.withValues(alpha: 0),
          ],
          stops: const [0.45, 0.75, 1],
        ).createShader(Rect.fromCircle(center: c, radius: r * 1.45)),
    );

    // Unde la atingere.
    for (final age in ripples) {
      final k = (age / 1.4).clamp(0.0, 1.0);
      final e = Curves.easeOutCubic.transform(k);
      canvas.drawCircle(
        c,
        r * (1 + 0.55 * e),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..color = palette.b.withValues(alpha: 0.5 * (1 - k)),
      );
    }

    // Conturul „viu”: un cerc ușor deformat de unde lente.
    final body = Path();
    const n = 72;
    for (var i = 0; i <= n; i++) {
      final a = i / n * 2 * math.pi;
      final wobble =
          1 +
          0.020 * math.sin(3 * a + t * 0.9) +
          0.014 * math.sin(5 * a - t * 1.25) +
          0.010 * math.sin(2 * a + t * 0.55);
      final p = c + Offset(math.cos(a), math.sin(a)) * r * wobble;
      i == 0 ? body.moveTo(p.dx, p.dy) : body.lineTo(p.dx, p.dy);
    }
    body.close();

    canvas.save();
    canvas.clipPath(body);
    final box = Rect.fromCircle(center: c, radius: r * 1.1);
    canvas.drawRect(
      box,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [palette.b, palette.a, palette.c],
        ).createShader(box),
    );

    // Trei „lumini” care se plimbă încet în interior (efect de mesh).
    final blobs = [
      (palette.b, 0.0, 0.38, 0.47),
      (palette.c, 2.1, 0.31, 0.43),
      (palette.a, 4.2, 0.27, 0.36),
    ];
    for (final (color, phase, sx, sy) in blobs) {
      final p =
          c +
          Offset(
                math.cos(t * sx + phase),
                math.sin(t * sy + phase * 1.3),
              ) *
              r *
              0.48;
      canvas.drawCircle(
        p,
        r * 0.95,
        Paint()
          ..shader = RadialGradient(
            colors: [
              color.withValues(alpha: 0.9),
              color.withValues(alpha: 0),
            ],
          ).createShader(Rect.fromCircle(center: p, radius: r * 0.95)),
      );
    }

    // Umbră jos-dreapta, pentru volum.
    final shade = c + Offset(r * 0.45, r * 0.55);
    canvas.drawCircle(
      shade,
      r * 1.1,
      Paint()
        ..shader = RadialGradient(
          colors: [
            const Color(0xFF000000).withValues(alpha: 0.22),
            const Color(0x00000000),
          ],
        ).createShader(Rect.fromCircle(center: shade, radius: r * 1.1)),
    );

    // Reflexie sus-stânga.
    final hi = c + Offset(-r * 0.32, -r * 0.42);
    canvas.drawCircle(
      hi,
      r * 0.7,
      Paint()
        ..shader = RadialGradient(
          colors: [
            const Color(0xFFFFFFFF).withValues(alpha: 0.45),
            const Color(0x00FFFFFF),
          ],
        ).createShader(Rect.fromCircle(center: hi, radius: r * 0.7)),
    );
    canvas.restore();

    // Margine fină, ca de sticlă.
    canvas.drawPath(
      body,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = const Color(0xFFFFFFFF).withValues(alpha: 0.28),
    );
  }

  @override
  bool shouldRepaint(_OrbPainter old) => true;
}
