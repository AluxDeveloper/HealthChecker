import 'package:cupertino_ui/cupertino_ui.dart';

import '../data/recipes.dart';
import '../models/day.dart';
import '../models/meal_plan.dart';
import '../models/nutrition.dart';
import '../services/diet_planner.dart';
import '../services/plan_store.dart';
import '../services/settings_store.dart';
import '../services/shopping_list.dart';
import '../theme/health.dart';
import '../widgets/flair.dart';
import '../widgets/sheets.dart';
import '../services/haptics.dart';
import 'recipe_editor_screen.dart';

String _dayTitle(DateTime day, DateTime today) {
  if (sameDay(day, today)) return 'today';
  if (sameDay(day, addDays(today, 1))) return 'tomorrow';
  return '${weekdayNames[day.weekday - 1]} ${day.day}';
}

/// Alternativele pentru o masă dintr-o zi, ordonate după cât de bine
/// se potrivesc cu țintele zilei. Alegerea înlocuiește masa în plan.
Future<void> showMealOptions(
  BuildContext context, {
  required PlanStore plan,
  required SettingsStore settings,
  required DateTime day,
  required MealSlot slot,
  required DateTime today,
}) {
  return showCupertinoModalPopup<void>(
    context: context,
    builder: (context) => _MealOptions(
      plan: plan,
      settings: settings,
      day: day,
      slot: slot,
      today: today,
    ),
  );
}

class _MealOptions extends StatefulWidget {
  const _MealOptions({
    required this.plan,
    required this.settings,
    required this.day,
    required this.slot,
    required this.today,
  });

  final PlanStore plan;
  final SettingsStore settings;
  final DateTime day;
  final MealSlot slot;
  final DateTime today;

  @override
  State<_MealOptions> createState() => _MealOptionsState();
}

class _MealOptionsState extends State<_MealOptions> {
  bool _protein = false;
  bool _quick = false;
  bool _veggie = false;
  bool _mine = false;
  final _query = TextEditingController();

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  List<MealOption> _options() => DietPlanner.alternatives(
    slot: widget.slot,
    day: widget.plan.mealsOn(widget.day),
    prefs: widget.settings.value.diet,
    targets: PlanStore.targetsOf(widget.settings.value),
    recipes: Recipes.available,
  );

  /// Rețetă nouă, creată de aici: intră direct la masa aceasta.
  Future<void> _createOwn() async {
    final r = await openRecipeEditor(
      context,
      slot: widget.slot,
      plan: widget.plan,
    );
    if (r == null || !mounted) return;
    final o = _options().where((o) => o.recipe.id == r.id).firstOrNull;
    if (o != null) {
      await _choose(o);
    } else {
      setState(() {});
    }
  }

  bool _isVeggie(Recipe r) =>
      r.tags.contains('veggie') || r.tags.contains('vegan');

  Future<void> _choose(MealOption o) async {
    final s = widget.settings.value;
    if (s.haptics) Haptics.selection();
    final current = widget.plan.mealsOn(widget.day)[widget.slot];
    await widget.plan.setMeal(
      widget.day,
      widget.slot,
      PlannedMeal(
        recipeId: o.recipe.id,
        servings: current?.servings ?? s.household,
        portion: o.portion,
      ),
    );
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.settings.value;
    final current = widget.plan.mealsOn(widget.day)[widget.slot];
    var options = _options();
    final best = {for (final o in options.take(3)) o.recipe.id};
    final hasMine = options.any((o) => o.recipe.custom);
    final q = _query.text.trim().toLowerCase();
    if (q.isNotEmpty) {
      options = options
          .where(
            (o) =>
                o.recipe.name.toLowerCase().contains(q) ||
                o.recipe.ingredients.any(
                  (i) => i.name.toLowerCase().contains(q),
                ),
          )
          .toList();
    }
    if (_mine) options = options.where((o) => o.recipe.custom).toList();
    if (_protein) options = options.where((o) => o.recipe.highProtein).toList();
    if (_quick) options = options.where((o) => o.recipe.minutes <= 15).toList();
    if (_veggie) options = options.where((o) => _isVeggie(o.recipe)).toList();
    final bg = CupertinoColors.systemGroupedBackground.resolveFrom(context);
    final secondary = CupertinoColors.secondaryLabel.resolveFrom(context);
    final teal = HealthColors.teal.resolveFrom(context);
    final label = s.diet.labelOf(widget.slot);

    return Container(
      height: MediaQuery.sizeOf(context).height * 0.82,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          children: [
            const SheetHandle(),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 10, 8, 0),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '$label · ${_dayTitle(widget.day, widget.today)}',
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            color: CupertinoColors.label.resolveFrom(context),
                          ),
                        ),
                        Text(
                          'Best fit for your day first. Portions are '
                          'already adjusted.',
                          style: TextStyle(fontSize: 13.5, color: secondary),
                        ),
                      ],
                    ),
                  ),
                  CupertinoButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Close'),
                  ),
                ],
              ),
            ),
            if (current != null && Recipes.byId[current.recipeId] != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                child: AppCard(
                  padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
                  onTap: () {
                    Navigator.pop(context);
                    showRecipeDetail(
                      context,
                      plan: widget.plan,
                      settings: widget.settings,
                      day: widget.day,
                      slot: widget.slot,
                      today: widget.today,
                    );
                  },
                  child: Row(
                    children: [
                      Expanded(
                        child: Text.rich(
                          TextSpan(
                            children: [
                              TextSpan(
                                text: 'Now: ',
                                style: TextStyle(color: secondary),
                              ),
                              TextSpan(
                                text: Recipes.byId[current.recipeId]!.name,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 15,
                            color: CupertinoColors.label.resolveFrom(context),
                          ),
                        ),
                      ),
                      Text(
                        'View recipe',
                        style: TextStyle(
                          fontSize: 14,
                          color: HealthColors.crimson.resolveFrom(context),
                        ),
                      ),
                      const SizedBox(width: 4),
                      Icon(
                        CupertinoIcons.chevron_right,
                        size: 14,
                        color: secondary,
                      ),
                    ],
                  ),
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
              child: CupertinoSearchTextField(
                controller: _query,
                placeholder: 'Search dishes or ingredients',
                onChanged: (_) => setState(() {}),
              ),
            ),
            SizedBox(
              height: 48,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
                children: [
                  if (hasMine) ...[
                    FilterPill(
                      label: 'My recipes',
                      on: _mine,
                      onTap: () => setState(() => _mine = !_mine),
                    ),
                    const SizedBox(width: 8),
                  ],
                  FilterPill(
                    label: 'High protein',
                    on: _protein,
                    onTap: () => setState(() => _protein = !_protein),
                  ),
                  const SizedBox(width: 8),
                  FilterPill(
                    label: '15 min or less',
                    on: _quick,
                    onTap: () => setState(() => _quick = !_quick),
                  ),
                  const SizedBox(width: 8),
                  FilterPill(
                    label: 'Vegetarian',
                    on: _veggie,
                    onTap: () => setState(() => _veggie = !_veggie),
                  ),
                ],
              ),
            ),
            Expanded(
              child: options.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(30),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'No recipe matches.',
                              style: TextStyle(fontSize: 15, color: secondary),
                            ),
                            CupertinoButton(
                              onPressed: _createOwn,
                              child: const Text('Create your own recipe'),
                            ),
                          ],
                        ),
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 6, 16, 16),
                      itemCount: options.length + 1,
                      itemBuilder: (context, i) {
                        if (i == options.length) {
                          return _CreateOwnCard(onTap: _createOwn);
                        }
                        final o = options[i];
                        final isCurrent = current?.recipeId == o.recipe.id;
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: AppCard(
                            onTap: () => _choose(o),
                            padding: const EdgeInsets.all(14),
                            child: Row(
                              children: [
                                RecipeMark(recipe: o.recipe, size: 46),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        o.recipe.name,
                                        style: TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.w700,
                                          color: CupertinoColors.label
                                              .resolveFrom(context),
                                        ),
                                      ),
                                      const SizedBox(height: 3),
                                      Text(
                                        '${o.kcal} kcal · ${o.protein} g protein'
                                        ' · ${o.recipe.minutes} min',
                                        style: TextStyle(
                                          fontSize: 13,
                                          color: secondary,
                                        ),
                                      ),
                                      if (isCurrent ||
                                          best.contains(o.recipe.id)) ...[
                                        const SizedBox(height: 6),
                                        Tag(
                                          isCurrent ? 'Current' : 'Best fit',
                                          color: isCurrent ? secondary : teal,
                                        ),
                                      ] else if (o.recipe.custom) ...[
                                        const SizedBox(height: 6),
                                        Tag('My recipe', color: secondary),
                                      ],
                                      if (o.recipe.recommended) ...[
                                        const SizedBox(height: 6),
                                        Tag('Recommended', color: teal),
                                      ],
                                    ],
                                  ),
                                ),
                                Text(
                                  portionLabel(o.portion),
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: secondary,
                                  ),
                                ),
                              ],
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

class _CreateOwnCard extends StatelessWidget {
  const _CreateOwnCard({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final accent = HealthColors.crimson.resolveFrom(context);
    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(CupertinoIcons.add, color: accent),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Create your own recipe',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: accent,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  'Your ingredients, calculated calories and protein',
                  style: TextStyle(
                    fontSize: 13,
                    color: CupertinoColors.secondaryLabel.resolveFrom(context),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Rețeta unei mese din plan: cantitățile exacte pentru porția
/// utilizatorului, pașii, condimentele, porția și persoanele.
Future<void> showRecipeDetail(
  BuildContext context, {
  required PlanStore plan,
  required SettingsStore settings,
  required DateTime day,
  required MealSlot slot,
  required DateTime today,
}) {
  return showCupertinoModalPopup<void>(
    context: context,
    builder: (context) => _RecipeDetail(
      plan: plan,
      settings: settings,
      day: day,
      slot: slot,
      today: today,
    ),
  );
}

class _RecipeDetail extends StatelessWidget {
  const _RecipeDetail({
    required this.plan,
    required this.settings,
    required this.day,
    required this.slot,
    required this.today,
  });

  final PlanStore plan;
  final SettingsStore settings;
  final DateTime day;
  final MealSlot slot;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final bg = CupertinoColors.systemGroupedBackground.resolveFrom(context);
    return Container(
      height: MediaQuery.sizeOf(context).height * 0.88,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
      ),
      child: ListenableBuilder(
        listenable: Listenable.merge([plan, settings]),
        builder: (context, _) {
          final meal = plan.mealsOn(day)[slot];
          final recipe = meal == null ? null : Recipes.byId[meal.recipeId];
          if (meal == null || recipe == null) {
            return Center(
              child: CupertinoButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Close'),
              ),
            );
          }
          return _body(context, meal, recipe);
        },
      ),
    );
  }

  Widget _body(BuildContext context, PlannedMeal meal, Recipe recipe) {
    final s = settings.value;
    final secondary = CupertinoColors.secondaryLabel.resolveFrom(context);
    final label = CupertinoColors.label.resolveFrom(context);
    final teal = HealthColors.teal.resolveFrom(context);
    final fit = DietPlanner.portionForSlot(recipe, slot, s.diet, s.calories);
    void haptic() {
      if (s.haptics) Haptics.selection();
    }

    final title = TextStyle(
      fontSize: 13,
      fontWeight: FontWeight.w700,
      letterSpacing: 0.5,
      color: secondary,
    );

    return SafeArea(
      top: false,
      child: Column(
        children: [
          const SheetHandle(),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
              children: [
                Text(
                  '${s.diet.labelOf(slot).toUpperCase()} · '
                  '${_dayTitle(day, today).toUpperCase()} · '
                  '${recipe.minutes} MIN',
                  style: title,
                ),
                const SizedBox(height: 4),
                Text(
                  recipe.name,
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.3,
                    color: label,
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    _Stat(value: '${meal.kcalOf(recipe)}', unit: 'kcal'),
                    _Stat(
                      value: '${meal.proteinOf(recipe)} g',
                      unit: 'protein',
                    ),
                    if (recipe.carbs + recipe.fat > 0) ...[
                      _Stat(
                        value: '${(recipe.carbs * meal.portion).round()} g',
                        unit: 'carbs',
                      ),
                      _Stat(
                        value: '${(recipe.fat * meal.portion).round()} g',
                        unit: 'fat',
                      ),
                    ] else
                      _Stat(value: '${recipe.minutes}', unit: 'min'),
                  ],
                ),
                if (recipe.custom)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: CupertinoButton(
                      padding: const EdgeInsets.only(top: 8),
                      minimumSize: const Size(0, 32),
                      onPressed: () => openRecipeEditor(
                        context,
                        existing: recipe,
                        plan: plan,
                      ),
                      child: const Text('Edit my recipe'),
                    ),
                  ),
                const SizedBox(height: 16),
                AppCard(
                  padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
                  child: Column(
                    children: [
                      _StepRow(
                        title: 'Your portion',
                        value: portionLabel(meal.portion),
                        hint: (meal.portion - fit).abs() < 0.01
                            ? 'Fits your ${thousands(s.calories)} kcal day'
                            : 'Suggested: ${portionLabel(fit)}',
                        onMinus: meal.portion <= PlannedMeal.minPortion
                            ? null
                            : () {
                                haptic();
                                plan.setPortion(day, slot, meal.portion - 0.1);
                              },
                        onPlus: meal.portion >= PlannedMeal.maxPortion
                            ? null
                            : () {
                                haptic();
                                plan.setPortion(day, slot, meal.portion + 0.1);
                              },
                        action: (meal.portion - fit).abs() < 0.01
                            ? null
                            : ('Fit', () => plan.setPortion(day, slot, fit)),
                      ),
                      Container(
                        height: 0.5,
                        margin: const EdgeInsets.symmetric(vertical: 6),
                        color: CupertinoColors.separator.resolveFrom(context),
                      ),
                      _StepRow(
                        title: 'Cooking for',
                        value:
                            '${meal.servings} ${meal.servings == 1 ? 'person' : 'people'}',
                        hint: meal.servings == 1
                            ? 'Just you'
                            : 'Others get a standard portion',
                        onMinus: meal.servings <= 1
                            ? null
                            : () {
                                haptic();
                                plan.setServings(day, slot, meal.servings - 1);
                              },
                        onPlus: meal.servings >= 12
                            ? null
                            : () {
                                haptic();
                                plan.setServings(day, slot, meal.servings + 1);
                              },
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Expanded(child: Text('INGREDIENTS', style: title)),
                    Text('For you', style: title),
                    if (meal.servings > 1) ...[
                      const SizedBox(width: 18),
                      SizedBox(
                        width: 64,
                        child: Text(
                          'To cook',
                          textAlign: TextAlign.right,
                          style: title,
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 6),
                AppCard(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 6,
                  ),
                  child: Column(
                    children: [
                      for (final ing in recipe.ingredients)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 7),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  ing.name,
                                  style: TextStyle(
                                    fontSize: 15.5,
                                    color: label,
                                  ),
                                ),
                              ),
                              Text(
                                formatIngredient(
                                  ing.amount * meal.portion,
                                  ing.unit,
                                ),
                                style: TextStyle(
                                  fontSize: 15.5,
                                  fontWeight: FontWeight.w600,
                                  color: label,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                              if (meal.servings > 1) ...[
                                const SizedBox(width: 18),
                                SizedBox(
                                  width: 64,
                                  child: Text(
                                    formatIngredient(
                                      ing.amount * meal.cookedPortions,
                                      ing.unit,
                                    ),
                                    textAlign: TextAlign.right,
                                    style: TextStyle(
                                      fontSize: 15,
                                      color: secondary,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
                if (recipe.spices.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Text(
                    'Spices, as you like: ${recipe.spices.join(', ')}.',
                    style: TextStyle(fontSize: 14, color: secondary),
                  ),
                ],
                if (recipe.steps.isNotEmpty) ...[
                  const SizedBox(height: 18),
                  Text('METHOD', style: title),
                  const SizedBox(height: 8),
                  for (final (i, step) in recipe.steps.indexed)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 24,
                            height: 24,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: teal.withValues(alpha: 0.14),
                            ),
                            child: Text(
                              '${i + 1}',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: teal,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              step,
                              style: TextStyle(
                                fontSize: 15.5,
                                height: 1.35,
                                color: label,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
                const SizedBox(height: 6),
                CupertinoButton(
                  onPressed: () async {
                    final ok = await showCupertinoDialog<bool>(
                      context: context,
                      builder: (context) => CupertinoAlertDialog(
                        title: const Text('Remove this meal?'),
                        content: Text(
                          'The ${s.diet.labelOf(slot).toLowerCase()} for '
                          '${_dayTitle(day, today)} becomes empty.',
                        ),
                        actions: [
                          CupertinoDialogAction(
                            onPressed: () => Navigator.pop(context, false),
                            child: const Text('Cancel'),
                          ),
                          CupertinoDialogAction(
                            isDestructiveAction: true,
                            onPressed: () => Navigator.pop(context, true),
                            child: const Text('Remove'),
                          ),
                        ],
                      ),
                    );
                    if (ok ?? false) {
                      await plan.removeMeal(day, slot);
                      if (context.mounted) Navigator.pop(context);
                    }
                  },
                  child: Text(
                    'Remove from plan',
                    style: TextStyle(
                      color: CupertinoColors.systemRed.resolveFrom(context),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: Row(
              children: [
                Expanded(
                  child: CupertinoButton.tinted(
                    borderRadius: BorderRadius.circular(14),
                    onPressed: () {
                      Navigator.pop(context);
                      showMealOptions(
                        context,
                        plan: plan,
                        settings: settings,
                        day: day,
                        slot: slot,
                        today: today,
                      );
                    },
                    child: const Text('Swap'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 2,
                  child: CupertinoButton(
                    color: meal.eaten
                        ? teal
                        : HealthColors.crimson.resolveFrom(context),
                    borderRadius: BorderRadius.circular(14),
                    onPressed: () {
                      if (s.haptics) Haptics.light();
                      plan.toggleEaten(day, slot);
                    },
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          meal.eaten
                              ? CupertinoIcons.checkmark_circle_fill
                              : CupertinoIcons.circle,
                          color: CupertinoColors.white,
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          meal.eaten ? 'Eaten' : 'Mark as eaten',
                          style: const TextStyle(
                            color: CupertinoColors.white,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.value, required this.unit});

  final String value;
  final String unit;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w700,
              color: CupertinoColors.label.resolveFrom(context),
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          Text(
            unit,
            style: TextStyle(
              fontSize: 13,
              color: CupertinoColors.secondaryLabel.resolveFrom(context),
            ),
          ),
        ],
      ),
    );
  }
}

class _StepRow extends StatelessWidget {
  const _StepRow({
    required this.title,
    required this.value,
    required this.hint,
    this.onMinus,
    this.onPlus,
    this.action,
  });

  final String title;
  final String value;
  final String hint;
  final VoidCallback? onMinus;
  final VoidCallback? onPlus;
  final (String, VoidCallback)? action;

  @override
  Widget build(BuildContext context) {
    final secondary = CupertinoColors.secondaryLabel.resolveFrom(context);
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontSize: 15.5,
                  color: CupertinoColors.label.resolveFrom(context),
                ),
              ),
              Text(hint, style: TextStyle(fontSize: 12.5, color: secondary)),
            ],
          ),
        ),
        if (action case (final text, final onTap))
          CupertinoButton(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            minimumSize: const Size(30, 30),
            onPressed: onTap,
            child: Text(text, style: const TextStyle(fontSize: 14)),
          ),
        CupertinoButton(
          padding: EdgeInsets.zero,
          minimumSize: const Size(34, 34),
          onPressed: onMinus,
          child: const Icon(CupertinoIcons.minus_circle, semanticLabel: 'Less'),
        ),
        SizedBox(
          width: 74,
          child: Text(
            value,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: CupertinoColors.label.resolveFrom(context),
            ),
          ),
        ),
        CupertinoButton(
          padding: EdgeInsets.zero,
          minimumSize: const Size(34, 34),
          onPressed: onPlus,
          child: const Icon(CupertinoIcons.plus_circle, semanticLabel: 'More'),
        ),
      ],
    );
  }
}
