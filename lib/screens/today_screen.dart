import 'package:cupertino_ui/cupertino_ui.dart';

import '../companion/brain.dart';
import '../companion/companion_text.dart';
import '../companion/orb.dart';
import '../models/day.dart';
import '../models/journey.dart';
import '../models/task.dart';
import '../services/journey_store.dart';
import '../services/plan_store.dart';
import '../services/settings_store.dart';
import '../services/task_store.dart';
import '../theme/format.dart';
import '../theme/health.dart';
import '../widgets/day_arc.dart';
import '../widgets/flair.dart';
import '../widgets/heartbeat.dart';
import 'breathe_screen.dart';
import 'diet_setup_screen.dart';
import 'home_shell.dart';
import 'task_editor_sheet.dart';
import 'week_wrapped.dart';
import '../services/haptics.dart';
import '../widgets/glass.dart';

/// Culorile scalei de dispoziție (de la greu la foarte bine), sobre.
const moodColors = [
  Color(0xFF8E6BBF),
  Color(0xFF5B7BD6),
  Color(0xFF7A8A99),
  Color(0xFF14A38B),
  Color(0xFF16A34A),
];

/// Cuvintele scalei de dispoziție.
const moodWords = ['Rough', 'Low', 'Okay', 'Good', 'Great'];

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

/// Ecranul principal: asistentul cu scorul zilei, check-in-ul, arcul zilei
/// cu tot ce e programat, consecvența și respirația ghidată.
class TodayScreen extends StatefulWidget {
  const TodayScreen({
    super.key,
    required this.tasks,
    required this.settings,
    required this.plan,
    required this.journey,
    required this.onGo,
  });

  final TaskStore tasks;
  final SettingsStore settings;
  final PlanStore plan;
  final JourneyStore journey;
  final void Function(AppTab tab) onGo;

  @override
  State<TodayScreen> createState() => _TodayScreenState();
}

class _TodayScreenState extends State<TodayScreen> {
  CompanionLine? _tapped;
  int _tipIndex = 0;
  int? _draftMood;
  int _energy = 2;
  bool _editing = false;
  final _note = TextEditingController();
  final _name = TextEditingController();

  JourneyStore get journey => widget.journey;

  @override
  void dispose() {
    _note.dispose();
    _name.dispose();
    super.dispose();
  }

  bool get _haptics => widget.settings.value.haptics;

  static const _moodReplies = {
    1: CompanionLine(
      AvatarMood.worried,
      'Thank you for being honest. Let’s keep today light.',
    ),
    2: CompanionLine(
      AvatarMood.encouraging,
      'Noted. One small, doable thing is enough today.',
    ),
    3: CompanionLine(
      AvatarMood.thinking,
      'Steady is a good base. Let’s build on it.',
    ),
    4: CompanionLine(
      AvatarMood.happy,
      'Good to hear. Let’s keep that momentum.',
    ),
    5: CompanionLine(
      AvatarMood.celebrating,
      'Great. A good day to take on the harder task.',
    ),
  };

  void _nextTip(CompanionContext ctx) {
    journey.clearFresh();
    final tips = CompanionBrain.tips(ctx);
    setState(() {
      _tipIndex = (_tipIndex + 1) % tips.length;
      _tapped = tips[_tipIndex];
    });
  }

  void _breathe() {
    Navigator.of(context, rootNavigator: true).push(
      CupertinoPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) => BreatheScreen(haptics: _haptics),
      ),
    );
  }

  Future<void> _checkIn() async {
    final mood = _draftMood;
    if (mood == null) return;
    if (_haptics) Haptics.medium();
    await journey.checkIn(mood: mood, energy: _energy, note: _note.text);
    if (!mounted) return;
    setState(() {
      _draftMood = null;
      _editing = false;
      _tapped = null;
    });
  }

  void _openReview() {
    Navigator.of(context, rootNavigator: true).push(
      CupertinoPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) =>
            WeekWrapped(journey: journey, settings: widget.settings),
      ),
    );
  }

  Future<void> _planWeek() async {
    final result = await openDietSetup(
      context,
      settings: widget.settings,
      plan: widget.plan,
    );
    if (result == DietSetupResult.generated) widget.onGo(AppTab.meals);
  }

  @override
  Widget build(BuildContext context) {
    final bg = CupertinoColors.systemGroupedBackground.resolveFrom(context);
    return CupertinoPageScaffold(
      backgroundColor: bg,
      child: ListenableBuilder(
        listenable: Listenable.merge([
          widget.tasks,
          widget.plan,
          widget.settings,
          journey,
        ]),
        builder: (context, _) {
          final s = widget.settings.value;
          final ctx = journey.companionContext();
          final today = journey.today;
          final checkedIn = today.checkedIn && !_editing;

          // Ce arată asistentul: reacția la alegerea dispoziției, sfatul
          // ales prin atingere sau replica principală.
          var line = CompanionBrain.headline(ctx);
          if (!checkedIn && _draftMood != null) {
            line = _moodReplies[_draftMood]!;
          } else if (_tapped != null) {
            line = _tapped!;
          }

          var i = 0;
          Widget item(Widget child) => Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: FadeSlideIn(index: i++, child: child),
          );

          return CustomScrollView(
            slivers: [
              SliverToBoxAdapter(child: _header(context, s.displayName)),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 40),
                sliver: SliverList.list(
                  children: [
                    item(_presence(context, line, ctx)),
                    if (!s.onboarded) item(_welcomeCard(context)),
                    item(
                      AnimatedSize(
                        duration: const Duration(milliseconds: 380),
                        curve: Curves.easeOutCubic,
                        alignment: Alignment.topCenter,
                        child: checkedIn
                            ? _checkedInCard(context, today)
                            : _checkInCard(context),
                      ),
                    ),
                    item(_metrics(context, today)),
                    item(_dayCard(context)),
                    item(_consistencyCard(context)),
                    if (journey.reviewReady) item(_reviewBanner()),
                    if (journey.week.insight case final insight?)
                      item(_insightCard(context, insight)),
                    item(_resetCard(context)),
                  ],
                ),
              ),
              const TabBarSpace(extra: 0),
            ],
          );
        },
      ),
    );
  }

  // ── Antet și asistent ──────────────────────────────────────────

  Widget _header(BuildContext context, String name) {
    final now = journey.now;
    final h = now.hour;
    final hello = h < 5
        ? 'Good night'
        : h < 12
        ? 'Good morning'
        : h < 18
        ? 'Good afternoon'
        : 'Good evening';
    final date =
        '${weekdayNames[now.weekday - 1]}, ${now.day} ${_months[now.month - 1]}';
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        MediaQuery.paddingOf(context).top + 18,
        20,
        14,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            date.toUpperCase(),
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              letterSpacing: 1.1,
              color: CupertinoColors.secondaryLabel.resolveFrom(context),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            name == 'friend' ? hello : '$hello, $name',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 30,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.7,
              height: 1.1,
              color: CupertinoColors.label.resolveFrom(context),
            ),
          ),
        ],
      ),
    );
  }

  Widget _presence(
    BuildContext context,
    CompanionLine line,
    CompanionContext ctx,
  ) {
    final s = widget.settings.value;
    final score = JourneyMath.balance(journey.today, s.proteinGoal);
    final palette = OrbPalette.of(line.mood);
    return AppCard(
      padding: const EdgeInsets.fromLTRB(14, 16, 18, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              PresenceOrb(
                mood: line.mood,
                size: 112,
                haptics: s.haptics,
                onTap: () => _nextTip(ctx),
                onLongPress: _breathe,
                semanticLabel: score == null
                    ? s.companionName
                    : 'Balance score $score',
                child: score == null
                    ? null
                    : Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            '$score',
                            style: const TextStyle(
                              fontSize: 27,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -0.5,
                              height: 1,
                              color: CupertinoColors.white,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                          const SizedBox(height: 2),
                          const Text(
                            'BALANCE',
                            style: TextStyle(
                              fontSize: 8.5,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 1.1,
                              color: Color(0xD9FFFFFF),
                            ),
                          ),
                        ],
                      ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: CompanionText(
                  name: s.companionName,
                  text: line.text,
                  accent: palette.accent,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Icon(
                CupertinoIcons.hand_point_right,
                size: 13,
                color: CupertinoColors.tertiaryLabel.resolveFrom(context),
              ),
              const SizedBox(width: 6),
              Text(
                'Tap the circle for another tip · hold it to breathe',
                style: TextStyle(
                  fontSize: 12,
                  color: CupertinoColors.tertiaryLabel.resolveFrom(context),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ── Bun venit și check-in ──────────────────────────────────────

  Widget _primaryButton(String text, VoidCallback? onPressed) {
    return SizedBox(
      width: double.infinity,
      child: CupertinoButton(
        color: CupertinoColors.label.resolveFrom(context),
        disabledColor: CupertinoColors.quaternarySystemFill.resolveFrom(
          context,
        ),
        borderRadius: BorderRadius.circular(14),
        onPressed: onPressed,
        child: Text(
          text,
          style: TextStyle(
            fontWeight: FontWeight.w600,
            color: onPressed == null
                ? CupertinoColors.tertiaryLabel.resolveFrom(context)
                : CupertinoColors.systemBackground.resolveFrom(context),
          ),
        ),
      ),
    );
  }

  Widget _welcomeCard(BuildContext context) {
    final s = widget.settings.value;
    final secondary = CupertinoColors.secondaryLabel.resolveFrom(context);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Welcome',
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w700,
              color: CupertinoColors.label.resolveFrom(context),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'I’m ${s.companionName}. I follow your routine (meals, tasks, '
            'how you feel) and offer one short, practical suggestion at a '
            'time. What should I call you?',
            style: TextStyle(fontSize: 15, height: 1.4, color: secondary),
          ),
          const SizedBox(height: 12),
          CupertinoTextField(
            controller: _name,
            placeholder: 'Your name',
            textCapitalization: TextCapitalization.words,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            onSubmitted: (_) => _finishOnboarding(),
          ),
          const SizedBox(height: 12),
          _primaryButton('Continue', _finishOnboarding),
          Center(
            child: CupertinoButton(
              onPressed: () =>
                  widget.settings.update((s) => s.copyWith(onboarded: true)),
              child: Text('Skip for now', style: TextStyle(color: secondary)),
            ),
          ),
        ],
      ),
    );
  }

  void _finishOnboarding() {
    final name = _name.text.trim();
    FocusScope.of(context).unfocus();
    widget.settings.update(
      (s) => s.copyWith(
        userName: name.isEmpty ? s.userName : name,
        onboarded: true,
      ),
    );
    setState(() {
      _tapped = CompanionLine(
        AvatarMood.happy,
        name.isEmpty
            ? 'All set. Start with a quick check-in below.'
            : 'Nice to meet you, $name. Start with a quick check-in.',
      );
    });
  }

  Widget _checkInCard(BuildContext context) {
    final label = CupertinoColors.label.resolveFrom(context);
    final secondary = CupertinoColors.secondaryLabel.resolveFrom(context);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                'Daily check-in',
                style: TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w700,
                  color: label,
                ),
              ),
              const Spacer(),
              Text(
                '10 seconds',
                style: TextStyle(fontSize: 13, color: secondary),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'How are you feeling, honestly?',
            style: TextStyle(fontSize: 15, color: secondary),
          ),
          const SizedBox(height: 14),
          _MoodScale(
            value: _draftMood,
            onChanged: (m) {
              if (_haptics) Haptics.selection();
              setState(() {
                _draftMood = m;
                _tapped = null;
              });
            },
          ),
          const SizedBox(height: 16),
          Text(
            'Energy',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: secondary,
            ),
          ),
          const SizedBox(height: 6),
          SizedBox(
            width: double.infinity,
            child: GlassSegmentedControl<int>(
              groupValue: _energy,
              onValueChanged: (v) => setState(() => _energy = v ?? 2),
              children: const {
                1: Text('Low'),
                2: Text('Moderate'),
                3: Text('High'),
              },
            ),
          ),
          const SizedBox(height: 12),
          CupertinoTextField(
            controller: _note,
            placeholder: 'Anything on your mind? (optional)',
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
          ),
          const SizedBox(height: 14),
          _primaryButton('Save check-in', _draftMood == null ? null : _checkIn),
        ],
      ),
    );
  }

  Widget _checkedInCard(BuildContext context, DayLog today) {
    final secondary = CupertinoColors.secondaryLabel.resolveFrom(context);
    final mood = (today.mood ?? 3).clamp(1, 5);
    const energy = ['Low energy', 'Moderate energy', 'High energy'];
    final color = moodColors[mood - 1];
    return AppCard(
      padding: const EdgeInsets.fromLTRB(16, 12, 6, 12),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: color.withValues(alpha: 0.15),
            ),
            child: Icon(CupertinoIcons.checkmark, size: 18, color: color),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Checked in · ${moodWords[mood - 1]}',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: CupertinoColors.label.resolveFrom(context),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  [
                    energy[((today.energy ?? 2) - 1).clamp(0, 2)],
                    if (today.note.isNotEmpty) '“${today.note}”',
                  ].join(' · '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 14, color: secondary),
                ),
              ],
            ),
          ),
          CupertinoButton(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            onPressed: () => setState(() {
              _editing = true;
              _draftMood = today.mood;
              _energy = today.energy ?? 2;
              _note.text = today.note;
            }),
            child: const Text('Edit'),
          ),
        ],
      ),
    );
  }

  // ── Cifrele zilei ──────────────────────────────────────────────

  Widget _metrics(BuildContext context, DayLog today) {
    final s = widget.settings.value;
    double part(int a, int b) => b == 0 ? 0 : a / b;
    return Row(
      children: [
        Expanded(
          child: MetricTile(
            label: 'Tasks',
            value: '${today.tasksDone}/${today.tasksTotal}',
            progress: part(today.tasksDone, today.tasksTotal),
            color: HealthColors.crimson.resolveFrom(context),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: MetricTile(
            label: 'Meals',
            value: '${today.mealsEaten}/${today.mealsPlanned}',
            progress: part(today.mealsEaten, today.mealsPlanned),
            color: HealthColors.teal.resolveFrom(context),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: MetricTile(
            label: 'Protein',
            value: '${today.proteinEaten}',
            unit: ' / ${s.proteinGoal} g',
            progress: part(today.proteinEaten, s.proteinGoal),
            color: HealthColors.medicalBlue.resolveFrom(context),
          ),
        ),
      ],
    );
  }

  // ── Ziua pe arc ────────────────────────────────────────────────

  List<_Entry> _entries(BuildContext context) {
    final now = journey.now;
    final diet = widget.settings.value.diet;
    final out = <_Entry>[
      for (final (slot, meal, recipe) in widget.plan.menuOn(now))
        _Entry(
          at: DateTime(now.year, now.month, now.day, diet.hourOf(slot)),
          title: recipe.name,
          subtitle:
              '${diet.labelOf(slot)} · ${meal.kcalOf(recipe)} kcal · '
              '${meal.proteinOf(recipe)} g protein',
          done: meal.eaten,
          color: RecipeMark.tint(slot),
          onToggle: () {
            if (_haptics) Haptics.light();
            widget.plan.toggleEaten(now, slot);
          },
        ),
      for (final t in <Task>[
        ...widget.tasks.pending,
        ...widget.tasks.completed,
      ].where((t) => sameDay(t.dueAt, now)))
        _Entry(
          at: t.dueAt,
          title: t.title,
          subtitle: t.category.label,
          done: t.done,
          color: t.category.color.resolveFrom(context),
          onToggle: () {
            if (_haptics) Haptics.light();
            widget.tasks.toggleDone(t);
          },
        ),
    ]..sort((a, b) => a.at.compareTo(b.at));
    return out;
  }

  /// Adaugă o sarcină direct din cardul zilei.
  Future<void> _addTask() async {
    if (_haptics) Haptics.light();
    final result = await showTaskEditor(context);
    if (result case EditorSaved(task: final saved)) {
      await widget.tasks.add(saved);
    }
  }

  Widget _dayCard(BuildContext context) {
    final entries = _entries(context);
    final secondary = CupertinoColors.secondaryLabel.resolveFrom(context);
    final done = entries.where((e) => e.done).length;
    return AppCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                'Your day',
                style: TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w700,
                  color: CupertinoColors.label.resolveFrom(context),
                ),
              ),
              const Spacer(),
              if (entries.isNotEmpty)
                Text(
                  '$done of ${entries.length} done',
                  style: TextStyle(fontSize: 13, color: secondary),
                ),
              CupertinoButton(
                padding: const EdgeInsets.only(left: 10),
                minimumSize: const Size(32, 32),
                onPressed: _addTask,
                child: Icon(
                  CupertinoIcons.plus_circle_fill,
                  size: 26,
                  semanticLabel: 'Add a task',
                  color: HealthColors.crimson.resolveFrom(context),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          DayArc(
            now: journey.now,
            accent: HealthColors.crimson.resolveFrom(context),
            events: [
              for (final e in entries)
                ArcEvent(at: e.at, done: e.done, color: e.color),
            ],
          ),
          const SizedBox(height: 4),
          if (entries.isEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(0, 8, 0, 8),
              child: Column(
                children: [
                  Text(
                    'Nothing scheduled for today yet.',
                    style: TextStyle(fontSize: 15, color: secondary),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      CupertinoButton.tinted(
                        sizeStyle: CupertinoButtonSize.small,
                        onPressed: _planWeek,
                        child: const Text('Plan my week'),
                      ),
                      const SizedBox(width: 10),
                      CupertinoButton(
                        sizeStyle: CupertinoButtonSize.small,
                        onPressed: () => widget.onGo(AppTab.tasks),
                        child: const Text('Add a task'),
                      ),
                    ],
                  ),
                ],
              ),
            )
          else
            for (final e in entries) _TimelineRow(entry: e, now: journey.now),
        ],
      ),
    );
  }

  // ── Consecvență, recenzie, observații, respirație ─────────────

  Widget _consistencyCard(BuildContext context) {
    final streak = journey.streak;
    final best = journey.bestStreak;
    final secondary = CupertinoColors.secondaryLabel.resolveFrom(context);
    final days = [
      for (var k = 6; k >= 0; k--) addDays(dayStart(journey.now), -k),
    ];
    final logs = [for (final d in days) journey.logs[dayKey(d)]];
    final active = logs.where((l) => l?.active ?? false).length;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Consistency',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: secondary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '$active of 7 days active',
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.4,
              color: CupertinoColors.label.resolveFrom(context),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            streak == 0
                ? 'Check in or finish one task to start a streak.'
                : 'Current streak: ${AppFormat.count(streak, 'day', 'days')}'
                      ' · best: $best',
            style: TextStyle(fontSize: 14, color: secondary),
          ),
          const SizedBox(height: 14),
          DayBars(
            scores: [
              for (final l in logs)
                l == null || !l.active ? 0 : (l.score < 0.15 ? 0.15 : l.score),
            ],
            labels: [for (final d in days) weekdayShort[d.weekday - 1][0]],
            color: HealthColors.teal.resolveFrom(context),
            height: 56,
          ),
        ],
      ),
    );
  }

  Widget _reviewBanner() {
    return AppCard(
      onTap: _openReview,
      gradient: HealthColors.navyGradient,
      child: const Row(
        children: [
          Icon(
            CupertinoIcons.chart_bar_square,
            color: CupertinoColors.white,
            size: 30,
          ),
          SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Your weekly review is ready',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: CupertinoColors.white,
                  ),
                ),
                SizedBox(height: 2),
                Text(
                  'What worked, what to adjust, next week’s focus.',
                  style: TextStyle(fontSize: 14, color: Color(0xCCFFFFFF)),
                ),
              ],
            ),
          ),
          Icon(CupertinoIcons.chevron_right, color: Color(0xCCFFFFFF)),
        ],
      ),
    );
  }

  Widget _insightCard(BuildContext context, String insight) {
    final blue = HealthColors.medicalBlue.resolveFrom(context);
    return AppCard(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: blue.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(CupertinoIcons.graph_square, size: 20, color: blue),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'PATTERN THIS WEEK',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1,
                    color: CupertinoColors.secondaryLabel.resolveFrom(context),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  insight,
                  style: TextStyle(
                    fontSize: 15,
                    height: 1.35,
                    color: CupertinoColors.label.resolveFrom(context),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _resetCard(BuildContext context) {
    return AppCard(
      onTap: _breathe,
      child: Row(
        children: [
          const IgnorePointer(
            child: PresenceOrb(mood: AvatarMood.sleepy, size: 52),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'One-minute reset',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                    color: CupertinoColors.label.resolveFrom(context),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Guided breathing to bring stress down.',
                  style: TextStyle(
                    fontSize: 14,
                    color: CupertinoColors.secondaryLabel.resolveFrom(context),
                  ),
                ),
              ],
            ),
          ),
          Icon(
            CupertinoIcons.chevron_right,
            size: 17,
            color: CupertinoColors.tertiaryLabel.resolveFrom(context),
          ),
        ],
      ),
    );
  }
}

/// Un element din linia zilei (masă sau sarcină).
class _Entry {
  const _Entry({
    required this.at,
    required this.title,
    required this.subtitle,
    required this.done,
    required this.color,
    required this.onToggle,
  });

  final DateTime at;
  final String title;
  final String subtitle;
  final bool done;
  final Color color;
  final VoidCallback onToggle;
}

class _TimelineRow extends StatelessWidget {
  const _TimelineRow({required this.entry, required this.now});

  final _Entry entry;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final e = entry;
    final secondary = CupertinoColors.secondaryLabel.resolveFrom(context);
    final label = CupertinoColors.label.resolveFrom(context);
    final late = !e.done && e.at.isBefore(now);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: e.onToggle,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            SizedBox(
              width: 48,
              child: Text(
                AppFormat.time(e.at),
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: late
                      ? CupertinoColors.systemOrange.resolveFrom(context)
                      : secondary,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
            Container(
              width: 3,
              height: 34,
              decoration: BoxDecoration(
                color: e.color.withValues(alpha: e.done ? 0.35 : 1),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AnimatedDefaultTextStyle(
                    duration: const Duration(milliseconds: 250),
                    style: CupertinoTheme.of(context).textTheme.textStyle
                        .copyWith(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: e.done ? secondary : label,
                          decoration: e.done
                              ? TextDecoration.lineThrough
                              : TextDecoration.none,
                        ),
                    child: Text(
                      e.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  Text(
                    e.subtitle,
                    style: TextStyle(fontSize: 13, color: secondary),
                  ),
                ],
              ),
            ),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 220),
              transitionBuilder: (c, a) => ScaleTransition(scale: a, child: c),
              child: Icon(
                e.done
                    ? CupertinoIcons.checkmark_circle_fill
                    : CupertinoIcons.circle,
                key: ValueKey(e.done),
                size: 25,
                color: e.done
                    ? e.color
                    : CupertinoColors.tertiaryLabel.resolveFrom(context),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Scala dispoziției: cinci trepte, de la „Rough” la „Great”. Treapta aleasă
/// se umple cu culoarea ei; celelalte rămân neutre.
class _MoodScale extends StatelessWidget {
  const _MoodScale({required this.value, required this.onChanged});

  final int? value;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final fill = CupertinoColors.tertiarySystemFill.resolveFrom(context);
    final secondary = CupertinoColors.secondaryLabel.resolveFrom(context);
    return Row(
      children: [
        for (var m = 1; m <= 5; m++) ...[
          if (m > 1) const SizedBox(width: 6),
          Expanded(
            child: Semantics(
              button: true,
              selected: value == m,
              label: 'Mood ${moodWords[m - 1]}',
              excludeSemantics: true,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => onChanged(m),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 240),
                  curve: Curves.easeOutCubic,
                  height: 58,
                  decoration: BoxDecoration(
                    color: value == m ? moodColors[m - 1] : fill,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      // Bara de „intensitate”: crește de la stânga la dreapta.
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          for (var k = 1; k <= 5; k++)
                            Container(
                              width: 3,
                              height: 4.0 + k * 2,
                              margin: const EdgeInsets.symmetric(horizontal: 1),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(1.5),
                                color: k <= m
                                    ? (value == m
                                          ? CupertinoColors.white
                                          : moodColors[m - 1])
                                    : (value == m
                                          ? const Color(0x55FFFFFF)
                                          : secondary.withValues(alpha: 0.25)),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        moodWords[m - 1],
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: value == m ? CupertinoColors.white : secondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}
