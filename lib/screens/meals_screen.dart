import 'dart:async';
import 'dart:math' as math;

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
import 'recipe_library.dart';
import 'pantry_screen.dart';
import '../services/haptics.dart';
import '../services/my_kitchen.dart';
import '../widgets/glass.dart';

/// Mesele: planul pe zile, toate rețetele și lista de cumpărături.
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
  int _view = 0; // 0 planul, 1 rețetele, 2 cumpărăturile
  int _dayOffset = 0;
  int _dir = 1; // direcția ultimei schimbări de zi
  final _custom = TextEditingController();

  /// Ultima rețetă eliminată: butonul „Restore” din colț.
  Recipe? _removed;
  Timer? _removedTimer;

  PlanStore get plan => widget.plan;
  bool get _haptics => widget.settings.value.haptics;
  DateTime get _today => dayStart(widget.journey.now);
  DateTime get _day => addDays(_today, _dayOffset);

  @override
  void dispose() {
    _removedTimer?.cancel();
    _custom.dispose();
    super.dispose();
  }

  void _tick() {
    if (_haptics) Haptics.selection();
  }

  void _onRemoved(Recipe r) {
    _removedTimer?.cancel();
    setState(() => _removed = r);
    _removedTimer = Timer(const Duration(seconds: 8), () {
      if (mounted) setState(() => _removed = null);
    });
  }

  Future<void> _restoreRemoved() async {
    final r = _removed;
    if (r == null) return;
    _removedTimer?.cancel();
    setState(() => _removed = null);
    await MyKitchen.restoreRecipe(r.id);
    if (mounted) showToast(context, '“${r.name}” is back.');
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
          final scroll = CustomScrollView(
            slivers: [
              CupertinoSliverNavigationBar(
                largeTitle: const Text('Meals'),
                backgroundColor: bg.withValues(alpha: 0.85),
                border: null,
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_view == 1 && Recipes.hidden.isNotEmpty)
                      CupertinoButton(
                        padding: EdgeInsets.zero,
                        minimumSize: const Size(36, 36),
                        onPressed: () => showRemovedRecipes(context),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              CupertinoIcons.arrow_counterclockwise,
                              size: 20,
                            ),
                            const SizedBox(width: 3),
                            Text(
                              'Removed (${Recipes.hidden.length})',
                              style: const TextStyle(fontSize: 15),
                            ),
                          ],
                        ),
                      ),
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
                  child: GlassSegmentedControl<int>(
                    groupValue: _view,
                    onValueChanged: (v) {
                      _tick();
                      setState(() => _view = v ?? 0);
                    },
                    children: {
                      0: const Padding(
                        padding: EdgeInsets.symmetric(vertical: 6),
                        child: Text('Plan'),
                      ),
                      1: const Padding(
                        padding: EdgeInsets.symmetric(vertical: 6),
                        child: Text('Recipes'),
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
                0 => _planSlivers(context),
                1 => [
                  RecipeLibrary(
                    plan: plan,
                    settings: widget.settings,
                    today: _today,
                    onRemoved: _onRemoved,
                  ),
                ],
                _ => _shopSlivers(context, list),
              },
              const TabBarSpace(extra: 24),
            ],
          );
          final removed = _view == 1 ? _removed : null;
          return Stack(
            children: [
              scroll,
              Positioned(
                right: 16,
                bottom: 16,
                child: SafeArea(
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 220),
                    child: removed == null
                        ? const SizedBox.shrink()
                        : RestorePill(
                            key: ValueKey(removed.id),
                            recipe: removed,
                            onTap: _restoreRemoved,
                          ),
                  ),
                ),
              ),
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

  // ── Planul: zilele, ziua aleasă și mesele ei ─────────────────

  List<Widget> _planSlivers(BuildContext context) {
    final hasPlan = plan.plannedMeals() > 0;
    final secondary = CupertinoColors.secondaryLabel.resolveFrom(context);
    if (!hasPlan) {
      return [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(36, 24, 36, 18),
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
        ),
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          sliver: SliverToBoxAdapter(
            child: _targetsCard(context, hasPlan: false),
          ),
        ),
      ];
    }
    return [
      ..._daySlivers(context),
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
        sliver: SliverToBoxAdapter(child: _targetsCard(context, hasPlan: true)),
      ),
    ];
  }

  // ── Ziua ─────────────────────────────────────────────────────

  /// Schimbă ziua (cu direcția, pentru animația laterală).
  void _goToDay(int offset) {
    if (offset < 0 || offset > 6 || offset == _dayOffset) return;
    _tick();
    setState(() {
      _dir = offset > _dayOffset ? 1 : -1;
      _dayOffset = offset;
    });
  }

  List<Widget> _daySlivers(BuildContext context) {
    final s = widget.settings.value;
    final meals = plan.mealsOn(_day);
    final menu = plan.menuOn(_day);
    final totals = DayTotals.of(menu);
    final eaten = DayTotals.of(menu.where((m) => m.$2.eaten));
    final targets = _targetsFor(_day);
    final slots = _slotsFor(_day);
    final reduce = MediaQuery.disableAnimationsOf(context);

    // Azi: următoarea masă nebifată, după oră.
    MealSlot? next;
    if (_dayOffset == 0) {
      final hour = widget.journey.now.hour;
      final open = [
        for (final slot in slots)
          if (meals[slot] case final m? when !m.eaten) slot,
      ];
      next =
          open.where((slot) => s.diet.hourOf(slot) >= hour).firstOrNull ??
          open.lastOrNull;
    }

    final day = Column(
      key: ValueKey(_dayOffset),
      children: [
        _DaySummary(
          totals: totals,
          eaten: eaten,
          targets: targets,
          future: _dayOffset > 0,
          mealsEaten: menu.where((m) => m.$2.eaten).length,
          mealsPlanned: menu.length,
          coverage: s.diet.structure.coverage,
        ),
        const SizedBox(height: 12),
        for (final slot in slots)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: AnimatedSwitcher(
              duration: Duration(milliseconds: reduce ? 0 : 280),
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
                  upNext: slot == next,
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
    );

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
              final dayMenu = plan.menuOn(d);
              return _DayChip(
                day: d,
                today: i == 0,
                selected: i == _dayOffset,
                meals: dayMenu.length,
                eaten: dayMenu.where((m) => m.$2.eaten).length,
                onTap: () => _goToDay(i),
              );
            },
          ),
        ),
      ),
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
        sliver: SliverToBoxAdapter(
          // Trage spre stânga sau dreapta ca să schimbi ziua.
          child: GestureDetector(
            behavior: HitTestBehavior.translucent,
            onHorizontalDragEnd: (d) {
              final v = d.primaryVelocity ?? 0;
              if (v < -250) _goToDay(_dayOffset + 1);
              if (v > 250) _goToDay(_dayOffset - 1);
            },
            child: AnimatedSwitcher(
              duration: Duration(milliseconds: reduce ? 0 : 320),
              switchInCurve: Curves.easeOutCubic,
              switchOutCurve: Curves.easeInCubic,
              layoutBuilder: (current, previous) => Stack(
                alignment: Alignment.topCenter,
                children: [...previous, ?current],
              ),
              transitionBuilder: (child, anim) {
                final incoming = child.key == ValueKey(_dayOffset);
                final begin = Offset((incoming ? 1 : -1) * _dir * 0.35, 0);
                return FadeTransition(
                  opacity: anim,
                  child: SlideTransition(
                    position: Tween(
                      begin: begin,
                      end: Offset.zero,
                    ).animate(anim),
                    child: child,
                  ),
                );
              },
              child: day,
            ),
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
                    GlassSegmentedControl<int>(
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

/// Rezumatul zilei: un inel cu ce ai mâncat (sau ce e planificat, pentru
/// zilele care urmează) față de țintă, plus proteinele și mesele bifate.
class _DaySummary extends StatelessWidget {
  const _DaySummary({
    required this.totals,
    required this.eaten,
    required this.targets,
    required this.future,
    required this.mealsEaten,
    required this.mealsPlanned,
    required this.coverage,
  });

  final DayTotals totals;
  final DayTotals eaten;
  final DayTargets targets;
  final bool future;
  final int mealsEaten;
  final int mealsPlanned;
  final double coverage;

  @override
  Widget build(BuildContext context) {
    final secondary = CupertinoColors.secondaryLabel.resolveFrom(context);
    final label = CupertinoColors.label.resolveFrom(context);
    final red = HealthColors.crimson.resolveFrom(context);
    final track = CupertinoColors.tertiarySystemFill.resolveFrom(context);
    final shown = future ? totals : eaten;
    final onTarget =
        mealsPlanned > 0 &&
        totals.kcalOnTarget(targets) &&
        totals.proteinOnTarget(targets);
    final ringValue = targets.kcal == 0 ? 0.0 : shown.kcal / targets.kcal;

    return AppCard(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              TweenAnimationBuilder<double>(
                tween: Tween(end: ringValue.clamp(0.0, 1.0)),
                duration: MediaQuery.disableAnimationsOf(context)
                    ? Duration.zero
                    : const Duration(milliseconds: 700),
                curve: Curves.easeOutCubic,
                builder: (context, v, _) => SizedBox.square(
                  dimension: 92,
                  child: CustomPaint(
                    painter: RingPainter(
                      progress: v,
                      color: red,
                      track: track,
                      stroke: 9,
                    ),
                    child: Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            thousands(shown.kcal),
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                              color: label,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                          Text(
                            future ? 'planned' : 'kcal eaten',
                            style: TextStyle(fontSize: 11, color: secondary),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      future
                          ? 'Planned for the day'
                          : mealsPlanned == 0
                          ? 'Nothing planned'
                          : mealsEaten == mealsPlanned
                          ? 'All meals eaten'
                          : '$mealsEaten of $mealsPlanned meals eaten',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: label,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Target ${thousands(targets.kcal)} kcal',
                      style: TextStyle(fontSize: 13.5, color: secondary),
                    ),
                    if (mealsPlanned > 0) ...[
                      const SizedBox(height: 8),
                      Tag(
                        onTarget ? 'Plan on target' : 'Plan off target',
                        color: onTarget
                            ? HealthColors.teal.resolveFrom(context)
                            : CupertinoColors.systemOrange.resolveFrom(context),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Text(
                'Protein',
                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w600,
                  color: label,
                ),
              ),
              const Spacer(),
              Text(
                '${shown.protein} g · goal ${targets.proteinMin}–${targets.proteinMax} g',
                style: TextStyle(fontSize: 13.5, color: secondary),
              ),
            ],
          ),
          const SizedBox(height: 7),
          ProgressLine(
            progress: targets.proteinMin == 0
                ? 0
                : shown.protein / targets.proteinMin,
            color: red,
            height: 6,
          ),
          if (coverage < 0.99) ...[
            const SizedBox(height: 10),
            Text(
              'Your plan covers ${(coverage * 100).round()}% of your day. '
              'The rest is up to you.',
              style: TextStyle(fontSize: 12.5, color: secondary),
            ),
          ],
        ],
      ),
    );
  }
}

/// O masă din ziua aleasă: bifezi cercul când ai mâncat-o, atingi cardul
/// pentru rețetă, „Swap” (sau ținut apăsat) pentru altă rețetă.
class _MealCard extends StatelessWidget {
  const _MealCard({
    super.key,
    required this.label,
    required this.hour,
    required this.meal,
    required this.recipe,
    required this.upNext,
    required this.onOpen,
    required this.onSwap,
    required this.onEaten,
  });

  final String label;
  final int hour;
  final PlannedMeal meal;
  final Recipe recipe;
  final bool upNext;
  final VoidCallback onOpen;
  final VoidCallback onSwap;
  final VoidCallback onEaten;

  @override
  Widget build(BuildContext context) {
    final secondary = CupertinoColors.secondaryLabel.resolveFrom(context);
    final red = HealthColors.crimson.resolveFrom(context);
    final eaten = meal.eaten;
    final card = AppCard(
      onTap: onOpen,
      padding: const EdgeInsets.fromLTRB(14, 12, 8, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                '${label.toUpperCase()} · ${hour.toString().padLeft(2, '0')}:00',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.5,
                  color: upNext ? red : secondary,
                ),
              ),
              if (upNext) ...[
                const SizedBox(width: 8),
                Tag('Up next', color: red),
              ],
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              AnimatedOpacity(
                opacity: eaten ? 0.5 : 1,
                duration: const Duration(milliseconds: 250),
                child: RecipeMark(recipe: recipe, size: 48),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: AnimatedOpacity(
                  opacity: eaten ? 0.55 : 1,
                  duration: const Duration(milliseconds: 250),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        recipe.name,
                        style: TextStyle(
                          fontSize: 16.5,
                          fontWeight: FontWeight.w700,
                          color: CupertinoColors.label.resolveFrom(context),
                          decoration: eaten ? TextDecoration.lineThrough : null,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${meal.kcalOf(recipe)} kcal · '
                        '${meal.proteinOf(recipe)} g protein · '
                        '${recipe.minutes} min',
                        style: TextStyle(fontSize: 13, color: secondary),
                      ),
                    ],
                  ),
                ),
              ),
              _EatenButton(eaten: eaten, onTap: onEaten),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              const SizedBox(width: 60),
              CupertinoButton(
                padding: EdgeInsets.zero,
                minimumSize: const Size(30, 30),
                onPressed: onSwap,
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(CupertinoIcons.arrow_2_squarepath, size: 16),
                    SizedBox(width: 4),
                    Text('Swap', style: TextStyle(fontSize: 14.5)),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Text(
                '${portionLabel(meal.portion)} portion',
                style: TextStyle(fontSize: 13, color: secondary),
              ),
            ],
          ),
        ],
      ),
    );
    return GestureDetector(
      onLongPress: () {
        Haptics.medium();
        onSwap();
      },
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: upNext
                ? red.withValues(alpha: 0.7)
                : const Color(0x00000000),
            width: 1.5,
          ),
        ),
        child: card,
      ),
    );
  }
}

/// Cercul mare din dreapta mesei: gol, apoi plin cu bifă când e mâncată.
class _EatenButton extends StatelessWidget {
  const _EatenButton({required this.eaten, required this.onTap});

  final bool eaten;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final red = HealthColors.crimson.resolveFrom(context);
    final idle = CupertinoColors.tertiaryLabel.resolveFrom(context);
    return Semantics(
      button: true,
      checked: eaten,
      label: eaten ? 'Eaten' : 'Mark eaten',
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 260),
            curve: Curves.easeOutBack,
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: eaten ? red : const Color(0x00000000),
              border: Border.all(color: eaten ? red : idle, width: 2),
              boxShadow: eaten
                  ? [
                      BoxShadow(
                        color: red.withValues(alpha: 0.35),
                        blurRadius: 10,
                      ),
                    ]
                  : null,
            ),
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 220),
              transitionBuilder: (c, a) => ScaleTransition(scale: a, child: c),
              child: eaten
                  ? const Icon(
                      CupertinoIcons.checkmark,
                      key: ValueKey(true),
                      size: 18,
                      color: CupertinoColors.white,
                    )
                  : const SizedBox(key: ValueKey(false)),
            ),
          ),
        ),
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
    required this.eaten,
    required this.onTap,
  });

  final DateTime day;
  final bool today;
  final bool selected;
  final int meals;

  /// Câte dintre mese au fost bifate (punctele pline).
  final int eaten;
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
                // plin = mâncată, estompat = planificată
                for (var i = 0; i < math.max(meals, 3); i++)
                  Container(
                    width: 5,
                    height: 5,
                    margin: const EdgeInsets.symmetric(horizontal: 1),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: (selected ? CupertinoColors.white : accent)
                          .withValues(
                            alpha: i < eaten
                                ? 1
                                : i < meals
                                ? 0.4
                                : 0.12,
                          ),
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
