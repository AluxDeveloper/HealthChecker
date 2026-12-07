import 'package:cupertino_ui/cupertino_ui.dart';

import '../models/day.dart';
import '../models/journey.dart';
import '../services/journey_store.dart';
import '../services/settings_store.dart';
import '../theme/format.dart';
import '../theme/health.dart';
import '../widgets/flair.dart';
import '../widgets/heartbeat.dart';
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

/// Progresul: tendința scorului zilnic, consecvența, harta zilelor,
/// dispoziția și reperele atinse.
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
          final now = journey.now;
          final goal = settings.value.proteinGoal;
          final secondary = CupertinoColors.secondaryLabel.resolveFrom(context);
          final teal = HealthColors.teal.resolveFrom(context);

          // Harta: 12 săptămâni, prima coloană începe luni.
          final today = dayStart(now);
          final start = addDays(today, -(today.weekday - 1) - 7 * 11);
          final scores = <double?>[
            for (var i = 0; i < 84; i++)
              if (addDays(start, i).isAfter(today))
                null
              else
                journey.logs[dayKey(addDays(start, i))]?.score,
          ];
          final last14 = [for (var k = 13; k >= 0; k--) addDays(today, -k)];
          int? balanceOn(DateTime d) {
            final l = journey.logs[dayKey(d)];
            return l == null ? null : JourneyMath.balance(l, goal);
          }

          final balances = [for (final d in last14) balanceOn(d)];
          double? avg(Iterable<int?> v) {
            final x = v.whereType<int>().toList();
            return x.isEmpty ? null : x.reduce((a, b) => a + b) / x.length;
          }

          final thisWeek = avg(balances.skip(7));
          final lastWeek = avg(balances.take(7));
          final checkIns = last14
              .skip(7)
              .where((d) => journey.logs[dayKey(d)]?.checkedIn ?? false)
              .length;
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
                      child: _BalanceCard(
                        average: thisWeek,
                        previous: lastWeek,
                        balances: balances,
                        days: last14,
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
                              label: 'Current streak',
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
                              value: checkIns,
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
                                        ? 'Your week in numbers, plus next week’s focus.'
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
              const SliverToBoxAdapter(child: SectionLabel('Last 12 weeks')),
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                sliver: SliverToBoxAdapter(
                  child: AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ActivityHeatmap(scores: scores, color: teal),
                        const SizedBox(height: 10),
                        Text(
                          'Each square is a day. Darker means more of the plan done.',
                          style: TextStyle(fontSize: 13, color: secondary),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SliverToBoxAdapter(
                child: SectionLabel('Mood · last 14 days'),
              ),
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                sliver: SliverToBoxAdapter(
                  child: AppCard(
                    child:
                        last14.any((d) => journey.logs[dayKey(d)]?.mood != null)
                        ? MoodChart(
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
                          )
                        : Padding(
                            padding: const EdgeInsets.symmetric(vertical: 18),
                            child: Center(
                              child: Text(
                                'Check in on Today to see your mood here.',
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

  /// Reperele atinse primele (cele mai noi sus), apoi restul.
  List<Achievement> _ordered() {
    final done = journey.unlocked.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return [
      for (final e in done) e.key,
      for (final a in Achievement.values)
        if (!journey.unlocked.containsKey(a)) a,
    ];
  }
}

class _BalanceCard extends StatelessWidget {
  const _BalanceCard({
    required this.average,
    required this.previous,
    required this.balances,
    required this.days,
  });

  final double? average;
  final double? previous;
  final List<int?> balances;
  final List<DateTime> days;

  @override
  Widget build(BuildContext context) {
    final secondary = CupertinoColors.secondaryLabel.resolveFrom(context);
    final label = CupertinoColors.label.resolveFrom(context);
    final avg = average;
    final prev = previous;
    final delta = avg == null || prev == null ? null : (avg - prev).round();
    final up = (delta ?? 0) >= 0;
    final deltaColor = up
        ? CupertinoColors.systemGreen.resolveFrom(context)
        : CupertinoColors.systemOrange.resolveFrom(context);
    final big = TextStyle(
      fontSize: 40,
      fontWeight: FontWeight.w700,
      letterSpacing: -1,
      color: label,
    );
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Balance score',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: secondary,
            ),
          ),
          const SizedBox(height: 4),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              avg == null
                  ? Text('—', style: big)
                  : CountUp(value: avg.round(), style: big),
              const SizedBox(width: 8),
              Text(
                '7-day average',
                style: TextStyle(fontSize: 14, color: secondary),
              ),
              const Spacer(),
              if (delta != null)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: deltaColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    '${up ? '▲' : '▼'} ${delta.abs()} vs last week',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: deltaColor,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Combines plan completion, how you feel and protein intake.',
            style: TextStyle(fontSize: 13, color: secondary),
          ),
          const SizedBox(height: 14),
          DayBars(
            scores: [for (final b in balances) b == null ? null : b / 100],
            labels: [for (final d in days) weekdayShort[d.weekday - 1][0]],
            color: HealthColors.crimson.resolveFrom(context),
            height: 72,
          ),
        ],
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
  const _MilestoneRow({required this.achievement, required this.unlockedAt});

  final Achievement achievement;
  final DateTime? unlockedAt;

  @override
  Widget build(BuildContext context) {
    final done = unlockedAt != null;
    final teal = HealthColors.teal.resolveFrom(context);
    final secondary = CupertinoColors.secondaryLabel.resolveFrom(context);
    final tertiary = CupertinoColors.tertiaryLabel.resolveFrom(context);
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
                ],
              ),
            ),
            const SizedBox(width: 8),
            done
                ? Text(
                    AppFormat.day(unlockedAt!),
                    style: TextStyle(fontSize: 12.5, color: secondary),
                  )
                : Icon(CupertinoIcons.lock, size: 16, color: tertiary),
          ],
        ),
      ),
    );
  }
}
