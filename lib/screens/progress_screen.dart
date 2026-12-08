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
import 'today_screen.dart' show moodWords;
import 'week_wrapped.dart';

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

/// Progresul, în cuvinte simple: cum a fost săptămâna, caloriile și
/// proteinele față de țintă, calendarul lunii, dispoziția și reperele.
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
          final secondary = CupertinoColors.secondaryLabel.resolveFrom(context);
          final week = [for (var k = 6; k >= 0; k--) addDays(today, -k)];
          final last14 = [for (var k = 13; k >= 0; k--) addDays(today, -k)];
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
                      child: _WeekCard(
                        journey: journey,
                        settings: s,
                        days: last14,
                      ),
                    ),
                    const SizedBox(height: 12),
                    FadeSlideIn(
                      index: i++,
                      child: _NutritionCard(
                        journey: journey,
                        settings: s,
                        days: week,
                      ),
                    ),
                    const SizedBox(height: 12),
                    FadeSlideIn(
                      index: i++,
                      child: Row(
                        children: [
                          Expanded(
                            child: _StatTile(
                              icon: CupertinoIcons.arrow_up_right,
                              value: journey.streak,
                              label: 'Day streak',
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _StatTile(
                              icon: CupertinoIcons.rosette,
                              value: journey.bestStreak,
                              label: 'Best streak',
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _StatTile(
                              icon: CupertinoIcons.checkmark_seal,
                              value: week
                                  .where(
                                    (d) =>
                                        journey.logs[dayKey(d)]?.checkedIn ??
                                        false,
                                  )
                                  .length,
                              label: 'Check-ins, 7 d',
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    FadeSlideIn(
                      index: i++,
                      child: AppCard(
                        onTap: () => _openReview(context),
                        gradient: HealthColors.navyGradient,
                        child: Row(
                          children: [
                            const Icon(
                              CupertinoIcons.chart_bar_square,
                              color: CupertinoColors.white,
                              size: 30,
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
                                      color: CupertinoColors.white,
                                    ),
                                  ),
                                  Text(
                                    journey.lastReview == null
                                        ? 'What worked, what to adjust, next week’s focus.'
                                        : 'Last one ${AppFormat.day(journey.lastReview!).toLowerCase()}.',
                                    style: const TextStyle(
                                      fontSize: 14,
                                      color: Color(0xCCFFFFFF),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const Icon(
                              CupertinoIcons.chevron_right,
                              color: Color(0xCCFFFFFF),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SliverToBoxAdapter(child: SectionLabel('Calendar')),
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                sliver: SliverToBoxAdapter(
                  child: _MonthCalendar(journey: journey, settings: s),
                ),
              ),
              const SliverToBoxAdapter(
                child: SectionLabel('How you felt · last 14 days'),
              ),
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                sliver: SliverToBoxAdapter(
                  child: AppCard(
                    child:
                        last14.any((d) => journey.logs[dayKey(d)]?.mood != null)
                        ? Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              MoodChart(
                                moods: [
                                  for (final d in last14)
                                    journey.logs[dayKey(d)]?.mood,
                                ],
                                labels: [
                                  for (final d in last14)
                                    weekdayShort[d.weekday - 1][0],
                                ],
                                color: HealthColors.medicalBlue.resolveFrom(
                                  context,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'Higher is better: from “Rough” at the bottom '
                                'to “Great” at the top.',
                                style: TextStyle(
                                  fontSize: 13,
                                  color: secondary,
                                ),
                              ),
                            ],
                          )
                        : Padding(
                            padding: const EdgeInsets.symmetric(vertical: 18),
                            child: Center(
                              child: Text(
                                'Do the daily check-in on Today to see how '
                                'you felt here.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 15,
                                  color: secondary,
                                ),
                              ),
                            ),
                          ),
                  ),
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
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                sliver: SliverToBoxAdapter(
                  child: AppCard(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Column(
                      children: [
                        for (final (k, a) in _ordered().indexed) ...[
                          if (k > 0)
                            Padding(
                              padding: const EdgeInsets.only(left: 62),
                              child: Container(
                                height: 0.5,
                                color: CupertinoColors.separator.resolveFrom(
                                  context,
                                ),
                              ),
                            ),
                          _MilestoneRow(
                            achievement: a,
                            unlockedAt: journey.unlocked[a],
                            progress: journey.progressOf(a),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
              const SliverToBoxAdapter(child: SizedBox(height: 40)),
            ],
          );
        },
      ),
    );
  }

  /// Reperele atinse primele (cele mai noi sus), apoi cele mai aproape.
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

/// Media unei liste, fără zilele goale.
double? _avg(Iterable<int?> v) {
  final x = v.whereType<int>().toList();
  return x.isEmpty ? null : x.reduce((a, b) => a + b) / x.length;
}

/// „Săptămâna asta”: o propoziție, scorul mediu și trei cifre simple.
class _WeekCard extends StatelessWidget {
  const _WeekCard({
    required this.journey,
    required this.settings,
    required this.days,
  });

  final JourneyStore journey;
  final AppSettings settings;

  /// Ultimele 14 zile, ultima e azi.
  final List<DateTime> days;

  @override
  Widget build(BuildContext context) {
    final goal = settings.proteinGoal;
    final secondary = CupertinoColors.secondaryLabel.resolveFrom(context);
    final label = CupertinoColors.label.resolveFrom(context);
    final logs = [for (final d in days) journey.logs[dayKey(d)]];
    final balances = [
      for (final l in logs) l == null ? null : JourneyMath.balance(l, goal),
    ];
    final thisWeek = _avg(balances.skip(7));
    final lastWeek = _avg(balances.take(7));
    final week = logs.skip(7).map((l) => l ?? const DayLog()).toList();
    final active = week.where((l) => l.active).length;
    final eaten = week.fold(0, (a, l) => a + l.mealsEaten);
    final planned = week.fold(0, (a, l) => a + l.mealsPlanned);
    final proteinDays = week
        .where((l) => l.mealsEaten > 0 && l.proteinEaten >= goal)
        .length;
    final delta = thisWeek == null || lastWeek == null
        ? null
        : (thisWeek - lastWeek).round();

    final (headline, sub) = switch ((thisWeek, delta)) {
      (null, _) => (
        'Your week starts here',
        'Check in or tick off a meal and your progress shows up here.',
      ),
      (_, final int d) when d >= 5 => (
        'Better than last week',
        'Your balance is up $d points. Keep the same rhythm.',
      ),
      (_, final int d) when d <= -5 => (
        'A slower week',
        'Balance is down ${d.abs()} points. One small step a day is enough.',
      ),
      _ => (
        active >= 5 ? 'A steady week' : 'Building the habit',
        '$active of 7 days active so far.',
      ),
    };

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                'THIS WEEK',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.6,
                  color: secondary,
                ),
              ),
              const Spacer(),
              CupertinoButton(
                padding: EdgeInsets.zero,
                minimumSize: const Size(28, 28),
                onPressed: () => _explainBalance(context),
                child: const Icon(
                  CupertinoIcons.info_circle,
                  size: 20,
                  semanticLabel: 'What is balance?',
                ),
              ),
            ],
          ),
          Text(
            headline,
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.3,
              color: label,
            ),
          ),
          const SizedBox(height: 2),
          Text(sub, style: TextStyle(fontSize: 14, color: secondary)),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              thisWeek == null
                  ? Text(
                      '—',
                      style: TextStyle(
                        fontSize: 34,
                        fontWeight: FontWeight.w700,
                        color: label,
                      ),
                    )
                  : CountUp(
                      value: thisWeek.round(),
                      style: TextStyle(
                        fontSize: 34,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -1,
                        color: label,
                      ),
                    ),
              Padding(
                padding: const EdgeInsets.only(left: 6, bottom: 6),
                child: Text(
                  '/ 100 balance',
                  style: TextStyle(fontSize: 14, color: secondary),
                ),
              ),
              const Spacer(),
              if (delta != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Tag(
                    '${delta >= 0 ? '▲' : '▼'} ${delta.abs()} vs last week',
                    color: delta >= 0
                        ? CupertinoColors.systemGreen.resolveFrom(context)
                        : CupertinoColors.systemOrange.resolveFrom(context),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          DayBars(
            scores: [
              for (final b in balances.skip(7)) b == null ? null : b / 100,
            ],
            labels: [for (final d in days.skip(7)) weekdayShort[d.weekday - 1]],
            color: HealthColors.crimson.resolveFrom(context),
            height: 64,
          ),
          const SizedBox(height: 16),
          _CountRow(
            label: 'Days active',
            value: '$active of 7',
            progress: active / 7,
            color: HealthColors.crimson.resolveFrom(context),
          ),
          _CountRow(
            label: 'Planned meals eaten',
            value: planned == 0 ? 'none planned' : '$eaten of $planned',
            progress: planned == 0 ? 0 : eaten / planned,
            color: HealthColors.teal.resolveFrom(context),
          ),
          _CountRow(
            label: 'Protein goal reached',
            value: '$proteinDays of 7 days',
            progress: proteinDays / 7,
            color: HealthColors.medicalBlue.resolveFrom(context),
          ),
        ],
      ),
    );
  }

  void _explainBalance(BuildContext context) {
    Haptics.selection();
    final today = journey.today;
    final goal = settings.proteinGoal;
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

class _CountRow extends StatelessWidget {
  const _CountRow({
    required this.label,
    required this.value,
    required this.progress,
    required this.color,
  });

  final String label;
  final String value;
  final double progress;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Column(
        children: [
          Row(
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 14.5,
                  color: CupertinoColors.label.resolveFrom(context),
                ),
              ),
              const Spacer(),
              Text(
                value,
                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w600,
                  color: CupertinoColors.label.resolveFrom(context),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ProgressLine(progress: progress, color: color),
        ],
      ),
    );
  }
}

/// Caloriile și proteinele mâncate în ultimele 7 zile, față de țintă.
class _NutritionCard extends StatelessWidget {
  const _NutritionCard({
    required this.journey,
    required this.settings,
    required this.days,
  });

  final JourneyStore journey;
  final AppSettings settings;
  final List<DateTime> days;

  @override
  Widget build(BuildContext context) {
    final secondary = CupertinoColors.secondaryLabel.resolveFrom(context);
    final logs = [for (final d in days) journey.logs[dayKey(d)]];
    final kcal = [
      for (final l in logs) (l?.mealsEaten ?? 0) > 0 ? l!.kcalEaten : null,
    ];
    final protein = [
      for (final l in logs) (l?.mealsEaten ?? 0) > 0 ? l!.proteinEaten : null,
    ];
    final coverage = settings.diet.structure.coverage;
    final kcalTarget = (settings.calories * coverage).round();
    final proteinTarget = (settings.proteinGoal * coverage).round();
    final labels = [for (final d in days) weekdayShort[d.weekday - 1][0]];
    final logged = kcal.whereType<int>().length;

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'FOOD · LAST 7 DAYS',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.6,
              color: secondary,
            ),
          ),
          const SizedBox(height: 4),
          if (logged == 0)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text(
                'Mark meals as eaten (in Meals or Today) to see your calories '
                'and protein against your targets.',
                style: TextStyle(fontSize: 15, height: 1.35, color: secondary),
              ),
            )
          else ...[
            Text(
              'On average ${thousands(_avg(kcal)!.round())} kcal and '
              '${_avg(protein)!.round()} g protein',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w600,
                color: CupertinoColors.label.resolveFrom(context),
              ),
            ),
            Text(
              'on the $logged ${logged == 1 ? 'day' : 'days'} you logged meals.',
              style: TextStyle(fontSize: 13.5, color: secondary),
            ),
            const SizedBox(height: 14),
            _TargetBars(
              title: 'Calories',
              values: kcal,
              target: kcalTarget,
              targetLabel: 'target ${thousands(kcalTarget)}',
              labels: labels,
              color: HealthColors.crimson.resolveFrom(context),
            ),
            const SizedBox(height: 16),
            _TargetBars(
              title: 'Protein',
              values: protein,
              target: proteinTarget,
              targetLabel: 'goal $proteinTarget g',
              labels: labels,
              color: HealthColors.medicalBlue.resolveFrom(context),
            ),
            if (coverage < 0.99) ...[
              const SizedBox(height: 10),
              Text(
                'Targets cover the meals in your plan '
                '(${(coverage * 100).round()}% of the day).',
                style: TextStyle(fontSize: 12.5, color: secondary),
              ),
            ],
          ],
        ],
      ),
    );
  }
}

/// Coloane pe zile cu linia țintei; zilele la țintă sunt pline, restul
/// mai deschise.
class _TargetBars extends StatelessWidget {
  const _TargetBars({
    required this.title,
    required this.values,
    required this.target,
    required this.targetLabel,
    required this.labels,
    required this.color,
  });

  final String title;
  final List<int?> values;
  final int target;
  final String targetLabel;
  final List<String> labels;
  final Color color;

  @override
  Widget build(BuildContext context) {
    const height = 70.0;
    final secondary = CupertinoColors.secondaryLabel.resolveFrom(context);
    final track = CupertinoColors.systemFill.resolveFrom(context);
    final top = math.max(
      target * 1.35,
      values.whereType<int>().fold(0, math.max).toDouble(),
    );
    final targetY = top == 0 ? 0.0 : target / top * height;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              title,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: CupertinoColors.label.resolveFrom(context),
              ),
            ),
            const Spacer(),
            Container(width: 12, height: 2, color: secondary),
            const SizedBox(width: 5),
            Text(targetLabel, style: TextStyle(fontSize: 12, color: secondary)),
          ],
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: height,
          child: Stack(
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (final v in values)
                    Expanded(
                      child: Container(
                        margin: const EdgeInsets.symmetric(horizontal: 6),
                        height: v == null || top == 0
                            ? 4
                            : math.max(4, v / top * height),
                        decoration: BoxDecoration(
                          color: v == null
                              ? track
                              : (target > 0 &&
                                    (v - target).abs() <= target * 0.1)
                              ? color
                              : color.withValues(alpha: 0.45),
                          borderRadius: BorderRadius.circular(5),
                        ),
                      ),
                    ),
                ],
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: targetY,
                child: Container(
                  height: 1.5,
                  color: secondary.withValues(alpha: 0.8),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 4),
        Row(
          children: [
            for (final l in labels)
              Expanded(
                child: Text(
                  l,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 11, color: secondary),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

/// Calendarul lunii: fiecare zi colorată după cât din plan a fost făcut.
/// O zi apăsată își arată detaliile.
class _MonthCalendar extends StatefulWidget {
  const _MonthCalendar({required this.journey, required this.settings});

  final JourneyStore journey;
  final AppSettings settings;

  @override
  State<_MonthCalendar> createState() => _MonthCalendarState();
}

class _MonthCalendarState extends State<_MonthCalendar> {
  int _back = 0; // câte luni în urmă

  @override
  Widget build(BuildContext context) {
    final now = widget.journey.now;
    final month = DateTime(now.year, now.month - _back);
    final first = DateTime(month.year, month.month);
    final daysIn = DateTime(month.year, month.month + 1, 0).day;
    final lead = first.weekday - 1;
    final teal = HealthColors.teal.resolveFrom(context);
    final secondary = CupertinoColors.secondaryLabel.resolveFrom(context);
    final label = CupertinoColors.label.resolveFrom(context);
    final empty = CupertinoColors.tertiarySystemFill.resolveFrom(context);
    final cells = lead + daysIn;
    final rows = (cells / 7).ceil();
    final active = [
      for (var d = 1; d <= daysIn; d++)
        widget
                .journey
                .logs[dayKey(DateTime(month.year, month.month, d))]
                ?.active ??
            false,
    ].where((a) => a).length;

    return AppCard(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 14),
      child: Column(
        children: [
          Row(
            children: [
              CupertinoButton(
                padding: EdgeInsets.zero,
                minimumSize: const Size(36, 36),
                onPressed: _back >= 12
                    ? null
                    : () {
                        Haptics.selection();
                        setState(() => _back++);
                      },
                child: const Icon(
                  CupertinoIcons.chevron_left,
                  size: 20,
                  semanticLabel: 'Previous month',
                ),
              ),
              Expanded(
                child: Column(
                  children: [
                    Text(
                      '${_months[month.month - 1]} ${month.year}',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: label,
                      ),
                    ),
                    Text(
                      '$active active ${active == 1 ? 'day' : 'days'}',
                      style: TextStyle(fontSize: 12.5, color: secondary),
                    ),
                  ],
                ),
              ),
              CupertinoButton(
                padding: EdgeInsets.zero,
                minimumSize: const Size(36, 36),
                onPressed: _back == 0
                    ? null
                    : () {
                        Haptics.selection();
                        setState(() => _back--);
                      },
                child: const Icon(
                  CupertinoIcons.chevron_right,
                  size: 20,
                  semanticLabel: 'Next month',
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              for (final w in weekdayShort)
                Expanded(
                  child: Text(
                    w[0],
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 12, color: secondary),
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
                    child: () {
                      final n = r * 7 + c - lead + 1;
                      if (n < 1 || n > daysIn) {
                        return const SizedBox(height: 40);
                      }
                      final day = DateTime(month.year, month.month, n);
                      final log = widget.journey.logs[dayKey(day)];
                      final future = day.isAfter(dayStart(now));
                      final isToday = sameDay(day, now);
                      final score = log == null || !log.active
                          ? null
                          : math.max(0.18, log.score);
                      return Semantics(
                        button: log != null,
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
                                  ? (future ? null : empty)
                                  : teal.withValues(alpha: score),
                              borderRadius: BorderRadius.circular(9),
                              border: isToday
                                  ? Border.all(
                                      color: HealthColors.crimson.resolveFrom(
                                        context,
                                      ),
                                      width: 1.6,
                                    )
                                  : null,
                            ),
                            child: Text(
                              '$n',
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: isToday
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                                color: score != null && score > 0.55
                                    ? CupertinoColors.white
                                    : future
                                    ? CupertinoColors.tertiaryLabel.resolveFrom(
                                        context,
                                      )
                                    : label,
                              ),
                            ),
                          ),
                        ),
                      );
                    }(),
                  ),
              ],
            ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text('Less', style: TextStyle(fontSize: 12, color: secondary)),
              const SizedBox(width: 6),
              for (final a in const [0.0, 0.25, 0.5, 0.75, 1.0])
                Container(
                  width: 14,
                  height: 14,
                  margin: const EdgeInsets.symmetric(horizontal: 2),
                  decoration: BoxDecoration(
                    color: a == 0 ? empty : teal.withValues(alpha: a),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              const SizedBox(width: 6),
              Text(
                'More of the plan done',
                style: TextStyle(fontSize: 12, color: secondary),
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _showDay(BuildContext context, DateTime day, DayLog? log) {
    final goal = widget.settings.proteinGoal;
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
      builder: (context) => Container(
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
                    color: CupertinoColors.label.resolveFrom(context),
                  ),
                ),
                const SizedBox(height: 12),
                if (log == null || (!log.active && log.items == 0))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 20),
                    child: Text(
                      'Nothing was logged on this day.',
                      style: TextStyle(
                        fontSize: 15,
                        color: CupertinoColors.secondaryLabel.resolveFrom(
                          context,
                        ),
                      ),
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
                                    color: CupertinoColors.secondaryLabel
                                        .resolveFrom(context),
                                  ),
                                ),
                                const Spacer(),
                                Text(
                                  v,
                                  style: TextStyle(
                                    fontSize: 15.5,
                                    fontWeight: FontWeight.w600,
                                    color: CupertinoColors.label.resolveFrom(
                                      context,
                                    ),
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
                                color: CupertinoColors.label.resolveFrom(
                                  context,
                                ),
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
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.icon,
    required this.value,
    required this.label,
  });

  final IconData icon;
  final int value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final secondary = CupertinoColors.secondaryLabel.resolveFrom(context);
    return AppCard(
      padding: const EdgeInsets.fromLTRB(14, 12, 10, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: secondary),
          const SizedBox(height: 10),
          CountUp(
            value: value,
            style: TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.5,
              color: CupertinoColors.label.resolveFrom(context),
            ),
          ),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 12.5, color: secondary),
          ),
        ],
      ),
    );
  }
}

class _MilestoneRow extends StatelessWidget {
  const _MilestoneRow({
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
    final teal = HealthColors.teal.resolveFrom(context);
    final secondary = CupertinoColors.secondaryLabel.resolveFrom(context);
    final tertiary = CupertinoColors.tertiaryLabel.resolveFrom(context);
    final (now, target) = progress;
    final showBar = !done && target > 1;
    return Semantics(
      label:
          '${achievement.title}, ${done ? 'reached' : 'not reached yet'}. '
          '${achievement.description}',
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: done
                    ? teal.withValues(alpha: 0.14)
                    : CupertinoColors.tertiarySystemFill.resolveFrom(context),
              ),
              child: Icon(
                achievementIcon(achievement),
                size: 18,
                color: done ? teal : tertiary,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    achievement.title,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: done
                          ? CupertinoColors.label.resolveFrom(context)
                          : secondary,
                    ),
                  ),
                  Text(
                    achievement.description,
                    style: TextStyle(fontSize: 13, color: secondary),
                  ),
                  if (showBar) ...[
                    const SizedBox(height: 6),
                    ProgressLine(progress: now / target, color: teal),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 10),
            done
                ? Text(
                    AppFormat.day(unlockedAt!),
                    style: TextStyle(fontSize: 12.5, color: secondary),
                  )
                : showBar
                ? Text(
                    '$now/$target',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: secondary,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  )
                : Icon(CupertinoIcons.lock, size: 16, color: tertiary),
          ],
        ),
      ),
    );
  }
}
