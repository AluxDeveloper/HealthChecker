import 'dart:math' as math;

import 'package:cupertino_ui/cupertino_ui.dart';

import '../models/day.dart';
import '../models/diet.dart';
import '../models/journey.dart';
import '../models/settings.dart';
import '../services/haptics.dart';
import '../services/journey_store.dart';
import '../services/settings_store.dart';
import '../theme/format.dart';
import '../theme/health.dart';
import '../widgets/flair.dart';
import '../widgets/heartbeat.dart';
import '../widgets/sheets.dart';
import 'today_screen.dart' show moodColors, moodWords;
import 'week_wrapped.dart';
import '../widgets/glass.dart';

/// Pictograma fiecărui reper.
IconData achievementIcon(Achievement a) => switch (a) {
  Achievement.hello => CupertinoIcons.checkmark_seal,
  Achievement.warmingUp => CupertinoIcons.arrow_up_right,
  Achievement.fullWeek => CupertinoIcons.calendar,
  Achievement.habitHero => CupertinoIcons.rosette,
  Achievement.perfectDay => CupertinoIcons.checkmark_circle,
  Achievement.planner => CupertinoIcons.square_list,
  Achievement.stockedUp => CupertinoIcons.cart,
  Achievement.proteinPro => CupertinoIcons.bolt,
  Achievement.comeback => CupertinoIcons.arrow_counterclockwise,
  Achievement.reflective => CupertinoIcons.chart_bar_square,
};

const _months = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

/// Culorile PulsUp: roșu pe negru.
const _red = Color(0xFFE5202E);
const _redLight = Color(0xFFFF4D57);
const _redDeep = Color(0xFFB3121F);
const _white = CupertinoColors.white;
const _white70 = Color(0xB3FFFFFF);
const _white50 = Color(0x80FFFFFF);
const _white10 = Color(0x1AFFFFFF);

/// Media unei liste, fără zilele goale.
double? _avg(Iterable<int?> v) {
  final x = v.whereType<int>().toList();
  return x.isEmpty ? null : x.reduce((a, b) => a + b) / x.length;
}

Duration _anim(BuildContext context, int ms) =>
    MediaQuery.disableAnimationsOf(context)
    ? Duration.zero
    : Duration(milliseconds: ms);

/// Progresul, simplu: un card mare cu scorul (săptămână sau lună), seria,
/// mâncarea, dispoziția, analiza săptămânii și reperele.
class ProgressScreen extends StatelessWidget {
  const ProgressScreen({
    super.key,
    required this.journey,
    required this.settings,
  });

  final JourneyStore journey;
  final SettingsStore settings;

  void _openReview(BuildContext context) {
    Navigator.of(context, rootNavigator: true).push(
      CupertinoPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) => WeekWrapped(journey: journey, settings: settings),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bg = CupertinoColors.systemGroupedBackground.resolveFrom(context);
    return CupertinoPageScaffold(
      backgroundColor: bg,
      child: ListenableBuilder(
        listenable: Listenable.merge([journey, settings]),
        builder: (context, _) {
          final s = settings.value;
          final today = dayStart(journey.now);
          final week = [for (var k = 6; k >= 0; k--) addDays(today, -k)];
          final secondary = CupertinoColors.secondaryLabel.resolveFrom(context);
          var i = 0;

          return CustomScrollView(
            slivers: [
              CupertinoSliverNavigationBar(
                largeTitle: const Text('Progress'),
                backgroundColor: bg.withValues(alpha: 0.85),
                border: null,
              ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                sliver: SliverList.list(
                  children: [
                    FadeSlideIn(
                      index: i++,
                      child: _Overview(journey: journey, settings: s),
                    ),
                    const SizedBox(height: 12),
                    FadeSlideIn(
                      index: i++,
                      child: _StreakCard(journey: journey, week: week),
                    ),
                    const SizedBox(height: 12),
                    FadeSlideIn(
                      index: i++,
                      child: _FoodCard(
                        journey: journey,
                        settings: s,
                        days: week,
                      ),
                    ),
                    const SizedBox(height: 12),
                    FadeSlideIn(
                      index: i++,
                      child: _MoodCard(journey: journey, days: week),
                    ),
                    const SizedBox(height: 12),
                    FadeSlideIn(
                      index: i++,
                      child: _ReviewCard(
                        lastReview: journey.lastReview,
                        onTap: () => _openReview(context),
                      ),
                    ),
                  ],
                ),
              ),
              SliverToBoxAdapter(
                child: SectionLabel(
                  'Milestones',
                  trailing: Text(
                    '${journey.unlocked.length} of ${Achievement.values.length}',
                    style: TextStyle(fontSize: 13, color: secondary),
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: SizedBox(
                  height: 132,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    itemCount: Achievement.values.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 10),
                    itemBuilder: (context, k) {
                      final a = _ordered()[k];
                      return _Badge(
                        achievement: a,
                        unlockedAt: journey.unlocked[a],
                        progress: journey.progressOf(a),
                      );
                    },
                  ),
                ),
              ),
              const TabBarSpace(extra: 24),
            ],
          );
        },
      ),
    );
  }

  /// Reperele atinse primele (cele mai noi întâi), apoi cele mai aproape.
  List<Achievement> _ordered() {
    final done = journey.unlocked.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    double closeness(Achievement a) {
      final (now, target) = journey.progressOf(a);
      return target == 0 ? 0 : now / target;
    }

    final open = [
      for (final a in Achievement.values)
        if (!journey.unlocked.containsKey(a)) a,
    ]..sort((a, b) => closeness(b).compareTo(closeness(a)));
    return [for (final e in done) e.key, ...open];
  }
}

// ───────────────────────── Cardul principal ─────────────────────────

/// Cardul negru de sus: inelul scorului și, dedesubt, săptămâna (zile pe
/// care le poți atinge) sau luna (calendar).
class _Overview extends StatefulWidget {
  const _Overview({required this.journey, required this.settings});

  final JourneyStore journey;
  final AppSettings settings;

  @override
  State<_Overview> createState() => _OverviewState();
}

class _OverviewState extends State<_Overview> {
  bool _month = false;

  /// Ziua aleasă din săptămână (0 = acum 6 zile ... 6 = azi).
  int? _selected;

  /// Câte luni în urmă, în modul lună.
  int _back = 0;

  JourneyStore get journey => widget.journey;
  int get goal => widget.settings.proteinGoal;

  @override
  Widget build(BuildContext context) {
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: _white10, width: 0.5),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF1F1F22), Color(0xFF0B0B0C), Color(0xFF000000)],
        ),
      ),
      child: Stack(
        children: [
          // strălucire roșie în colțul de sus
          Positioned(
            top: -120,
            right: -90,
            child: Container(
              width: 280,
              height: 280,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    _red.withValues(alpha: 0.28),
                    _red.withValues(alpha: 0),
                  ],
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    GlassSegmentedControl<bool>(
                      brightness: Brightness.dark,
                      groupValue: _month,
                      children: const {
                        false: Text('Week'),
                        true: Text('Month'),
                      },
                      onValueChanged: (v) => setState(() {
                        _month = v ?? false;
                        _selected = null;
                      }),
                    ),
                    const Spacer(),
                    CupertinoButton(
                      padding: EdgeInsets.zero,
                      minimumSize: const Size(32, 32),
                      onPressed: () => _explainBalance(context),
                      child: const Icon(
                        CupertinoIcons.info_circle,
                        size: 21,
                        color: _white70,
                        semanticLabel: 'What is balance?',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                MediaQuery.disableAnimationsOf(context)
                    ? (_month ? _monthView(context) : _weekView(context))
                    : AnimatedSize(
                        duration: const Duration(milliseconds: 280),
                        curve: Curves.easeOutCubic,
                        alignment: Alignment.topCenter,
                        child: _month
                            ? _monthView(context)
                            : _weekView(context),
                      ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ── Săptămâna ──

  Widget _weekView(BuildContext context) {
    final today = dayStart(journey.now);
    final days = [for (var k = 13; k >= 0; k--) addDays(today, -k)];
    final logs = [for (final d in days) journey.logs[dayKey(d)]];
    final balances = [
      for (final l in logs) l == null ? null : JourneyMath.balance(l, goal),
    ];
    final week = days.skip(7).toList();
    final weekLogs = logs.skip(7).map((l) => l ?? const DayLog()).toList();
    final weekBalances = balances.skip(7).toList();
    final thisWeek = _avg(weekBalances);
    final lastWeek = _avg(balances.take(7));
    final delta = thisWeek == null || lastWeek == null
        ? null
        : (thisWeek - lastWeek).round();

    final sel = _selected;
    final int? score;
    final String headline;
    final String sub;
    final List<_Stat> stats;

    if (sel == null) {
      final active = weekLogs.where((l) => l.active).length;
      final eaten = weekLogs.fold(0, (a, l) => a + l.mealsEaten);
      final planned = weekLogs.fold(0, (a, l) => a + l.mealsPlanned);
      final proteinDays = weekLogs
          .where((l) => l.mealsEaten > 0 && l.proteinEaten >= goal)
          .length;
      score = thisWeek?.round();
      (headline, sub) = switch ((thisWeek, delta)) {
        (null, _) => (
          'Your week starts here',
          'Check in or tick off a meal to see your progress.',
        ),
        (_, final int d) when d >= 5 => (
          'Better than last week',
          'Up $d points. Keep the same rhythm.',
        ),
        (_, final int d) when d <= -5 => (
          'A slower week',
          'Down ${d.abs()} points. One small step a day is enough.',
        ),
        _ => (
          active >= 5 ? 'A steady week' : 'Building the habit',
          '$active of 7 days active so far.',
        ),
      };
      stats = [
        _Stat('$active/7', 'Days active', active / 7),
        _Stat(
          planned == 0 ? '—' : '$eaten/$planned',
          'Meals eaten',
          planned == 0 ? 0 : eaten / planned,
        ),
        _Stat('$proteinDays/7', 'Protein days', proteinDays / 7),
      ];
    } else {
      final day = week[sel];
      final log = weekLogs[sel];
      score = weekBalances[sel];
      headline = sameDay(day, today) ? 'Today' : weekdayNames[day.weekday - 1];
      sub = [
        '${day.day} ${_months[day.month - 1]}',
        if (log.mood case final m?) '${moodWords[m - 1]} mood',
        if (!log.active) 'nothing logged',
      ].join(' · ');
      stats = [
        _Stat(
          log.tasksTotal == 0 ? '—' : '${log.tasksDone}/${log.tasksTotal}',
          'Tasks',
          log.tasksTotal == 0 ? 0 : log.tasksDone / log.tasksTotal,
        ),
        _Stat(
          log.mealsPlanned == 0 ? '—' : '${log.mealsEaten}/${log.mealsPlanned}',
          'Meals',
          log.mealsPlanned == 0 ? 0 : log.mealsEaten / log.mealsPlanned,
        ),
        _Stat(
          log.mealsEaten == 0 ? '—' : '${log.proteinEaten} g',
          'Protein',
          goal == 0 ? 0 : log.proteinEaten / goal,
        ),
      ];
    }

    final hasData = weekBalances.any((b) => b != null);

    return Column(
      key: const ValueKey('week'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            _ScoreRing(score: score, size: 112),
            const SizedBox(width: 18),
            Expanded(
              child: AnimatedSwitcher(
                duration: _anim(context, 220),
                child: Column(
                  key: ValueKey('$sel'),
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      headline,
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.3,
                        color: _white,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      sub,
                      style: const TextStyle(
                        fontSize: 14,
                        height: 1.3,
                        color: _white70,
                      ),
                    ),
                    if (sel == null && delta != null) ...[
                      const SizedBox(height: 10),
                      _DeltaTag(delta: delta),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),
        _WeekStrip(
          days: week,
          balances: weekBalances,
          active: [for (final l in weekLogs) l.active],
          selected: sel,
          onTap: (k) {
            Haptics.selection();
            setState(() => _selected = _selected == k ? null : k);
          },
        ),
        const SizedBox(height: 8),
        Center(
          child: Text(
            !hasData
                ? 'Your days will fill in here'
                : sel == null
                ? 'Tap a day to see it'
                : 'Tap it again for the whole week',
            style: const TextStyle(fontSize: 12.5, color: _white50),
          ),
        ),
        const SizedBox(height: 16),
        _StatRow(stats: stats),
      ],
    );
  }

  // ── Luna ──

  Widget _monthView(BuildContext context) {
    final now = journey.now;
    final month = DateTime(now.year, now.month - _back);
    final daysIn = DateTime(month.year, month.month + 1, 0).day;
    final lead = DateTime(month.year, month.month).weekday - 1;
    final rows = ((lead + daysIn) / 7).ceil();
    final logs = [
      for (var d = 1; d <= daysIn; d++)
        journey.logs[dayKey(DateTime(month.year, month.month, d))],
    ];
    final active = logs.where((l) => l?.active ?? false).length;
    final perfect = logs.where((l) => l?.perfect ?? false).length;
    final avg = _avg([
      for (final l in logs) l == null ? null : JourneyMath.balance(l, goal),
    ]);
    final elapsed = _back == 0 ? now.day : daysIn;

    Widget arrow(IconData icon, String label, VoidCallback? onTap) =>
        CupertinoButton(
          padding: EdgeInsets.zero,
          minimumSize: const Size(36, 36),
          onPressed: onTap == null
              ? null
              : () {
                  Haptics.selection();
                  onTap();
                },
          child: Icon(
            icon,
            size: 20,
            color: onTap == null ? _white10 : _white,
            semanticLabel: label,
          ),
        );

    return Column(
      key: const ValueKey('month'),
      children: [
        Row(
          children: [
            arrow(
              CupertinoIcons.chevron_left,
              'Previous month',
              _back >= 12 ? null : () => setState(() => _back++),
            ),
            Expanded(
              child: Text(
                '${_months[month.month - 1]} ${month.year}',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: _white,
                ),
              ),
            ),
            arrow(
              CupertinoIcons.chevron_right,
              'Next month',
              _back == 0 ? null : () => setState(() => _back--),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            for (final w in weekdayShort)
              Expanded(
                child: Text(
                  w[0],
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 12, color: _white50),
                ),
              ),
          ],
        ),
        const SizedBox(height: 6),
        for (var r = 0; r < rows; r++)
          Row(
            children: [
              for (var c = 0; c < 7; c++)
                Expanded(
                  child: _monthCell(
                    context,
                    month,
                    r * 7 + c - lead + 1,
                    daysIn,
                  ),
                ),
            ],
          ),
        const SizedBox(height: 10),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Text('Less', style: TextStyle(fontSize: 12, color: _white50)),
            const SizedBox(width: 6),
            for (final a in const [0.0, 0.3, 0.55, 0.8, 1.0])
              Container(
                width: 13,
                height: 13,
                margin: const EdgeInsets.symmetric(horizontal: 2),
                decoration: BoxDecoration(
                  color: a == 0 ? _white10 : _red.withValues(alpha: a),
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            const SizedBox(width: 6),
            const Text('More', style: TextStyle(fontSize: 12, color: _white50)),
          ],
        ),
        const SizedBox(height: 16),
        _StatRow(
          stats: [
            _Stat('$active', 'Active days', active / elapsed),
            _Stat('$perfect', 'Perfect days', perfect / elapsed),
            _Stat(
              avg == null ? '—' : '${avg.round()}',
              'Avg balance',
              (avg ?? 0) / 100,
            ),
          ],
        ),
      ],
    );
  }

  Widget _monthCell(BuildContext context, DateTime month, int n, int daysIn) {
    if (n < 1 || n > daysIn) return const SizedBox(height: 40);
    final now = journey.now;
    final day = DateTime(month.year, month.month, n);
    final log = journey.logs[dayKey(day)];
    final future = day.isAfter(dayStart(now));
    final isToday = sameDay(day, now);
    final score = log == null || !log.active ? null : math.max(0.3, log.score);
    return Semantics(
      button: !future,
      label:
          '${weekdayNames[day.weekday - 1]} $n, '
          '${score == null ? 'no activity' : '${(log!.score * 100).round()}% of plan'}',
      excludeSemantics: true,
      child: GestureDetector(
        onTap: future
            ? null
            : () {
                Haptics.selection();
                _showDay(context, day, log);
              },
        child: Container(
          height: 36,
          margin: const EdgeInsets.all(2),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: score == null
                ? (future ? null : _white10.withValues(alpha: 0.06))
                : _red.withValues(alpha: score),
            borderRadius: BorderRadius.circular(10),
            border: isToday ? Border.all(color: _white, width: 1.5) : null,
          ),
          child: Text(
            '$n',
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: isToday || (score ?? 0) > 0.55
                  ? FontWeight.w700
                  : FontWeight.w500,
              color: future
                  ? const Color(0x40FFFFFF)
                  : score == null
                  ? _white50
                  : _white,
            ),
          ),
        ),
      ),
    );
  }

  void _showDay(BuildContext context, DateTime day, DayLog? log) {
    final balance = log == null ? null : JourneyMath.balance(log, goal);
    final rows = <(String, String)>[
      ('Balance', balance == null ? '—' : '$balance / 100'),
      if (log != null && log.tasksTotal > 0)
        ('Tasks', '${log.tasksDone} of ${log.tasksTotal} done'),
      if (log != null && log.mealsPlanned > 0)
        ('Meals', '${log.mealsEaten} of ${log.mealsPlanned} eaten'),
      if (log != null && log.mealsEaten > 0) ...[
        ('Calories', '${thousands(log.kcalEaten)} kcal'),
        ('Protein', '${log.proteinEaten} g of $goal g'),
      ],
      if (log?.mood case final m?) ('Mood', moodWords[m - 1]),
      if (log?.energy case final e?)
        ('Energy', const ['Low', 'Moderate', 'High'][e - 1]),
    ];
    showCupertinoModalPopup<void>(
      context: context,
      builder: (context) {
        final label = CupertinoColors.label.resolveFrom(context);
        final secondary = CupertinoColors.secondaryLabel.resolveFrom(context);
        return Container(
          decoration: BoxDecoration(
            color: CupertinoColors.systemGroupedBackground.resolveFrom(context),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
          ),
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Center(child: SheetHandle()),
                  const SizedBox(height: 14),
                  Text(
                    '${weekdayNames[day.weekday - 1]}, ${day.day} '
                    '${_months[day.month - 1]}',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      color: label,
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (log == null || (!log.active && log.items == 0))
                    Padding(
                      padding: const EdgeInsets.only(bottom: 20),
                      child: Text(
                        'Nothing was logged on this day.',
                        style: TextStyle(fontSize: 15, color: secondary),
                      ),
                    )
                  else
                    AppCard(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 6,
                      ),
                      child: Column(
                        children: [
                          for (final (k, v) in rows)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              child: Row(
                                children: [
                                  Text(
                                    k,
                                    style: TextStyle(
                                      fontSize: 15.5,
                                      color: secondary,
                                    ),
                                  ),
                                  const Spacer(),
                                  Text(
                                    v,
                                    style: TextStyle(
                                      fontSize: 15.5,
                                      fontWeight: FontWeight.w600,
                                      color: label,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          if (log.note.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 4, bottom: 8),
                              child: Text(
                                '“${log.note}”',
                                style: TextStyle(
                                  fontSize: 15,
                                  fontStyle: FontStyle.italic,
                                  color: label,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: CupertinoButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Close'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  void _explainBalance(BuildContext context) {
    Haptics.selection();
    final today = journey.today;
    String pct(double v) => '${(v.clamp(0, 1) * 100).round()}%';
    final parts = <String>[
      if (today.items > 0) 'Plan done: ${pct(today.score)}',
      if (today.checkedIn && today.mood != null)
        'How you feel: ${moodWords[today.mood! - 1]}',
      if (today.mealsPlanned > 0) 'Protein: ${today.proteinEaten} of $goal g',
    ];
    showCupertinoDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (context) => CupertinoAlertDialog(
        title: const Text('What is balance?'),
        content: Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(
            'A daily score from 0 to 100. It combines three things: how much '
            'of your plan you did, how you felt in the check-in and your '
            'protein against your goal.\n\n'
            '${parts.isEmpty ? 'Today has no data yet.' : 'Today:\n${parts.join('\n')}'}',
            textAlign: TextAlign.left,
          ),
        ),
        actions: [
          CupertinoDialogAction(
            isDefaultAction: true,
            onPressed: () => Navigator.pop(context),
            child: const Text('Got it'),
          ),
        ],
      ),
    );
  }
}

/// Inelul roșu al scorului, cu cifra în mijloc. Se animă la fiecare schimbare.
class _ScoreRing extends StatelessWidget {
  const _ScoreRing({required this.score, required this.size});

  final int? score;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: score == null ? 'No balance yet' : 'Balance $score of 100',
      excludeSemantics: true,
      child: TweenAnimationBuilder<double>(
        tween: Tween(end: (score ?? 0).toDouble()),
        duration: _anim(context, 750),
        curve: Curves.easeOutCubic,
        builder: (context, v, _) => SizedBox.square(
          dimension: size,
          child: CustomPaint(
            painter: _RingPainter(v / 100),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    score == null ? '—' : '${v.round()}',
                    style: TextStyle(
                      fontSize: size * 0.3,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -1,
                      height: 1,
                      color: _white,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  const SizedBox(height: 3),
                  const Text(
                    'balance',
                    style: TextStyle(fontSize: 12, color: _white50),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.progress);

  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = size.shortestSide * 0.085;
    final c = size.center(Offset.zero);
    final r = (size.shortestSide - stroke) / 2;
    final rect = Rect.fromCircle(center: c, radius: r);
    Paint line() => Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;

    canvas.drawCircle(c, r, line()..color = _white10);
    final p = progress.clamp(0.0, 1.0);
    if (p <= 0) return;
    final sweep = math.pi * 2 * p;
    // strălucire sub arc
    canvas.drawArc(
      rect,
      -math.pi / 2,
      sweep,
      false,
      line()
        ..color = _red.withValues(alpha: 0.55)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, stroke * 0.7),
    );
    canvas.drawArc(
      rect,
      -math.pi / 2,
      sweep,
      false,
      line()
        ..shader = const SweepGradient(
          colors: [_redDeep, _red, _redLight],
          stops: [0, 0.6, 1],
          transform: GradientRotation(-math.pi / 2),
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.progress != progress;
}

/// Cele 7 zile ale săptămânii, ca bare pe care le poți atinge.
class _WeekStrip extends StatelessWidget {
  const _WeekStrip({
    required this.days,
    required this.balances,
    required this.active,
    required this.selected,
    required this.onTap,
  });

  final List<DateTime> days;
  final List<int?> balances;
  final List<bool> active;
  final int? selected;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    const height = 84.0;
    return Row(
      children: [
        for (var k = 0; k < days.length; k++)
          Expanded(
            child: () {
              final b = balances[k];
              final isSel = selected == k;
              final dim = selected != null && !isSel;
              final isToday = k == days.length - 1;
              final fill = b == null
                  ? (active[k] ? 0.08 : 0.0)
                  : math.max(0.08, b / 100);
              return Semantics(
                button: true,
                selected: isSel,
                label:
                    '${weekdayNames[days[k].weekday - 1]}, '
                    '${b == null ? 'no balance' : 'balance $b'}',
                excludeSemantics: true,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => onTap(k),
                  child: AnimatedOpacity(
                    opacity: dim ? 0.4 : 1,
                    duration: _anim(context, 200),
                    child: Column(
                      children: [
                        Container(
                          height: height,
                          margin: const EdgeInsets.symmetric(horizontal: 7),
                          alignment: Alignment.bottomCenter,
                          decoration: BoxDecoration(
                            color: _white10,
                            borderRadius: BorderRadius.circular(10),
                            border: isSel
                                ? Border.all(color: _white, width: 1.5)
                                : null,
                          ),
                          child: AnimatedContainer(
                            duration: _anim(context, 450),
                            curve: Curves.easeOutCubic,
                            height: height * fill,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(10),
                              gradient: const LinearGradient(
                                begin: Alignment.bottomCenter,
                                end: Alignment.topCenter,
                                colors: [_redDeep, _redLight],
                              ),
                              boxShadow: fill > 0
                                  ? [
                                      BoxShadow(
                                        color: _red.withValues(alpha: 0.35),
                                        blurRadius: 10,
                                      ),
                                    ]
                                  : null,
                            ),
                          ),
                        ),
                        const SizedBox(height: 7),
                        Text(
                          weekdayShort[days[k].weekday - 1][0],
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: isSel || isToday
                                ? FontWeight.w700
                                : FontWeight.w500,
                            color: isToday ? _redLight : _white70,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }(),
          ),
      ],
    );
  }
}

class _Stat {
  const _Stat(this.value, this.label, this.progress);

  final String value;
  final String label;
  final double progress;
}

/// Trei cifre mici, fiecare cu o linie de progres.
class _StatRow extends StatelessWidget {
  const _StatRow({required this.stats});

  final List<_Stat> stats;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (var k = 0; k < stats.length; k++) ...[
          if (k > 0) const SizedBox(width: 8),
          Expanded(
            child: Container(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
              decoration: BoxDecoration(
                color: const Color(0x0FFFFFFF),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    stats[k].value,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: _white,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                  Text(
                    stats[k].label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12, color: _white50),
                  ),
                  const SizedBox(height: 8),
                  _Bar(progress: stats[k].progress, track: _white10),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// Linie de progres roșie, subțire, animată.
class _Bar extends StatelessWidget {
  const _Bar({required this.progress, required this.track});

  final double progress;
  final Color track;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(3),
      child: Container(
        height: 4,
        color: track,
        alignment: Alignment.centerLeft,
        child: TweenAnimationBuilder<double>(
          tween: Tween(end: progress.clamp(0.0, 1.0)),
          duration: _anim(context, 600),
          curve: Curves.easeOutCubic,
          builder: (context, v, _) => FractionallySizedBox(
            widthFactor: v,
            child: Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(colors: [_redDeep, _redLight]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DeltaTag extends StatelessWidget {
  const _DeltaTag({required this.delta});

  final int delta;

  @override
  Widget build(BuildContext context) {
    final up = delta > 0;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: up ? _red.withValues(alpha: 0.2) : _white10,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            delta == 0
                ? CupertinoIcons.equal
                : up
                ? CupertinoIcons.arrow_up_right
                : CupertinoIcons.arrow_down_right,
            size: 13,
            color: up ? _redLight : _white70,
          ),
          const SizedBox(width: 4),
          Text(
            delta == 0 ? 'Same as last week' : '${delta.abs()} vs last week',
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: up ? _redLight : _white70,
            ),
          ),
        ],
      ),
    );
  }
}

// ───────────────────────── Cardurile de dedesubt ─────────────────────────

/// Titlu mic de card, cu ceva opțional în dreapta.
class _CardTitle extends StatelessWidget {
  const _CardTitle(this.text, {this.trailing});

  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(
          text,
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: CupertinoColors.label.resolveFrom(context),
          ),
        ),
        const Spacer(),
        ?trailing,
      ],
    );
  }
}

/// Seria de zile active, cu ultimele 7 zile ca puncte.
class _StreakCard extends StatelessWidget {
  const _StreakCard({required this.journey, required this.week});

  final JourneyStore journey;
  final List<DateTime> week;

  @override
  Widget build(BuildContext context) {
    final streak = journey.streak;
    final best = journey.bestStreak;
    final secondary = CupertinoColors.secondaryLabel.resolveFrom(context);
    final fill = CupertinoColors.tertiarySystemFill.resolveFrom(context);
    final red = HealthColors.crimson.resolveFrom(context);
    return AppCard(
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: red.withValues(alpha: streak > 0 ? 0.15 : 0.08),
            ),
            child: Icon(
              CupertinoIcons.flame_fill,
              size: 24,
              color: streak > 0 ? red : secondary,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  streak == 0 ? 'No streak yet' : '$streak-day streak',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: CupertinoColors.label.resolveFrom(context),
                  ),
                ),
                Text(
                  streak == 0
                      ? 'Check in today to start one.'
                      : 'Best: $best ${best == 1 ? 'day' : 'days'}',
                  style: TextStyle(fontSize: 13.5, color: secondary),
                ),
              ],
            ),
          ),
          Row(
            children: [
              for (final d in week)
                Padding(
                  padding: const EdgeInsets.only(left: 4),
                  child: Column(
                    children: [
                      Container(
                        width: 12,
                        height: 12,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: journey.logs[dayKey(d)]?.active ?? false
                              ? red
                              : fill,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        weekdayShort[d.weekday - 1][0],
                        style: TextStyle(fontSize: 10, color: secondary),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Caloriile sau proteinele din ultimele 7 zile, față de țintă.
/// O bară atinsă își arată valoarea.
class _FoodCard extends StatefulWidget {
  const _FoodCard({
    required this.journey,
    required this.settings,
    required this.days,
  });

  final JourneyStore journey;
  final AppSettings settings;
  final List<DateTime> days;

  @override
  State<_FoodCard> createState() => _FoodCardState();
}

class _FoodCardState extends State<_FoodCard> {
  bool _protein = false;
  int? _selected;

  @override
  Widget build(BuildContext context) {
    final secondary = CupertinoColors.secondaryLabel.resolveFrom(context);
    final label = CupertinoColors.label.resolveFrom(context);
    final red = HealthColors.crimson.resolveFrom(context);
    final logs = [for (final d in widget.days) widget.journey.logs[dayKey(d)]];
    final values = [
      for (final l in logs)
        (l?.mealsEaten ?? 0) > 0
            ? (_protein ? l!.proteinEaten : l!.kcalEaten)
            : null,
    ];
    final coverage = widget.settings.diet.structure.coverage;
    final target = _protein
        ? (widget.settings.proteinGoal * coverage).round()
        : (widget.settings.calories * coverage).round();
    final unit = _protein ? 'g' : 'kcal';
    String fmt(num v) =>
        _protein ? '${v.round()} $unit' : '${thousands(v.round())} $unit';
    final logged = values.whereType<int>().length;
    final sel = _selected;

    final String big;
    final String small;
    if (sel != null) {
      final day = widget.days[sel];
      big = values[sel] == null ? '—' : fmt(values[sel]!);
      small = '${weekdayNames[day.weekday - 1]} · target ${fmt(target)}';
    } else {
      final avg = _avg(values);
      big = avg == null ? '—' : fmt(avg);
      small = 'daily average · target ${fmt(target)}';
    }

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _CardTitle(
            'Food',
            trailing: GlassSegmentedControl<bool>(
              groupValue: _protein,
              children: const {false: Text('Calories'), true: Text('Protein')},
              onValueChanged: (v) => setState(() => _protein = v ?? false),
            ),
          ),
          const SizedBox(height: 10),
          if (logged == 0)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(
                'Mark meals as eaten (in Meals or Today) to see your calories '
                'and protein here.',
                style: TextStyle(fontSize: 15, height: 1.35, color: secondary),
              ),
            )
          else ...[
            Text(
              big,
              style: TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.5,
                color: label,
              ),
            ),
            Text(small, style: TextStyle(fontSize: 13.5, color: secondary)),
            const SizedBox(height: 14),
            _TargetBars(
              values: values,
              target: target,
              labels: [
                for (final d in widget.days) weekdayShort[d.weekday - 1][0],
              ],
              color: red,
              selected: sel,
              onTap: (k) {
                Haptics.selection();
                setState(() => _selected = _selected == k ? null : k);
              },
            ),
          ],
        ],
      ),
    );
  }
}

/// Coloane pe zile, cu linia țintei punctată. Zilele aproape de țintă
/// sunt pline, restul mai deschise.
class _TargetBars extends StatelessWidget {
  const _TargetBars({
    required this.values,
    required this.target,
    required this.labels,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  final List<int?> values;
  final int target;
  final List<String> labels;
  final Color color;
  final int? selected;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    const height = 96.0;
    final secondary = CupertinoColors.secondaryLabel.resolveFrom(context);
    final track = CupertinoColors.tertiarySystemFill.resolveFrom(context);
    final top = math.max(
      target * 1.3,
      values.whereType<int>().fold(0, math.max).toDouble(),
    );
    final targetY = top == 0 ? 0.0 : target / top * height;
    return Column(
      children: [
        SizedBox(
          height: height,
          child: Stack(
            children: [
              Positioned(
                left: 0,
                right: 0,
                bottom: targetY,
                child: CustomPaint(
                  size: const Size(double.infinity, 1.5),
                  painter: _DashPainter(secondary.withValues(alpha: 0.6)),
                ),
              ),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (var k = 0; k < values.length; k++)
                    Expanded(
                      child: () {
                        final v = values[k];
                        final near =
                            v != null &&
                            target > 0 &&
                            (v - target).abs() <= target * 0.1;
                        final dim = selected != null && selected != k;
                        return Semantics(
                          button: true,
                          selected: selected == k,
                          label: v == null ? 'No meals logged' : '$v',
                          excludeSemantics: true,
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () => onTap(k),
                            child: Align(
                              alignment: Alignment.bottomCenter,
                              child: AnimatedContainer(
                                duration: _anim(context, 400),
                                curve: Curves.easeOutCubic,
                                margin: const EdgeInsets.symmetric(
                                  horizontal: 7,
                                ),
                                height: v == null || top == 0
                                    ? 5
                                    : math.max(5, v / top * height),
                                decoration: BoxDecoration(
                                  color: v == null
                                      ? track
                                      : color.withValues(
                                          alpha: dim
                                              ? 0.25
                                              : near
                                              ? 1
                                              : 0.55,
                                        ),
                                  borderRadius: BorderRadius.circular(7),
                                ),
                              ),
                            ),
                          ),
                        );
                      }(),
                    ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            for (var k = 0; k < labels.length; k++)
              Expanded(
                child: Text(
                  labels[k],
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: selected == k
                        ? FontWeight.w700
                        : FontWeight.w400,
                    color: selected == k
                        ? CupertinoColors.label.resolveFrom(context)
                        : secondary,
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _DashPainter extends CustomPainter {
  _DashPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = size.height;
    for (var x = 0.0; x < size.width; x += 8) {
      canvas.drawLine(
        Offset(x, size.height / 2),
        Offset(math.min(x + 4, size.width), size.height / 2),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_DashPainter old) => old.color != color;
}

/// Dispoziția din ultimele 7 zile: un cerc colorat pe zi.
class _MoodCard extends StatelessWidget {
  const _MoodCard({required this.journey, required this.days});

  final JourneyStore journey;
  final List<DateTime> days;

  @override
  Widget build(BuildContext context) {
    final secondary = CupertinoColors.secondaryLabel.resolveFrom(context);
    final fill = CupertinoColors.tertiarySystemFill.resolveFrom(context);
    final moods = [for (final d in days) journey.logs[dayKey(d)]?.mood];
    final known = moods.whereType<int>().toList();
    final avg = known.isEmpty
        ? null
        : (known.reduce((a, b) => a + b) / known.length).round();

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _CardTitle(
            'Mood',
            trailing: avg == null
                ? null
                : Text(
                    'Mostly ${moodWords[avg - 1].toLowerCase()}',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: moodColors[avg - 1],
                    ),
                  ),
          ),
          const SizedBox(height: 12),
          if (known.isEmpty)
            Text(
              'Do the daily check-in on Today to see how you felt.',
              style: TextStyle(fontSize: 15, height: 1.35, color: secondary),
            )
          else
            Row(
              children: [
                for (var k = 0; k < days.length; k++)
                  Expanded(
                    child: Semantics(
                      label:
                          '${weekdayNames[days[k].weekday - 1]}: '
                          '${moods[k] == null ? 'no check-in' : moodWords[moods[k]! - 1]}',
                      excludeSemantics: true,
                      child: Column(
                        children: [
                          Container(
                            width: 30,
                            height: 30,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: moods[k] == null
                                  ? fill
                                  : moodColors[moods[k]! - 1],
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            weekdayShort[days[k].weekday - 1][0],
                            style: TextStyle(fontSize: 12, color: secondary),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          if (known.isNotEmpty) ...[
            const SizedBox(height: 14),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var m = 0; m < moodWords.length; m++) ...[
                  if (m > 0) const SizedBox(width: 10),
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: moodColors[m],
                    ),
                  ),
                  const SizedBox(width: 4),
                  Text(
                    moodWords[m],
                    style: TextStyle(fontSize: 12, color: secondary),
                  ),
                ],
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _ReviewCard extends StatelessWidget {
  const _ReviewCard({required this.lastReview, required this.onTap});

  final DateTime? lastReview;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      onTap: onTap,
      gradient: const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [_redLight, _red, _redDeep],
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              color: Color(0x33FFFFFF),
            ),
            child: const Icon(CupertinoIcons.sparkles, color: _white, size: 22),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Weekly review',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: _white,
                  ),
                ),
                Text(
                  lastReview == null
                      ? 'What worked and what to try next week.'
                      : 'Last one ${AppFormat.day(lastReview!).toLowerCase()}.',
                  style: const TextStyle(
                    fontSize: 14,
                    color: Color(0xDDFFFFFF),
                  ),
                ),
              ],
            ),
          ),
          const Icon(CupertinoIcons.chevron_right, color: _white),
        ],
      ),
    );
  }
}

/// Un reper, ca insignă pe rândul orizontal. Atins, își arată detaliile.
class _Badge extends StatelessWidget {
  const _Badge({
    required this.achievement,
    required this.unlockedAt,
    required this.progress,
  });

  final Achievement achievement;
  final DateTime? unlockedAt;
  final (int, int) progress;

  @override
  Widget build(BuildContext context) {
    final done = unlockedAt != null;
    final red = HealthColors.crimson.resolveFrom(context);
    final secondary = CupertinoColors.secondaryLabel.resolveFrom(context);
    final tertiary = CupertinoColors.tertiaryLabel.resolveFrom(context);
    final (now, target) = progress;
    return Semantics(
      button: true,
      label:
          '${achievement.title}, ${done ? 'reached' : 'not reached yet'}. '
          '${achievement.description}',
      excludeSemantics: true,
      child: SizedBox(
        width: 124,
        child: AppCard(
          padding: const EdgeInsets.fromLTRB(12, 14, 12, 12),
          onTap: () => _show(context),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: done
                      ? const LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [_redLight, _redDeep],
                        )
                      : null,
                  color: done
                      ? null
                      : CupertinoColors.tertiarySystemFill.resolveFrom(context),
                ),
                child: Icon(
                  done
                      ? achievementIcon(achievement)
                      : CupertinoIcons.lock_fill,
                  size: 19,
                  color: done ? _white : tertiary,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                achievement.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 14.5,
                  height: 1.2,
                  fontWeight: FontWeight.w600,
                  color: done
                      ? CupertinoColors.label.resolveFrom(context)
                      : secondary,
                ),
              ),
              const SizedBox(height: 6),
              if (done)
                Text(
                  AppFormat.day(unlockedAt!),
                  style: TextStyle(fontSize: 12, color: red),
                )
              else if (target > 1)
                _Bar(
                  progress: now / target,
                  track: CupertinoColors.tertiarySystemFill.resolveFrom(
                    context,
                  ),
                )
              else
                Text('Locked', style: TextStyle(fontSize: 12, color: tertiary)),
            ],
          ),
        ),
      ),
    );
  }

  void _show(BuildContext context) {
    Haptics.selection();
    final done = unlockedAt != null;
    final (now, target) = progress;
    showCupertinoModalPopup<void>(
      context: context,
      builder: (context) {
        final label = CupertinoColors.label.resolveFrom(context);
        final secondary = CupertinoColors.secondaryLabel.resolveFrom(context);
        return Container(
          width: double.infinity,
          decoration: BoxDecoration(
            color: CupertinoColors.systemGroupedBackground.resolveFrom(context),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
          ),
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const SheetHandle(),
                  const SizedBox(height: 18),
                  Container(
                    width: 76,
                    height: 76,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: done
                          ? const LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [_redLight, _redDeep],
                            )
                          : null,
                      color: done
                          ? null
                          : CupertinoColors.tertiarySystemFill.resolveFrom(
                              context,
                            ),
                      boxShadow: done
                          ? [
                              BoxShadow(
                                color: _red.withValues(alpha: 0.4),
                                blurRadius: 24,
                              ),
                            ]
                          : null,
                    ),
                    child: Icon(
                      achievementIcon(achievement),
                      size: 34,
                      color: done ? _white : secondary,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    achievement.title,
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      color: label,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    achievement.description,
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 15.5, color: secondary),
                  ),
                  const SizedBox(height: 18),
                  if (done)
                    Text(
                      'Reached ${AppFormat.day(unlockedAt!).toLowerCase()}',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: HealthColors.crimson.resolveFrom(context),
                      ),
                    )
                  else if (target > 1) ...[
                    Text(
                      '$now of $target',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: label,
                      ),
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      width: 200,
                      child: _Bar(
                        progress: now / target,
                        track: CupertinoColors.tertiarySystemFill.resolveFrom(
                          context,
                        ),
                      ),
                    ),
                  ] else
                    Text(
                      'Not reached yet',
                      style: TextStyle(fontSize: 15, color: secondary),
                    ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: CupertinoButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Close'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
