import 'package:cupertino_ui/cupertino_ui.dart';

import '../companion/orb.dart';
import '../companion/brain.dart';
import '../models/day.dart';
import '../models/journey.dart';
import '../models/settings.dart';
import '../services/journey_store.dart';
import '../services/settings_store.dart';
import '../widgets/flair.dart';
import '../widgets/heartbeat.dart';
import 'today_screen.dart' show moodWords;
import '../services/haptics.dart';

/// Recenzia săptămânală ca „poveste” pe ecran întreg (în stilul Wrapped):
/// pagini animate care avansează singure, apoi alegerea obiectivului pentru
/// săptămâna următoare. Atingere în dreapta = înainte, în stânga = înapoi,
/// ținut apăsat = pauză.
class WeekWrapped extends StatefulWidget {
  const WeekWrapped({super.key, required this.journey, required this.settings});

  final JourneyStore journey;
  final SettingsStore settings;

  @override
  State<WeekWrapped> createState() => _WeekWrappedState();
}

class _WeekWrappedState extends State<WeekWrapped>
    with SingleTickerProviderStateMixin {
  static const _pages = 8;
  static const _backgrounds = [
    [Color(0xFF070A12), Color(0xFF14213D)],
    [Color(0xFF070A12), Color(0xFF0E3A36)],
    [Color(0xFF070A12), Color(0xFF1B2559)],
    [Color(0xFF070A12), Color(0xFF3A2142)],
    [Color(0xFF070A12), Color(0xFF13315C)],
    [Color(0xFF070A12), Color(0xFF0E3A36)],
    [Color(0xFF070A12), Color(0xFF3B2A1E)],
    [Color(0xFF070A12), Color(0xFF1A1F2B)],
  ];

  late final AnimationController _c =
      AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 6500),
      )..addStatusListener((s) {
        if (s == AnimationStatus.completed && _page < _pages - 1) {
          _go(_page + 1);
        }
      });
  late final WeekSummary _week = widget.journey.week;
  late WeeklyFocus _focus = widget.settings.value.focus;
  int _page = 0;
  bool _motion = true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _motion = !MediaQuery.disableAnimationsOf(context);
    if (_motion && _c.isDismissed) _c.forward();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _go(int page) {
    if (page < 0 || page >= _pages) return;
    if (widget.settings.value.haptics) Haptics.selection();
    setState(() => _page = page);
    if (_motion && page < _pages - 1) {
      _c.forward(from: 0);
    } else {
      _c.stop();
    }
  }

  Future<void> _finish() async {
    if (widget.settings.value.haptics) Haptics.heavy();
    await widget.journey.completeReview(_focus);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    return CupertinoPageScaffold(
      backgroundColor: const Color(0xFF000000),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapUp: (d) {
          final w = MediaQuery.sizeOf(context).width;
          d.localPosition.dx < w * 0.3 ? _go(_page - 1) : _go(_page + 1);
        },
        onLongPressStart: (_) => _c.stop(),
        onLongPressEnd: (_) {
          if (_motion && _page < _pages - 1) _c.forward();
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 600),
          curve: Curves.easeInOut,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: _backgrounds[_page],
            ),
          ),
          child: Stack(
            children: [
              Positioned.fill(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 450),
                  transitionBuilder: (child, a) => FadeTransition(
                    opacity: a,
                    child: ScaleTransition(
                      scale: Tween(begin: 0.94, end: 1.0).animate(a),
                      child: child,
                    ),
                  ),
                  child: KeyedSubtree(
                    key: ValueKey(_page),
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(26, top + 70, 26, 40),
                      child: _content(context),
                    ),
                  ),
                ),
              ),
              Positioned(
                left: 12,
                right: 12,
                top: top + 10,
                child: Row(
                  children: [
                    for (var i = 0; i < _pages; i++)
                      Expanded(
                        child: Container(
                          height: 3.5,
                          margin: const EdgeInsets.symmetric(horizontal: 2),
                          decoration: BoxDecoration(
                            color: const Color(0x44FFFFFF),
                            borderRadius: BorderRadius.circular(2),
                          ),
                          child: AnimatedBuilder(
                            animation: _c,
                            builder: (context, _) => FractionallySizedBox(
                              alignment: Alignment.centerLeft,
                              widthFactor: i < _page
                                  ? 1
                                  : i > _page
                                  ? 0
                                  : (_motion && i < _pages - 1 ? _c.value : 1),
                              child: Container(
                                decoration: BoxDecoration(
                                  color: CupertinoColors.white,
                                  borderRadius: BorderRadius.circular(2),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              Positioned(
                right: 6,
                top: top + 18,
                child: CupertinoButton(
                  padding: const EdgeInsets.all(8),
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Icon(
                    CupertinoIcons.xmark,
                    color: CupertinoColors.white,
                    semanticLabel: 'Close',
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static const _h1 = TextStyle(
    fontSize: 32,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.7,
    height: 1.1,
    color: CupertinoColors.white,
  );
  static const _body = TextStyle(
    fontSize: 17,
    height: 1.4,
    color: Color(0xBFFFFFFF),
  );
  static const _big = TextStyle(
    fontSize: 88,
    fontWeight: FontWeight.w700,
    letterSpacing: -3,
    height: 1,
    color: CupertinoColors.white,
  );

  Widget _content(BuildContext context) {
    final s = widget.settings.value;
    final w = _week;
    final first = w.days.first;
    final last = w.days.last;
    String md(DateTime d) => '${_months[d.month - 1]} ${d.day}';

    switch (_page) {
      case 0:
        return Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // decorativ: atingerile trec mai departe (pagina următoare)
            const IgnorePointer(
              child: PresenceOrb(mood: AvatarMood.curious, size: 190),
            ),
            const SizedBox(height: 26),
            const Text(
              'Your week\nin review',
              textAlign: TextAlign.center,
              style: _h1,
            ),
            const SizedBox(height: 12),
            Text('${md(first)} – ${md(last)}', style: _body),
            const SizedBox(height: 40),
            const Text(
              'Tap to continue',
              style: TextStyle(color: Color(0x80FFFFFF), letterSpacing: 0.4),
            ),
          ],
        );
      case 1:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Text('You showed up on', style: _body),
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                CountUp(value: w.activeDays, style: _big),
                const Text(' / 7 days', style: _h1),
              ],
            ),
            const SizedBox(height: 26),
            Row(
              children: [
                for (var i = 0; i < 7; i++)
                  Expanded(
                    child: FadeSlideIn(
                      index: i + 2,
                      child: Column(
                        children: [
                          Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: w.logs[i].active
                                  ? CupertinoColors.white
                                  : const Color(0x33FFFFFF),
                            ),
                            child: w.logs[i].active
                                ? const Icon(
                                    CupertinoIcons.checkmark,
                                    size: 18,
                                    color: Color(0xFF0E3A36),
                                  )
                                : null,
                          ),
                          const SizedBox(height: 6),
                          Text(
                            weekdayShort[w.days[i].weekday - 1],
                            style: const TextStyle(
                              fontSize: 12,
                              color: Color(0xCCFFFFFF),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 30),
            Text(
              widget.journey.streak > 0
                  ? 'Current streak: ${widget.journey.streak} days  ·  Best: ${widget.journey.bestStreak}'
                  : 'Every streak starts with day one.',
              style: _body,
            ),
          ],
        );
      case 2:
        Widget stat(int i, IconData icon, int v, String label) => FadeSlideIn(
          index: i,
          child: Padding(
            padding: const EdgeInsets.only(bottom: 22),
            child: Row(
              children: [
                Icon(icon, size: 26, color: const Color(0x99FFFFFF)),
                const SizedBox(width: 16),
                CountUp(
                  value: v,
                  style: _big.copyWith(fontSize: 64, letterSpacing: -2),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(label, style: _body.copyWith(fontSize: 19)),
                ),
              ],
            ),
          ),
        );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Text('This week you…', style: _h1),
            const SizedBox(height: 30),
            stat(
              1,
              CupertinoIcons.checkmark_circle,
              w.tasksDone,
              'health tasks done',
            ),
            stat(
              3,
              CupertinoIcons.square_list,
              w.mealsEaten,
              'planned meals eaten',
            ),
            stat(
              5,
              CupertinoIcons.waveform_path_ecg,
              w.checkIns,
              'daily check-ins',
            ),
            stat(7, CupertinoIcons.rosette, w.perfectDays, 'complete days'),
          ],
        );
      case 3:
        final best = w.bestDayIndex;
        return Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Text('Your best day', style: _body),
            const SizedBox(height: 10),
            Text(
              best == null ? '—' : weekdayNames[w.days[best].weekday - 1],
              style: _big.copyWith(fontSize: 58, letterSpacing: -2),
            ),
            const SizedBox(height: 30),
            if (best != null)
              SizedBox(
                width: 170,
                height: 170,
                child: TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: w.logs[best].score),
                  duration: const Duration(milliseconds: 1400),
                  curve: Curves.easeOutCubic,
                  builder: (context, v, _) => CustomPaint(
                    painter: RingPainter(
                      progress: v,
                      color: CupertinoColors.white,
                      track: const Color(0x33FFFFFF),
                      stroke: 14,
                    ),
                    child: Center(
                      child: Text('${(v * 100).round()}%', style: _h1),
                    ),
                  ),
                ),
              ),
            const SizedBox(height: 24),
            Text(
              best == null
                  ? 'No standout day yet. Next week is a blank page.'
                  : 'of the plan done. That’s the rhythm to copy.',
              textAlign: TextAlign.center,
              style: _body,
            ),
          ],
        );
      case 4:
        final avg = w.averageMood;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Text('Your mood', style: _h1),
            const SizedBox(height: 8),
            Text(
              avg == null
                  ? 'No check-ins this week yet.'
                  : 'Average ${avg.toStringAsFixed(1)} / 5 · ${moodWords[(avg.round() - 1).clamp(0, 4)]}',
              style: _body,
            ),
            const SizedBox(height: 24),
            MoodChart(
              moods: w.moods,
              labels: [for (final d in w.days) weekdayShort[d.weekday - 1]],
              color: CupertinoColors.white,
              textColor: const Color(0xCCFFFFFF),
              height: 180,
            ),
            const SizedBox(height: 24),
            if (w.insight case final insight?)
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0x26FFFFFF),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Text(insight, style: _body.copyWith(fontSize: 15.5)),
              ),
          ],
        );
      case 5:
      case 6:
        final wins = _page == 5;
        final items = wins ? w.wins : w.adjustments;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    wins ? 'What worked' : 'What to adjust',
                    style: _h1,
                  ),
                ),
                IgnorePointer(
                  child: PresenceOrb(
                    mood: wins ? AvatarMood.happy : AvatarMood.thinking,
                    size: 72,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 26),
            for (var i = 0; i < items.length; i++)
              FadeSlideIn(
                index: i * 2 + 1,
                child: Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: const Color(0x14FFFFFF),
                    border: Border.all(color: const Color(0x1FFFFFFF)),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        wins
                            ? CupertinoIcons.checkmark_circle
                            : CupertinoIcons.slider_horizontal_3,
                        size: 20,
                        color: const Color(0xCCFFFFFF),
                      ),
                      const SizedBox(width: 12),
                      Expanded(child: Text(items[i], style: _body)),
                    ],
                  ),
                ),
              ),
          ],
        );
      default:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Next week’s focus', style: _h1),
            const SizedBox(height: 8),
            Text(
              '${s.companionName} will tailor suggestions and reminders to it.',
              style: _body,
            ),
            const SizedBox(height: 20),
            Expanded(
              child: GridView.count(
                crossAxisCount: 2,
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                childAspectRatio: 1.35,
                children: [
                  for (final f in WeeklyFocus.values)
                    _FocusTile(
                      focus: f,
                      selected: f == _focus,
                      onTap: () {
                        if (s.haptics) Haptics.selection();
                        setState(() => _focus = f);
                      },
                    ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: CupertinoButton(
                color: CupertinoColors.white,
                borderRadius: BorderRadius.circular(16),
                onPressed: _finish,
                child: const Text(
                  'Save & finish',
                  style: TextStyle(
                    color: Color(0xFF232526),
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
          ],
        );
    }
  }

  static const _months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
}

class _FocusTile extends StatelessWidget {
  const _FocusTile({
    required this.focus,
    required this.selected,
    required this.onTap,
  });

  final WeeklyFocus focus;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: selected ? CupertinoColors.white : const Color(0x14FFFFFF),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: selected ? CupertinoColors.white : const Color(0x26FFFFFF),
            width: 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AnimatedScale(
              scale: selected ? 1.1 : 1,
              duration: const Duration(milliseconds: 250),
              curve: Curves.easeOutCubic,
              alignment: Alignment.centerLeft,
              child: Icon(
                focus.icon,
                size: 24,
                color: selected
                    ? const Color(0xFF0B1220)
                    : const Color(0xCCFFFFFF),
              ),
            ),
            const Spacer(),
            Text(
              focus.label,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: selected
                    ? const Color(0xFF232526)
                    : CupertinoColors.white,
              ),
            ),
            Text(
              focus.description,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                color: selected
                    ? const Color(0xFF555555)
                    : const Color(0xCCFFFFFF),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
