import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';

import '../companion/brain.dart';
import '../companion/orb.dart';
import '../data/recipes.dart';
import '../models/day.dart';
import '../models/meal_plan.dart';
import '../models/nutrition.dart';
import '../models/settings.dart';
import '../services/journey_store.dart';
import '../services/plan_store.dart';
import '../services/settings_store.dart';
import '../services/shopping_list.dart';
import '../theme/health.dart';
import '../widgets/flair.dart';
import '../widgets/heartbeat.dart';
import 'pantry_screen.dart';

/// Planul de mese pe 7 zile și lista de cumpărături generată din el.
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
  int _view = 0; // 0 plan, 1 cumpărături
  int _dayOffset = 0;
  final _custom = TextEditingController();

  PlanStore get plan => widget.plan;
  bool get _haptics => widget.settings.value.haptics;
  DateTime get _day => addDays(dayStart(widget.journey.now), _dayOffset);

  @override
  void dispose() {
    _custom.dispose();
    super.dispose();
  }

  void _tick() {
    if (_haptics) HapticFeedback.selectionClick();
  }

  Future<void> _autoPlan() async {
    final s = widget.settings.value;
    if (_haptics) HapticFeedback.mediumImpact();
    final added = await plan.autoPlan(servings: s.household, focus: s.focus);
    if (!mounted) return;
    _toast(
      added == 0
          ? 'Your week is already planned.'
          : 'Added $added meals. Your shopping list is ready.',
    );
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

  Future<void> _pick(MealSlot slot, [PlannedMeal? current]) async {
    final recipe = await showRecipePicker(context, slot: slot);
    if (recipe == null) return;
    _tick();
    await plan.setMeal(
      _day,
      slot,
      PlannedMeal(
        recipeId: recipe.id,
        servings: current?.servings ?? widget.settings.value.household,
      ),
    );
  }

  void _toast(String text) {
    final overlay = Overlay.of(context);
    late final OverlayEntry entry;
    entry = OverlayEntry(
      builder: (context) => _Toast(text: text, onDone: () => entry.remove()),
    );
    overlay.insert(entry);
  }

  Future<void> _copyList(ShoppingList list) async {
    await Clipboard.setData(
      ClipboardData(
        text: list.toText(bought: plan.bought, extra: plan.custom),
      ),
    );
    if (mounted) _toast('Shopping list copied. Paste it anywhere.');
  }

  void _openPantry() {
    Navigator.of(
      context,
    ).push(CupertinoPageRoute<void>(builder: (_) => PantryScreen(plan: plan)));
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
          return CustomScrollView(
            slivers: [
              CupertinoSliverNavigationBar(
                largeTitle: const Text('Meals'),
                backgroundColor: bg.withValues(alpha: 0.85),
                border: null,
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_view == 1 && !list.isEmpty)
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
                      onPressed: _openPantry,
                      child: const Icon(
                        CupertinoIcons.archivebox,
                        semanticLabel: 'Pantry',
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
                        child: Text('Plan'),
                      ),
                      1: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Text(
                          list.isEmpty
                              ? 'Shopping list'
                              : 'Shopping list (${list.toBuy.length})',
                        ),
                      ),
                    },
                  ),
                ),
              ),
              if (_view == 0)
                ..._planSlivers(context)
              else
                ..._shopSlivers(context, list),
              const SliverToBoxAdapter(child: SizedBox(height: 40)),
            ],
          );
        },
      ),
    );
  }

  // ── Planul ───────────────────────────────────────────────────

  List<Widget> _planSlivers(BuildContext context) {
    final s = widget.settings.value;
    final menu = plan.menuOn(_day);
    final meals = plan.mealsOn(_day);
    final kcal = menu.fold(0, (a, m) => a + m.$3.kcal);
    final protein = menu.fold(0, (a, m) => a + m.$3.protein);
    final secondary = CupertinoColors.secondaryLabel.resolveFrom(context);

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
              final d = addDays(dayStart(widget.journey.now), i);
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
                  children: [
                    Text(
                      '$kcal kcal',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: CupertinoColors.label.resolveFrom(context),
                      ),
                    ),
                    const Spacer(),
                    Text(
                      '$protein / ${s.proteinGoal} g protein',
                      style: TextStyle(fontSize: 14, color: secondary),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                _Bar(
                  value: protein / s.proteinGoal,
                  color: const Color(0xFFFF9F43),
                ),
              ],
            ),
          ),
        ),
      ),
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
        sliver: SliverList.list(
          children: [
            for (final slot in MealSlot.values)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 320),
                  transitionBuilder: (c, a) => FadeTransition(
                    opacity: a,
                    child: SizeTransition(sizeFactor: a, child: c),
                  ),
                  child: meals[slot] == null
                      ? _EmptySlot(
                          key: ValueKey('empty-${slot.name}-$_dayOffset'),
                          slot: slot,
                          onTap: () => _pick(slot),
                        )
                      : _SlotCard(
                          key: ValueKey(
                            '${meals[slot]!.recipeId}-${slot.name}-$_dayOffset',
                          ),
                          slot: slot,
                          meal: meals[slot]!,
                          recipe: Recipes.byId[meals[slot]!.recipeId]!,
                          onSwap: () => _pick(slot, meals[slot]),
                          onRemove: () {
                            _tick();
                            plan.removeMeal(_day, slot);
                          },
                          onEaten: () {
                            if (_haptics) HapticFeedback.lightImpact();
                            plan.toggleEaten(_day, slot);
                          },
                          onServings: (n) {
                            _tick();
                            plan.setServings(_day, slot, n);
                          },
                        ),
                ),
              ),
          ],
        ),
      ),
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
        sliver: SliverToBoxAdapter(
          child: Row(
            children: [
              Expanded(
                child: CupertinoButton(
                  color: HealthColors.crimson.resolveFrom(context),
                  borderRadius: BorderRadius.circular(14),
                  onPressed: _autoPlan,
                  child: const Text(
                    'Auto-plan 7 days',
                    style: TextStyle(
                      color: CupertinoColors.white,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              CupertinoButton.tinted(
                borderRadius: BorderRadius.circular(14),
                onPressed: plan.plannedMeals() == 0 ? null : _clear,
                child: const Text('Clear'),
              ),
            ],
          ),
        ),
      ),
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 10, 24, 0),
          child: Text(
            'Auto-plan only fills empty slots and follows your weekly focus '
            '(${s.focus.label.toLowerCase()}). Servings: ${s.household}.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, color: secondary),
          ),
        ),
      ),
    ];
  }

  // ── Lista de cumpărături ──────────────────────────────────────

  List<Widget> _shopSlivers(BuildContext context, ShoppingList list) {
    final secondary = CupertinoColors.secondaryLabel.resolveFrom(context);
    if (list.isEmpty && plan.custom.isEmpty) {
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(36, 10, 36, 60),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const PresenceOrb(mood: AvatarMood.thinking, size: 120),
                const SizedBox(height: 16),
                Text(
                  list.atHome.isNotEmpty
                      ? 'You already have everything at home!'
                      : 'Plan a few meals and your shopping list builds itself.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 17,
                    height: 1.35,
                    color: secondary,
                  ),
                ),
                const SizedBox(height: 16),
                CupertinoButton.tinted(
                  onPressed: _autoPlan,
                  child: const Text('Auto-plan my week'),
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
                _Bar(
                  value: total == 0 ? 0 : done / total,
                  color: HealthColors.teal.resolveFrom(context),
                ),
                const SizedBox(height: 6),
                Text(
                  list.atHome.isEmpty
                      ? '$done of $total in the cart'
                      : '$done of $total in the cart · '
                            '${list.atHome.length} already at home',
                  style: TextStyle(fontSize: 13, color: secondary),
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
                          if (_haptics) HapticFeedback.lightImpact();
                          plan.toggleBought(line.key);
                        },
                        onHave: () {
                          if (_haptics) HapticFeedback.mediumImpact();
                          plan.markAtHome(line);
                          _toast('${line.name} moved to your pantry.');
                        },
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
      const SliverToBoxAdapter(child: SectionLabel('📝  Other')),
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
                      if (_haptics) HapticFeedback.lightImpact();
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
                if (_haptics) HapticFeedback.heavyImpact();
                await plan.moveBoughtToPantry();
                if (mounted) _toast('Groceries put away in your pantry. 🧺');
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

/// Alegerea unei rețete pentru un moment al zilei.
Future<Recipe?> showRecipePicker(
  BuildContext context, {
  required MealSlot slot,
}) {
  return showCupertinoModalPopup<Recipe>(
    context: context,
    builder: (context) => _RecipePicker(slot: slot),
  );
}

class _RecipePicker extends StatefulWidget {
  const _RecipePicker({required this.slot});

  final MealSlot slot;

  @override
  State<_RecipePicker> createState() => _RecipePickerState();
}

class _RecipePickerState extends State<_RecipePicker> {
  bool _all = false;
  bool _protein = false;

  @override
  Widget build(BuildContext context) {
    var recipes = _all ? Recipes.all : Recipes.forSlot(widget.slot);
    if (_protein) recipes = recipes.where((r) => r.highProtein).toList();
    final bg = CupertinoColors.systemGroupedBackground.resolveFrom(context);
    final secondary = CupertinoColors.secondaryLabel.resolveFrom(context);
    return Container(
      height: MediaQuery.sizeOf(context).height * 0.78,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          children: [
            const SizedBox(height: 8),
            Container(
              width: 38,
              height: 5,
              decoration: BoxDecoration(
                color: CupertinoColors.systemFill.resolveFrom(context),
                borderRadius: BorderRadius.circular(3),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 8, 4),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Choose ${widget.slot.label.toLowerCase()}',
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        color: CupertinoColors.label.resolveFrom(context),
                      ),
                    ),
                  ),
                  CupertinoButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Cancel'),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  _FilterChip(
                    label: '💪 High protein',
                    on: _protein,
                    onTap: () => setState(() => _protein = !_protein),
                  ),
                  const SizedBox(width: 8),
                  _FilterChip(
                    label: 'All recipes',
                    on: _all,
                    onTap: () => setState(() => _all = !_all),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                itemCount: recipes.length,
                itemBuilder: (context, i) {
                  final r = recipes[i];
                  return FadeSlideIn(
                    index: i,
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: AppCard(
                        onTap: () => Navigator.pop(context, r),
                        padding: const EdgeInsets.all(14),
                        child: Row(
                          children: [
                            RecipeMark(recipe: r, size: 46),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    r.name,
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w700,
                                      color: CupertinoColors.label.resolveFrom(
                                        context,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    '${r.minutes} min · ${r.kcal} kcal · ${r.protein} g protein',
                                    style: TextStyle(
                                      fontSize: 13,
                                      color: secondary,
                                    ),
                                  ),
                                  if (r.tags.isNotEmpty) ...[
                                    const SizedBox(height: 6),
                                    Wrap(
                                      spacing: 6,
                                      runSpacing: 4,
                                      children: [
                                        for (final t in r.tags) _Tag(t),
                                      ],
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.on,
    required this.onTap,
  });

  final String label;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final accent = HealthColors.crimson.resolveFrom(context);
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: on
              ? accent
              : CupertinoColors.tertiarySystemFill.resolveFrom(context),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: on
                ? CupertinoColors.white
                : CupertinoColors.label.resolveFrom(context),
          ),
        ),
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final c = HealthColors.teal.resolveFrom(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: c.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        text,
        style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: c),
      ),
    );
  }
}

class _Bar extends StatelessWidget {
  const _Bar({required this.value, required this.color});

  final double value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(4),
      child: SizedBox(
        height: 8,
        child: Stack(
          children: [
            Container(color: CupertinoColors.systemFill.resolveFrom(context)),
            TweenAnimationBuilder<double>(
              tween: Tween(end: value.clamp(0.0, 1.0)),
              duration: const Duration(milliseconds: 700),
              curve: Curves.easeOutCubic,
              builder: (context, v, _) => FractionallySizedBox(
                widthFactor: v,
                child: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [color.withValues(alpha: 0.7), color],
                    ),
                  ),
                ),
              ),
            ),
          ],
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

class _EmptySlot extends StatelessWidget {
  const _EmptySlot({super.key, required this.slot, required this.onTap});

  final MealSlot slot;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final secondary = CupertinoColors.secondaryLabel.resolveFrom(context);
    return GestureDetector(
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
              'Add ${slot.label.toLowerCase()}',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: secondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SlotCard extends StatelessWidget {
  const _SlotCard({
    super.key,
    required this.slot,
    required this.meal,
    required this.recipe,
    required this.onSwap,
    required this.onRemove,
    required this.onEaten,
    required this.onServings,
  });

  final MealSlot slot;
  final PlannedMeal meal;
  final Recipe recipe;
  final VoidCallback onSwap;
  final VoidCallback onRemove;
  final VoidCallback onEaten;
  final ValueChanged<int> onServings;

  @override
  Widget build(BuildContext context) {
    final secondary = CupertinoColors.secondaryLabel.resolveFrom(context);
    final teal = HealthColors.teal.resolveFrom(context);
    return AppCard(
      onTap: onSwap,
      padding: const EdgeInsets.fromLTRB(14, 12, 6, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(slot.icon, size: 14, color: secondary),
              const SizedBox(width: 5),
              Text(
                slot.label.toUpperCase(),
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.5,
                  color: secondary,
                ),
              ),
              const Spacer(),
              CupertinoButton(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                minimumSize: const Size(28, 28),
                onPressed: onRemove,
                child: Icon(
                  CupertinoIcons.xmark_circle_fill,
                  size: 20,
                  color: CupertinoColors.tertiaryLabel.resolveFrom(context),
                  semanticLabel: 'Remove',
                ),
              ),
            ],
          ),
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
                      '${recipe.minutes} min · ${recipe.kcal} kcal · ${recipe.protein} g protein',
                      style: TextStyle(fontSize: 13, color: secondary),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              _Stepper(value: meal.servings, onChanged: onServings),
              const Spacer(),
              CupertinoButton(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                minimumSize: const Size(30, 30),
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

class _Stepper extends StatelessWidget {
  const _Stepper({required this.value, required this.onChanged});

  final int value;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final fill = CupertinoColors.tertiarySystemFill.resolveFrom(context);
    Widget btn(IconData icon, int to, String label) => CupertinoButton(
      padding: EdgeInsets.zero,
      minimumSize: const Size(30, 30),
      onPressed: to < 1 || to > 12 ? null : () => onChanged(to),
      child: Icon(icon, size: 16, semanticLabel: label),
    );
    return Container(
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          btn(CupertinoIcons.minus, value - 1, 'Fewer servings'),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 200),
            transitionBuilder: (c, a) => ScaleTransition(scale: a, child: c),
            child: Text(
              '$value ${value == 1 ? 'serving' : 'servings'}',
              key: ValueKey(value),
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: CupertinoColors.label.resolveFrom(context),
              ),
            ),
          ),
          btn(CupertinoIcons.plus, value + 1, 'More servings'),
        ],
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
class _Toast extends StatefulWidget {
  const _Toast({required this.text, required this.onDone});

  final String text;
  final VoidCallback onDone;

  @override
  State<_Toast> createState() => _ToastState();
}

class _ToastState extends State<_Toast> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2600),
  )..forward().whenComplete(widget.onDone);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    return Positioned(
      left: 20,
      right: 20,
      top: top + 8,
      child: IgnorePointer(
        child: AnimatedBuilder(
          animation: _c,
          builder: (context, child) {
            final v = _c.value;
            final inOut = v < 0.15
                ? Curves.easeOutBack.transform(v / 0.15)
                : v > 0.85
                ? 1 - Curves.easeIn.transform((v - 0.85) / 0.15)
                : 1.0;
            return Opacity(
              opacity: inOut.clamp(0.0, 1.0),
              child: Transform.translate(
                offset: Offset(0, -30 * (1 - inOut)),
                child: child,
              ),
            );
          },
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: const Color(0xEE1C1C1E),
              borderRadius: BorderRadius.circular(16),
              boxShadow: const [
                BoxShadow(color: Color(0x33000000), blurRadius: 16),
              ],
            ),
            child: Text(
              widget.text,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: CupertinoColors.white,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
