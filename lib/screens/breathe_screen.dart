import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';

import '../companion/brain.dart';
import '../companion/orb.dart';

/// Respirație ghidată de un minut: sfera se umflă la inspir, stă la
/// pauză și se strânge la expir (ritm 4 · 4 · 6, de 4 ori). Expirul mai
/// lung decât inspirul ajută corpul să se liniștească.
class BreatheScreen extends StatefulWidget {
  const BreatheScreen({super.key, this.haptics = true});

  final bool haptics;

  @override
  State<BreatheScreen> createState() => _BreatheScreenState();
}

enum _Stage { intro, running, done }

class _BreatheScreenState extends State<BreatheScreen>
    with SingleTickerProviderStateMixin {
  static const _inhale = 4.0;
  static const _hold = 4.0;
  static const _exhale = 6.0;
  static const _cycle = _inhale + _hold + _exhale;
  static const cycles = 4;

  // Ritmul respirației nu e o animație decorativă: rămâne în timp real
  // și când animațiile sistemului sunt reduse.
  late final AnimationController _c =
      AnimationController(
          vsync: this,
          duration: const Duration(seconds: (_cycle * cycles) ~/ 1),
          animationBehavior: AnimationBehavior.preserve,
        )
        ..addListener(_onTick)
        ..addStatusListener((s) {
          if (s == AnimationStatus.completed) {
            if (widget.haptics) HapticFeedback.mediumImpact();
            setState(() => _stage = _Stage.done);
          }
        });

  _Stage _stage = _Stage.intro;
  int _lastPhase = -1;

  double get _seconds => _c.value * _cycle * cycles;

  /// Faza (0 inspir, 1 pauză, 2 expir), secundele rămase din ea și
  /// mărimea sferei.
  ({int phase, int left, double scale, int cycle}) get _state {
    final s = _seconds;
    final cycle = (s ~/ _cycle).clamp(0, cycles - 1);
    final t = s - cycle * _cycle;
    const small = 0.68;
    if (t < _inhale) {
      final k = Curves.easeInOut.transform(t / _inhale);
      return (
        phase: 0,
        left: (_inhale - t).ceil(),
        scale: small + (1 - small) * k,
        cycle: cycle,
      );
    }
    if (t < _inhale + _hold) {
      return (
        phase: 1,
        left: (_inhale + _hold - t).ceil(),
        scale: 1,
        cycle: cycle,
      );
    }
    final k = Curves.easeInOut.transform((t - _inhale - _hold) / _exhale);
    return (
      phase: 2,
      left: (_cycle - t).ceil(),
      scale: 1 - (1 - small) * k,
      cycle: cycle,
    );
  }

  void _onTick() {
    final p = _state.phase;
    if (p != _lastPhase) {
      _lastPhase = p;
      if (widget.haptics && _stage == _Stage.running) {
        HapticFeedback.selectionClick();
      }
    }
  }

  void _start() {
    if (widget.haptics) HapticFeedback.lightImpact();
    setState(() => _stage = _Stage.running);
    _c.forward(from: 0);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  static const _phaseText = ['Breathe in', 'Hold', 'Breathe out'];
  static const _phaseMood = [
    AvatarMood.curious,
    AvatarMood.thinking,
    AvatarMood.happy,
  ];

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    final bottom = MediaQuery.paddingOf(context).bottom;
    final width = MediaQuery.sizeOf(context).width;
    final orbSize = width * 0.78;
    return CupertinoPageScaffold(
      backgroundColor: const Color(0xFF070A12),
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) {
          final st = _state;
          final mood = switch (_stage) {
            _Stage.intro => AvatarMood.sleepy,
            _Stage.running => _phaseMood[st.phase],
            _Stage.done => AvatarMood.happy,
          };
          final remaining = (_cycle * cycles - _seconds).ceil();
          return Stack(
            children: [
              Positioned.fill(
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 1200),
                  decoration: BoxDecoration(
                    gradient: RadialGradient(
                      center: const Alignment(0, -0.15),
                      radius: 0.9,
                      colors: [
                        OrbPalette.of(mood).c.withValues(alpha: 0.35),
                        const Color(0xFF070A12),
                      ],
                    ),
                  ),
                ),
              ),
              Positioned(
                top: top + 6,
                right: 8,
                child: CupertinoButton(
                  padding: const EdgeInsets.all(10),
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Icon(
                    CupertinoIcons.xmark,
                    color: Color(0xCCFFFFFF),
                    semanticLabel: 'Close',
                  ),
                ),
              ),
              Positioned(
                top: top + 18,
                left: 24,
                child: const Text(
                  'ONE-MINUTE RESET',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.6,
                    color: Color(0x99FFFFFF),
                  ),
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                top: top + 70,
                child: Center(
                  child: PresenceOrb(
                    mood: mood,
                    size: orbSize,
                    idleBreath: _stage != _Stage.running,
                    scale: _stage == _Stage.running ? st.scale : 0.8,
                    haptics: false,
                  ),
                ),
              ),
              Positioned(
                left: 28,
                right: 28,
                bottom: bottom + 28,
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 400),
                  child: switch (_stage) {
                    _Stage.intro => _intro(),
                    _Stage.running => _running(st, remaining),
                    _Stage.done => _done(),
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  static const _title = TextStyle(
    fontSize: 32,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.6,
    color: CupertinoColors.white,
  );
  static const _body = TextStyle(
    fontSize: 16,
    height: 1.4,
    color: Color(0xB3FFFFFF),
  );

  Widget _primary(String text, VoidCallback onPressed) => SizedBox(
    width: double.infinity,
    child: CupertinoButton(
      color: CupertinoColors.white,
      borderRadius: BorderRadius.circular(16),
      onPressed: onPressed,
      child: Text(
        text,
        style: const TextStyle(
          color: Color(0xFF0B0F17),
          fontWeight: FontWeight.w700,
        ),
      ),
    ),
  );

  Widget _intro() => Column(
    key: const ValueKey('intro'),
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      const Text('Slow down for a minute', style: _title),
      const SizedBox(height: 10),
      const Text(
        'Follow the light: breathe in for 4, hold for 4, breathe out for 6. '
        'A longer exhale tells your body it is safe to relax.',
        style: _body,
      ),
      const SizedBox(height: 26),
      _primary('Begin', _start),
    ],
  );

  Widget _running(
    ({int phase, int left, double scale, int cycle}) st,
    int remaining,
  ) => Column(
    key: const ValueKey('run'),
    mainAxisSize: MainAxisSize.min,
    children: [
      AnimatedSwitcher(
        duration: const Duration(milliseconds: 350),
        child: Text(
          _phaseText[st.phase],
          key: ValueKey(st.phase),
          style: _title.copyWith(fontSize: 36),
        ),
      ),
      const SizedBox(height: 6),
      Text(
        '${st.left}',
        style: const TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.w500,
          color: Color(0xB3FFFFFF),
          fontFeatures: [FontFeature.tabularFigures()],
        ),
      ),
      const SizedBox(height: 28),
      Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (var i = 0; i < cycles; i++)
            AnimatedContainer(
              duration: const Duration(milliseconds: 300),
              width: i == st.cycle ? 22 : 7,
              height: 7,
              margin: const EdgeInsets.symmetric(horizontal: 3),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(4),
                color: i <= st.cycle
                    ? CupertinoColors.white
                    : const Color(0x40FFFFFF),
              ),
            ),
        ],
      ),
      const SizedBox(height: 14),
      Text(
        '0:${remaining.toString().padLeft(2, '0')} left',
        style: const TextStyle(fontSize: 13, color: Color(0x80FFFFFF)),
      ),
    ],
  );

  Widget _done() => Column(
    key: const ValueKey('done'),
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      const Text('Well done', style: _title),
      const SizedBox(height: 10),
      const Text(
        'Notice how your shoulders and jaw feel now. '
        'You can come back to this any time the day gets heavy.',
        style: _body,
      ),
      const SizedBox(height: 26),
      _primary('Finish', () => Navigator.of(context).pop()),
      CupertinoButton(
        onPressed: _start,
        child: const Center(
          child: Text('Once more', style: TextStyle(color: Color(0xCCFFFFFF))),
        ),
      ),
    ],
  );
}
