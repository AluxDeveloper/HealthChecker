import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';

import '../companion/brain.dart';
import '../companion/orb.dart';
import '../data/recipes.dart';
import '../models/day.dart';
import '../models/diet.dart';
import '../models/meal_plan.dart';
import '../models/nutrition.dart';
import '../services/diet_planner.dart';
import '../services/journey_store.dart';
import '../services/plan_store.dart';
import '../services/settings_store.dart';
import '../services/shopping_list.dart';
import '../theme/health.dart';
import '../widgets/flair.dart';
import '../widgets/heartbeat.dart';
import '../widgets/sheets.dart';
import 'diet_setup_screen.dart';
import 'meal_sheets.dart';
import 'my_kitchen_screen.dart';
import 'pantry_screen.dart';
import '../services/haptics.dart';

/// Planul de mese: calendarul săptămânii, ziua în detaliu și lista de
/// cumpărături generată din plan.
class MealsScreen extends StatefulWidget {
  const MealsScreen({
    super.key,
    required this.plan,
    required this.settings,
    required this.journey,
  });

  final PlanStore plan;
  final SettingsStore settings;
  final JourneyStore journey;

  @override
  State<MealsScreen> createState() => _MealsScreenState();
}

class _MealsScreenState extends State<MealsScreen> {
  int _view = 0; // 0 săptămâna, 1 ziua, 2 cumpărături
  int _dayOffset = 0;
  final _custom = TextEditingController();

  PlanStore get plan => widget.plan;
  bool get _haptics => widget.settings.value.haptics;
  DateTime get _today => dayStart(widget.journey.now);
  DateTime get _day => addDays(_today, _dayOffset);

  @override
  void dispose() {
    _custom.dispose();
    super.dispose();
  }

  void _tick() {
    if (_haptics) Haptics.selection();
  }

  Future<void> _setup() async {
    final result = await openDietSetup(
      context,
      settings: widget.settings,
      plan: plan,
    );
    if (!mounted || result == null) return;
    if (result == DietSetupResult.generated) {
      setState(() {
        _view = 0;
        _dayOffset = 0;
      });
      showToast(context, 'Your 7-day plan is ready. Shopping list updated.');
    } else {
      showToast(context, 'Saved. Portions follow your new targets.');
    }
  }

  Future<void> _menu() async {
    final action = await showCupertinoModalPopup<String>(
      context: context,
      builder: (context) => CupertinoActionSheet(
        actions: [
          CupertinoActionSheetAction(
            onPressed: () => Navigator.pop(context, 'setup'),
            child: const Text('Plan preferences'),
          ),
          if (plan.plannedMeals() > 0)
            CupertinoActionSheetAction(
              onPressed: () => Navigator.pop(context, 'refit'),
              child: const Text('Recalculate portions'),
            ),
          CupertinoActionSheetAction(
            onPressed: () => Navigator.pop(context, 'mine'),
            child: const Text('My recipes & products'),
          ),
          CupertinoActionSheetAction(
            onPressed: () => Navigator.pop(context, 'pantry'),
            child: const Text('Pantry'),
          ),
          if (plan.plannedMeals() > 0)
            CupertinoActionSheetAction(
              isDestructiveAction: true,
              onPressed: () => Navigator.pop(context, 'clear'),
              child: const Text('Clear the next 7 days'),
            ),
        ],
        cancelButton: CupertinoActionSheetAction(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
      ),
    );
    if (!mounted) return;
    switch (action) {
      case 'setup':
        await _setup();
      case 'refit':
        final n = await plan.refitPortions(widget.settings.value);
        if (mounted) {
          showToast(
            context,
            n == 0
                ? 'All portions already fit your targets.'
                : 'Updated $n ${n == 1 ? 'portion' : 'portions'}.',
          );
        }
      case 'mine':
        await openMyKitchen(context, plan: plan);
      case 'pantry':
        _openPantry();
      case 'clear':
        await _clear();
    }
  }

  Future<void> _clear() async {
    final ok = await showCupertinoDialog<bool>(
      context: context,
      builder: (context) => CupertinoAlertDialog(
        title: const Text('Clear the next 7 days?'),
        content: const Text('Meals you already ate are kept.'),
        actions: [
          CupertinoDialogAction(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          CupertinoDialogAction(
            isDestructiveAction: true,
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Clear'),
          ),
        ],
      ),
    );
    if (ok ?? false) await plan.clearUpcoming();
  }

  void _options(DateTime day, MealSlot slot) {
    _tick();
    showMealOptions(
      context,
      plan: plan,
      settings: widget.settings,
      day: day,
      slot: slot,
      today: _today,
    );
  }

  void _detail(DateTime day, MealSlot slot) {
    _tick();
    showRecipeDetail(
      context,
      plan: plan,
      settings: widget.settings,
      day: day,
      slot: slot,
      today: _today,
    );
  }

  Future<void> _copyList(ShoppingList list) async {
    await Clipboard.setData(
      ClipboardData(
        text: list.toText(
          bought: plan.bought,
          extra: plan.custom,
          includeSpices: widget.settings.value.diet.includeSpices,
        ),
      ),
    );
    if (mounted) showToast(context, 'Shopping list copied. Paste it anywhere.');
  }

  void _openPantry() {
    Navigator.of(
      context,
    ).push(CupertinoPageRoute<void>(builder: (_) => PantryScreen(plan: plan)));
  }

  /// Mesele afișate într-o zi: cele din structura aleasă plus cele puse
  /// în plan de mână, în ordinea zilei.
  List<MealSlot> _slotsFor(DateTime day) {
    final planned = plan.mealsOn(day).keys.toSet();
    final wanted = widget.settings.value.diet.structure.slots.toSet();
    return [
      for (final s in MealSlot.values)
        if (planned.contains(s) || wanted.contains(s)) s,
    ];
  }

  /// Țintele pentru mesele din ziua respectivă.
  DayTargets _targetsFor(DateTime day) {
    final s = widget.settings.value;
    final share = _slotsFor(day)
        .fold(0.0, (a, slot) => a + DietPlanner.shareOf(slot, s.diet));
    return PlanStore.targetsOf(s).scaled(share.clamp(0.0, 1.0));
  }

  @override
  Widget build(BuildContext context) {
    final bg = CupertinoColors.systemGroupedBackground.resolveFrom(context);
    return CupertinoPageScaffold(
      backgroundColor: bg,
      child: ListenableBuilder(
        listenable: Listenable.merge([plan, widget.settings]),
        builder: (context, _) {
          final list = plan.shoppingList();
          final count =
              list.toBuy.length + plan.custom.where((c) => !c.done).length;
          return CustomScrollView(
            slivers: [
              CupertinoSliverNavigationBar(
                largeTitle: const Text('Meals'),
                backgroundColor: bg.withValues(alpha: 0.85),
                border: null,
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_view == 2 && !list.isEmpty)
                      CupertinoButton(
                        padding: EdgeInsets.zero,
                        minimumSize: const Size(36, 36),
                        onPressed: () => _copyList(list),
                        child: const Icon(
                          CupertinoIcons.doc_on_clipboard,
                          semanticLabel: 'Copy list',
                        ),
                      ),
                    CupertinoButton(
                      padding: const EdgeInsets.only(left: 8),
                      minimumSize: const Size(36, 36),
                      onPressed: _menu,
                      child: const Icon(
                        CupertinoIcons.ellipsis_circle,
                        semanticLabel: 'More',
                      ),
                    ),
                  ],
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
                sliver: SliverToBoxAdapter(
                  child: CupertinoSlidingSegmentedControl<int>(
                    groupValue: _view,
                    onValueChanged: (v) {
                      _tick();
                      setState(() => _view = v ?? 0);
                    },
                    children: {
                      0: const Padding(
                        padding: EdgeInsets.symmetric(vertical: 6),
                        child: Text('Week'),
                      ),
                      1: const Padding(
                        padding: EdgeInsets.symmetric(vertical: 6),
                        child: Text('Day'),
                      ),
                      2: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Text(
                          count == 0 ? 'Shopping' : 'Shopping ($count)',
                        ),
                      ),
                    },
                  ),
                ),
              ),
              ...switch (_view) {
                0 => _weekSlivers(context),
                1 => _daySlivers(context),
                _ => _shopSlivers(context, list),
              },
              const SliverToBoxAdapter(child: SizedBox(height: 40)),
            ],
          );
        },
      ),
    );
  }

  // ── Țintele și butonul de generare ───────────────────────────

  Widget _targetsCard(BuildContext context, {required bool hasPlan}) {
    final s = widget.settings.value;
    final secondary = CupertinoColors.secondaryLabel.resolveFrom(context);
    final d = s.diet;
    final plan = [
      if (d.fasting) '${d.window.label} fasting',
      d.structure.label,
    ].join(' · ');
    return AppCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 8, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'YOUR DAILY TARGET',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.6,
                        color: secondary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${thousands(s.calories)} kcal · '
                      '${NutritionModel.proteinRange(s.proteinGoal)} protein',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: CupertinoColors.label.resolveFrom(context),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      plan,
                      style: TextStyle(fontSize: 13.5, color: secondary),
                    ),
                  ],
                ),
              ),
              CupertinoButton(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                onPressed: _setup,
                child: const Text('Edit'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: SizedBox(
              width: double.infinity,
              child: hasPlan
                  ? CupertinoButton.tinted(
                      borderRadius: BorderRadius.circular(12),
                      onPressed: _setup,
                      child: const Text('Generate a new plan'),
                    )
                  : CupertinoButton.filled(
                      borderRadius: BorderRadius.circular(12),
                      onPressed: _setup,
                      child: const Text(
                        'Generate diet plan',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
            ),
          ),
        ],
      ),
    );
  }

  // ── Săptămâna (calendarul) ───────────────────────────────────

  List<Widget> _weekSlivers(BuildContext context) {
    final hasPlan = plan.plannedMeals() > 0;
    final secondary = CupertinoColors.secondaryLabel.resolveFrom(context);
    return [
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
        sliver: SliverToBoxAdapter(
          child: _targetsCard(context, hasPlan: hasPlan),
        ),
      ),
      if (!hasPlan)
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(36, 30, 36, 0),
            child: Column(
              children: [
                const PresenceOrb(mood: AvatarMood.thinking, size: 96),
                const SizedBox(height: 14),
                Text(
                  'Set your preferences once and get a full week of meals, '
                  'with exact portions and one shopping list.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 16, height: 1.4, color: secondary),
                ),
              ],
            ),
          ),
        )
      else ...[
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 2),
            child: Text(
              'Tap any meal to choose another option.',
              style: TextStyle(fontSize: 13, color: secondary),
            ),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
          sliver: SliverList.separated(
            itemCount: 7,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (context, i) => FadeSlideIn(
              index: i,
              child: _weekDay(context, addDays(_today, i), i),
            ),
          ),
        ),
      ],
    ];
  }

  Widget _weekDay(BuildContext context, DateTime day, int offset) {
    final s = widget.settings.value;
    final meals = plan.mealsOn(day);
    final menu = plan.menuOn(day);
    final totals = DayTotals.of(menu);
    final targets = _targetsFor(day);
    final secondary = CupertinoColors.secondaryLabel.resolveFrom(context);
    final label = CupertinoColors.label.resolveFrom(context);
    final onTarget =
        menu.isNotEmpty &&
        totals.kcalOnTarget(targets) &&
        totals.proteinOnTarget(targets);
    final name = switch (offset) {
      0 => 'Today',
      1 => 'Tomorrow',
      _ => weekdayNames[day.weekday - 1],
    };
    return AppCard(
      padding: const EdgeInsets.fromLTRB(14, 12, 6, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          GestureDetector(
            onTap: () {
              _tick();
              setState(() {
                _dayOffset = offset;
                _view = 1;
              });
            },
            behavior: HitTestBehavior.opaque,
            child: Padding(
              padding: const EdgeInsets.only(right: 8, bottom: 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Text(
                    name,
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: label,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    '${day.day} ${_month(day)}',
                    style: TextStyle(fontSize: 13.5, color: secondary),
                  ),
                  const Spacer(),
                  if (menu.isNotEmpty) ...[
                    Text(
                      '${thousands(totals.kcal)} kcal · ${totals.protein} g',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: onTarget
                            ? HealthColors.teal.resolveFrom(context)
                            : secondary,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    if (onTarget) ...[
                      const SizedBox(width: 4),
                      Icon(
                        CupertinoIcons.checkmark_seal_fill,
                        size: 14,
                        color: HealthColors.teal.resolveFrom(context),
                        semanticLabel: 'On target',
                      ),
                    ],
                  ],
                ],
              ),
            ),
          ),
          for (final slot in _slotsFor(day))
            _WeekRow(
              label: s.diet.labelOf(slot),
              meal: meals[slot],
              recipe: meals[slot] == null
                  ? null
                  : Recipes.byId[meals[slot]!.recipeId],
              onTap: () => _options(day, slot),
            ),
        ],
      ),
    );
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

  String _month(DateTime d) => _months[d.month - 1];

  // ── Ziua ─────────────────────────────────────────────────────

  List<Widget> _daySlivers(BuildContext context) {
    final s = widget.settings.value;
    final meals = plan.mealsOn(_day);
    final menu = plan.menuOn(_day);
    final totals = DayTotals.of(menu);
    final eaten = DayTotals.of(menu.where((m) => m.$2.eaten));
    final targets = _targetsFor(_day);
    final secondary = CupertinoColors.secondaryLabel.resolveFrom(context);
    final label = CupertinoColors.label.resolveFrom(context);
    final onTarget =
        menu.isNotEmpty &&
        totals.kcalOnTarget(targets) &&
        totals.proteinOnTarget(targets);

    return [
      SliverToBoxAdapter(
        child: SizedBox(
          height: 84,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            itemCount: 7,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (context, i) {
              final d = addDays(_today, i);
              return _DayChip(
                day: d,
                today: i == 0,
                selected: i == _dayOffset,
                meals: plan.mealsOn(d).length,
                onTap: () {
                  _tick();
                  setState(() => _dayOffset = i);
                },
              );
            },
          ),
        ),
      ),
      SliverPadding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        sliver: SliverToBoxAdapter(
          child: AppCard(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text(
                      thousands(totals.kcal),
                      style: TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.w800,
                        color: label,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    Text(
                      ' / ${thousands(targets.kcal)} kcal',
                      style: TextStyle(fontSize: 15, color: secondary),
                    ),
                    const Spacer(),
                    if (menu.isNotEmpty)
                      Tag(
                        onTarget ? 'On target' : 'Off target',
                        color: onTarget
                            ? HealthColors.teal.resolveFrom(context)
                            : CupertinoColors.systemOrange.resolveFrom(context),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                ProgressLine(
                  progress: targets.kcal == 0 ? 0 : totals.kcal / targets.kcal,
                  color: HealthColors.crimson.resolveFrom(context),
                  height: 6,
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Text(
                      '${totals.protein} g protein',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: label,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      'goal ${targets.proteinMin}–${targets.proteinMax} g',
                      style: TextStyle(fontSize: 13.5, color: secondary),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                ProgressLine(
                  progress: targets.proteinMin == 0
                      ? 0
                      : totals.protein / targets.proteinMin,
                  color: HealthColors.medicalBlue.resolveFrom(context),
                  height: 6,
                ),
                if (eaten.kcal > 0) ...[
                  const SizedBox(height: 10),
                  Text(
                    'Eaten so far: ${thousands(eaten.kcal)} kcal · '
                    '${eaten.protein} g protein',
                    style: TextStyle(fontSize: 13, color: secondary),
                  ),
                ],
                if (s.diet.structure.coverage < 0.99) ...[
                  const SizedBox(height: 10),
                  Text(
                    'Your plan covers ${(s.diet.structure.coverage * 100).round()}% '
                    'of your day. The rest is up to you.',
                    style: TextStyle(fontSize: 13, color: secondary),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
        sliver: SliverList.list(
          children: [
            for (final slot in _slotsFor(_day))
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 280),
                  child: switch ((
                    meals[slot],
                    Recipes.byId[meals[slot]?.recipeId],
                  )) {
                    (final PlannedMeal m, final Recipe r) => _MealCard(
                      key: ValueKey('${r.id}-${slot.name}-$_dayOffset'),
                      label: s.diet.labelOf(slot),
                      hour: s.diet.hourOf(slot),
                      meal: m,
                      recipe: r,
                      onOpen: () => _detail(_day, slot),
                      onSwap: () => _options(_day, slot),
                      onEaten: () {
                        if (_haptics) Haptics.light();
                        plan.toggleEaten(_day, slot);
                      },
                    ),
                    _ => _EmptySlot(
                      key: ValueKey('empty-${slot.name}-$_dayOffset'),
                      label: s.diet.labelOf(slot),
                      onTap: () => _options(_day, slot),
                    ),
                  },
                ),
              ),
          ],
        ),
      ),
      if (plan.plannedMeals() == 0)
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
          sliver: SliverToBoxAdapter(
            child: CupertinoButton.filled(
              borderRadius: BorderRadius.circular(14),
              onPressed: _setup,
              child: const Text('Generate diet plan'),
            ),
          ),
        ),
    ];
  }

  // ── Lista de cumpărături ──────────────────────────────────────

  List<Widget> _shopSlivers(BuildContext context, ShoppingList list) {
    final secondary = CupertinoColors.secondaryLabel.resolveFrom(context);
    final showSpices =
        widget.settings.value.diet.includeSpices && list.spices.isNotEmpty;
    if (list.isEmpty && plan.custom.isEmpty) {
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(36, 10, 36, 60),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const PresenceOrb(mood: AvatarMood.thinking, size: 110),
                const SizedBox(height: 16),
                Text(
                  list.atHome.isNotEmpty
                      ? 'You already have everything at home.'
                      : 'Generate a meal plan and your shopping list builds '
                            'itself.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 17,
                    height: 1.35,
                    color: secondary,
                  ),
                ),
                const SizedBox(height: 16),
                if (plan.plannedMeals() == 0)
                  CupertinoButton.tinted(
                    onPressed: _setup,
                    child: const Text('Generate diet plan'),
                  ),
                const SizedBox(height: 12),
                _customField(context),
              ],
            ),
          ),
        ),
      ];
    }

    final lines = list.toBuy;
    final done =
        lines.where((l) => plan.bought.contains(l.key)).length +
        plan.custom.where((c) => c.done).length;
    final total = lines.length + plan.custom.length;
    var index = 0;

    return [
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
        sliver: SliverToBoxAdapter(
          child: AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '$total items · ${list.mealCount} meals',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: CupertinoColors.label.resolveFrom(context),
                        ),
                      ),
                    ),
                    CupertinoSlidingSegmentedControl<int>(
                      groupValue: plan.shoppingDays,
                      onValueChanged: (v) {
                        _tick();
                        plan.setShoppingDays(v ?? 7);
                      },
                      children: const {3: Text('3 days'), 7: Text('7 days')},
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                ProgressLine(
                  progress: total == 0 ? 0 : done / total,
                  color: HealthColors.teal.resolveFrom(context),
                  height: 6,
                ),
                const SizedBox(height: 6),
                Text(
                  list.atHome.isEmpty
                      ? '$done of $total in the cart'
                      : '$done of $total in the cart · '
                            '${list.atHome.length} already at home',
                  style: TextStyle(fontSize: 13, color: secondary),
                ),
                const SizedBox(height: 4),
                Text(
                  'Quantities match your portions. Tap the house if you '
                  'already have something.',
                  style: TextStyle(fontSize: 12.5, color: secondary),
                ),
              ],
            ),
          ),
        ),
      ),
      for (final section in list.sections) ...[
        SliverToBoxAdapter(
          child: SectionLabel(
            section.aisle.label,
            trailing: Text(
              '${section.lines.length}',
              style: TextStyle(fontSize: 13, color: secondary),
            ),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          sliver: SliverToBoxAdapter(
            child: FadeSlideIn(
              index: index++,
              child: AppCard(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Column(
                  children: [
                    for (final line in section.lines)
                      _ShopRow(
                        line: line,
                        bought: plan.bought.contains(line.key),
                        onToggle: () {
                          if (_haptics) Haptics.light();
                          plan.toggleBought(line.key);
                        },
                        onHave: () {
                          if (_haptics) Haptics.medium();
                          plan.markAtHome(line);
                          showToast(
                            context,
                            '${line.name} moved to your pantry.',
                          );
                        },
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
      if (showSpices) ...[
        SliverToBoxAdapter(
          child: SectionLabel(
            'Spices · optional',
            trailing: CupertinoButton(
              padding: EdgeInsets.zero,
              minimumSize: const Size(30, 24),
              onPressed: () {
                widget.settings.update(
                  (s) =>
                      s.copyWith(diet: s.diet.copyWith(includeSpices: false)),
                );
                showToast(context, 'Spices hidden. Turn them on in Settings.');
              },
              child: const Text('Hide', style: TextStyle(fontSize: 14)),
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
                  for (final sp in list.spices)
                    _SpiceRow(
                      spice: sp,
                      bought: plan.bought.contains(sp.key),
                      onToggle: () {
                        if (_haptics) Haptics.light();
                        plan.toggleBought(sp.key);
                      },
                    ),
                ],
              ),
            ),
          ),
        ),
      ],
      const SliverToBoxAdapter(child: SectionLabel('Other')),
      SliverPadding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        sliver: SliverToBoxAdapter(
          child: AppCard(
            padding: const EdgeInsets.fromLTRB(4, 4, 4, 8),
            child: Column(
              children: [
                for (final c in plan.custom)
                  _CustomRow(
                    item: c,
                    onToggle: () {
                      if (_haptics) Haptics.light();
                      plan.toggleCustom(c.id);
                    },
                    onRemove: () => plan.removeCustom(c.id),
                  ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(10, 6, 10, 0),
                  child: _customField(context),
                ),
              ],
            ),
          ),
        ),
      ),
      if (list.atHome.isNotEmpty) ...[
        const SliverToBoxAdapter(child: SectionLabel('Already at home')),
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          sliver: SliverToBoxAdapter(
            child: AppCard(
              padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 16),
              child: Column(
                children: [
                  for (final l in list.atHome)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Row(
                        children: [
                          Icon(
                            CupertinoIcons.house_fill,
                            size: 16,
                            color: HealthColors.teal.resolveFrom(context),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              l.name,
                              style: TextStyle(
                                fontSize: 15,
                                color: CupertinoColors.label.resolveFrom(
                                  context,
                                ),
                              ),
                            ),
                          ),
                          Text(
                            l.always
                                ? 'always'
                                : formatAmount(l.needed, l.unit),
                            style: TextStyle(fontSize: 14, color: secondary),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ],
      if (done > 0)
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
          sliver: SliverToBoxAdapter(
            child: CupertinoButton(
              color: HealthColors.teal.resolveFrom(context),
              borderRadius: BorderRadius.circular(14),
              onPressed: () async {
                if (_haptics) Haptics.heavy();
                await plan.moveBoughtToPantry();
                if (context.mounted) {
                  showToast(context, 'Groceries put away in your pantry.');
                }
              },
              child: const Text(
                'Done shopping · put it in the pantry',
                style: TextStyle(
                  color: CupertinoColors.white,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ),
    ];
  }

  Widget _customField(BuildContext context) {
    return CupertinoTextField(
      controller: _custom,
      placeholder: 'Add something else (e.g. toothpaste)',
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      textInputAction: TextInputAction.done,
      textCapitalization: TextCapitalization.sentences,
      suffix: CupertinoButton(
        padding: const EdgeInsets.symmetric(horizontal: 10),
        minimumSize: const Size(30, 30),
        onPressed: _addCustom,
        child: const Icon(
          CupertinoIcons.plus_circle_fill,
          semanticLabel: 'Add',
        ),
      ),
      onSubmitted: (_) => _addCustom(),
    );
  }

  void _addCustom() {
    if (_custom.text.trim().isEmpty) return;
    _tick();
    plan.addCustom(_custom.text);
    _custom.clear();
  }
}

/// Un rând din calendarul săptămânii: masa, rețeta și caloriile.
class _WeekRow extends StatelessWidget {
  const _WeekRow({
    required this.label,
    required this.meal,
    required this.recipe,
    required this.onTap,
  });

  final String label;
  final PlannedMeal? meal;
  final Recipe? recipe;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final secondary = CupertinoColors.secondaryLabel.resolveFrom(context);
    final m = meal;
    final r = recipe;
    final eaten = m?.eaten ?? false;
    return Semantics(
      button: true,
      label: r == null ? 'Add $label' : '$label: ${r.name}',
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 7),
          child: Row(
            children: [
              SizedBox(
                width: 92,
                child: Text(
                  label,
                  style: TextStyle(fontSize: 13, color: secondary),
                ),
              ),
              Expanded(
                child: m == null || r == null
                    ? Text(
                        'Choose…',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: HealthColors.crimson.resolveFrom(context),
                        ),
                      )
                    : Row(
                        children: [
                          if (eaten) ...[
                            Icon(
                              CupertinoIcons.checkmark_circle_fill,
                              size: 15,
                              color: HealthColors.teal.resolveFrom(context),
                            ),
                            const SizedBox(width: 5),
                          ],
                          Expanded(
                            child: Text(
                              r.name,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w500,
                                color: eaten
                                    ? secondary
                                    : CupertinoColors.label.resolveFrom(
                                        context,
                                      ),
                              ),
                            ),
                          ),
                        ],
                      ),
              ),
              if (m != null && r != null)
                Text(
                  '${m.kcalOf(r)}',
                  style: TextStyle(
                    fontSize: 13,
                    color: secondary,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              Padding(
                padding: const EdgeInsets.only(left: 4, right: 4),
                child: Icon(
                  CupertinoIcons.chevron_right,
                  size: 14,
                  color: CupertinoColors.tertiaryLabel.resolveFrom(context),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptySlot extends StatelessWidget {
  const _EmptySlot({super.key, required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final secondary = CupertinoColors.secondaryLabel.resolveFrom(context);
    return Semantics(
      button: true,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          height: 62,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: CupertinoColors.separator.resolveFrom(context),
              width: 1.2,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(CupertinoIcons.plus, size: 18, color: secondary),
              const SizedBox(width: 6),
              Text(
                'Add ${label.toLowerCase()}',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: secondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// O masă din ziua aleasă: rețeta, porția și cifrele ei.
class _MealCard extends StatelessWidget {
  const _MealCard({
    super.key,
    required this.label,
    required this.hour,
    required this.meal,
    required this.recipe,
    required this.onOpen,
    required this.onSwap,
    required this.onEaten,
  });

  final String label;
  final int hour;
  final PlannedMeal meal;
  final Recipe recipe;
  final VoidCallback onOpen;
  final VoidCallback onSwap;
  final VoidCallback onEaten;

  @override
  Widget build(BuildContext context) {
    final secondary = CupertinoColors.secondaryLabel.resolveFrom(context);
    final teal = HealthColors.teal.resolveFrom(context);
    return AppCard(
      onTap: onOpen,
      padding: const EdgeInsets.fromLTRB(14, 12, 6, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${label.toUpperCase()} · ${hour.toString().padLeft(2, '0')}:00',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.5,
              color: secondary,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              RecipeMark(recipe: recipe, size: 46),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      recipe.name,
                      style: TextStyle(
                        fontSize: 16.5,
                        fontWeight: FontWeight.w700,
                        color: CupertinoColors.label.resolveFrom(context),
                        decoration: meal.eaten
                            ? TextDecoration.lineThrough
                            : null,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${portionLabel(meal.portion)} portion · '
                      '${meal.kcalOf(recipe)} kcal · '
                      '${meal.proteinOf(recipe)} g protein',
                      style: TextStyle(fontSize: 13, color: secondary),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              CupertinoButton(
                padding: const EdgeInsets.symmetric(horizontal: 0),
                minimumSize: const Size(30, 32),
                onPressed: onSwap,
                child: const Text('Swap', style: TextStyle(fontSize: 14.5)),
              ),
              const SizedBox(width: 16),
              Text(
                '${recipe.minutes} min · recipe',
                style: TextStyle(fontSize: 13, color: secondary),
              ),
              const Spacer(),
              CupertinoButton(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                minimumSize: const Size(30, 32),
                onPressed: onEaten,
                child: Row(
                  children: [
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 250),
                      transitionBuilder: (c, a) =>
                          ScaleTransition(scale: a, child: c),
                      child: Icon(
                        meal.eaten
                            ? CupertinoIcons.checkmark_circle_fill
                            : CupertinoIcons.circle,
                        key: ValueKey(meal.eaten),
                        color: meal.eaten ? teal : secondary,
                      ),
                    ),
                    const SizedBox(width: 5),
                    Text(
                      meal.eaten ? 'Eaten' : 'Mark eaten',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: meal.eaten ? teal : secondary,
                      ),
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

class _SpiceRow extends StatelessWidget {
  const _SpiceRow({
    required this.spice,
    required this.bought,
    required this.onToggle,
  });

  final SpiceLine spice;
  final bool bought;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final secondary = CupertinoColors.secondaryLabel.resolveFrom(context);
    final used = spice.usedIn.length > 2
        ? '${spice.usedIn.take(2).join(', ')} +${spice.usedIn.length - 2}'
        : spice.usedIn.join(', ');
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onToggle,
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 250),
        opacity: bought ? 0.5 : 1,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 9, 14, 9),
          child: Row(
            children: [
              Icon(
                bought
                    ? CupertinoIcons.checkmark_circle_fill
                    : CupertinoIcons.circle,
                size: 24,
                color: bought
                    ? HealthColors.teal.resolveFrom(context)
                    : CupertinoColors.tertiaryLabel.resolveFrom(context),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      spice.name,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w500,
                        color: CupertinoColors.label.resolveFrom(context),
                        decoration: bought ? TextDecoration.lineThrough : null,
                      ),
                    ),
                    Text(
                      'for $used',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12.5, color: secondary),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DayChip extends StatelessWidget {
  const _DayChip({
    required this.day,
    required this.today,
    required this.selected,
    required this.meals,
    required this.onTap,
  });

  final DateTime day;
  final bool today;
  final bool selected;
  final int meals;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final accent = HealthColors.crimson.resolveFrom(context);
    final fg = selected
        ? CupertinoColors.white
        : CupertinoColors.label.resolveFrom(context);
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOutCubic,
        width: 54,
        decoration: BoxDecoration(
          color: selected
              ? accent
              : CupertinoColors.secondarySystemGroupedBackground.resolveFrom(
                  context,
                ),
          borderRadius: BorderRadius.circular(16),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: accent.withValues(alpha: 0.35),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ]
              : const [],
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              today ? 'Today' : weekdayShort[day.weekday - 1],
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: fg.withValues(alpha: 0.8),
              ),
            ),
            Text(
              '${day.day}',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: fg,
              ),
            ),
            const SizedBox(height: 3),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = 0; i < 4; i++)
                  Container(
                    width: 4,
                    height: 4,
                    margin: const EdgeInsets.symmetric(horizontal: 1),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: i < meals
                          ? (selected ? CupertinoColors.white : accent)
                          : fg.withValues(alpha: 0.15),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ShopRow extends StatelessWidget {
  const _ShopRow({
    required this.line,
    required this.bought,
    required this.onToggle,
    required this.onHave,
  });

  final ShoppingLine line;
  final bool bought;
  final VoidCallback onToggle;
  final VoidCallback onHave;

  @override
  Widget build(BuildContext context) {
    final secondary = CupertinoColors.secondaryLabel.resolveFrom(context);
    final teal = HealthColors.teal.resolveFrom(context);
    final used = line.usedIn.length > 2
        ? '${line.usedIn.take(2).join(', ')} +${line.usedIn.length - 2}'
        : line.usedIn.join(', ');
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onToggle,
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 250),
        opacity: bought ? 0.5 : 1,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 9, 4, 9),
          child: Row(
            children: [
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 260),
                transitionBuilder: (c, a) => RotationTransition(
                  turns: Tween(begin: 0.6, end: 1.0).animate(a),
                  child: ScaleTransition(scale: a, child: c),
                ),
                child: Icon(
                  bought
                      ? CupertinoIcons.checkmark_circle_fill
                      : CupertinoIcons.circle,
                  key: ValueKey(bought),
                  size: 24,
                  color: bought
                      ? teal
                      : CupertinoColors.tertiaryLabel.resolveFrom(context),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      line.name,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: CupertinoColors.label.resolveFrom(context),
                        decoration: bought ? TextDecoration.lineThrough : null,
                      ),
                    ),
                    Text(
                      line.partlyCovered
                          ? 'have ${formatAmount(line.have, line.unit)} · for $used'
                          : 'for $used',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12.5, color: secondary),
                    ),
                  ],
                ),
              ),
              Text(
                formatAmount(line.toBuy, line.unit),
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: CupertinoColors.label.resolveFrom(context),
                ),
              ),
              CupertinoButton(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                minimumSize: const Size(32, 32),
                onPressed: onHave,
                child: Icon(
                  CupertinoIcons.house,
                  size: 19,
                  color: secondary,
                  semanticLabel: 'I have ${line.name}',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CustomRow extends StatelessWidget {
  const _CustomRow({
    required this.item,
    required this.onToggle,
    required this.onRemove,
  });

  final CustomItem item;
  final VoidCallback onToggle;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final teal = HealthColors.teal.resolveFrom(context);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onToggle,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(10, 8, 0, 8),
        child: Row(
          children: [
            Icon(
              item.done
                  ? CupertinoIcons.checkmark_circle_fill
                  : CupertinoIcons.circle,
              size: 24,
              color: item.done
                  ? teal
                  : CupertinoColors.tertiaryLabel.resolveFrom(context),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                item.text,
                style: TextStyle(
                  fontSize: 16,
                  color: CupertinoColors.label.resolveFrom(context),
                  decoration: item.done ? TextDecoration.lineThrough : null,
                ),
              ),
            ),
            CupertinoButton(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              minimumSize: const Size(30, 30),
              onPressed: onRemove,
              child: Icon(
                CupertinoIcons.trash,
                size: 18,
                color: CupertinoColors.secondaryLabel.resolveFrom(context),
                semanticLabel: 'Remove',
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Mesaj scurt care coboară din partea de sus și dispare singur.
