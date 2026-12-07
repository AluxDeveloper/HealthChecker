import 'dart:math' as math;

import 'package:cupertino_ui/cupertino_ui.dart';

/// Sfatul asistentului, afișat lângă sferă: numele cu un punct colorat și
/// textul, care apare cuvânt cu cuvânt (ca un răspuns „scris” în timp real).
/// Tot textul e așezat de la început, deci cardul nu își schimbă mărimea.
class CompanionText extends StatefulWidget {
  const CompanionText({
    super.key,
    required this.name,
    required this.text,
    required this.accent,
    this.light = false,
    this.fontSize = 17,
  });

  final String name;
  final String text;
  final Color accent;

  /// Text alb (pe fundal închis).
  final bool light;
  final double fontSize;

  @override
  State<CompanionText> createState() => _CompanionTextState();
}

class _CompanionTextState extends State<CompanionText>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this);
  late List<String> _words = _split(widget.text);
  bool _motion = true;

  static List<String> _split(String s) =>
      s.split(' ').where((w) => w.isNotEmpty).toList();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _motion = !MediaQuery.disableAnimationsOf(context);
    _play();
  }

  @override
  void didUpdateWidget(CompanionText old) {
    super.didUpdateWidget(old);
    if (old.text != widget.text) {
      _words = _split(widget.text);
      _play();
    }
  }

  void _play() {
    if (!_motion) {
      _c.value = 1;
      return;
    }
    _c.duration = Duration(
      milliseconds: math.min(1400, 260 + _words.length * 55),
    );
    _c.forward(from: 0);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final base = widget.light
        ? CupertinoColors.white
        : CupertinoColors.label.resolveFrom(context);
    final muted = widget.light
        ? const Color(0xB3FFFFFF)
        : CupertinoColors.secondaryLabel.resolveFrom(context);
    final style = CupertinoTheme.of(context).textTheme.textStyle.copyWith(
      fontSize: widget.fontSize,
      height: 1.32,
      fontWeight: FontWeight.w500,
      letterSpacing: -0.2,
      color: base,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 500),
              width: 7,
              height: 7,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: widget.accent,
              ),
            ),
            const SizedBox(width: 7),
            Text(
              widget.name.toUpperCase(),
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.2,
                color: muted,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        AnimatedBuilder(
          animation: _c,
          builder: (context, _) {
            final n = _words.length;
            final p = _c.value * (n + 2);
            return Text.rich(
              TextSpan(
                children: [
                  for (var i = 0; i < n; i++)
                    TextSpan(
                      text: i == n - 1 ? _words[i] : '${_words[i]} ',
                      style: TextStyle(
                        color: base.withValues(
                          alpha: (p - i).clamp(0.0, 1.0) * base.a,
                        ),
                      ),
                    ),
                ],
              ),
              semanticsLabel: widget.text,
              style: style,
            );
          },
        ),
      ],
    );
  }
}
