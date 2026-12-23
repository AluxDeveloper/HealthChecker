import 'package:cupertino_ui/cupertino_ui.dart';

import '../data/recipes.dart';
import '../models/day.dart';
import '../models/meal_plan.dart';
import '../models/nutrition.dart';
import '../services/diet_planner.dart';
import '../services/haptics.dart';
import '../services/my_kitchen.dart';
import '../services/plan_store.dart';
import '../services/settings_store.dart';
import '../services/shopping_list.dart';
import '../theme/health.dart';
import '../widgets/flair.dart';
import '../widgets/sheets.dart';
import 'recipe_editor_screen.dart';

enum _Filter { all, recommended, breakfast, lunch, dinner, snack, mine }

extension on _Filter {
  String get label => switch (this) {
    _Filter.all => 'All',
    _Filter.recommended => 'Recommended',
    _Filter.breakfast => 'Breakfast',
    _Filter.lunch => 'Lunch',
    _Filter.dinner => 'Dinner',
    _Filter.snack => 'Snacks',
    _Filter.mine => 'My recipes',
  };

  bool matches(Recipe r) => switch (this) {
    _Filter.all => true,
    _Filter.recommended => r.recommended,
    _Filter.breakfast => r.slots.contains(MealSlot.breakfast),
    _Filter.lunch => r.slots.contains(MealSlot.lunch),
    _Filter.dinner => r.slots.contains(MealSlot.dinner),
    _Filter.snack => r.slots.contains(MealSlot.snack),
    _Filter.mine => r.custom,
  };
}

/// Toate rețetele: căutare, filtre pe mese, eliminare (cu restaurare) și
/// adăugare în plan. E un grup de sliver-e pentru ecranul Meals.
class RecipeLibrary extends StatefulWidget {
  const RecipeLibrary({
    super.key,
    required this.plan,
    required this.settings,
    required this.today,
    required this.onRemoved,
  });

  final PlanStore plan;
  final SettingsStore settings;
  final DateTime today;

  /// După eliminare: ecranul arată butonul de restaurare în colț.
  final ValueChanged<Recipe> onRemoved;

  @override
  State<RecipeLibrary> createState() => _RecipeLibraryState();
}

class _RecipeLibraryState extends State<RecipeLibrary> {
  final _query = TextEditingController();
  _Filter _filter = _Filter.all;

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  void _tick() {
    if (widget.settings.value.haptics) Haptics.selection();
  }

  Future<void> _remove(Recipe r) async {
    if (widget.settings.value.haptics) Haptics.light();
    await MyKitchen.hideRecipe(r.id);
    widget.onRemoved(r);
  }

  Future<void> _open(Recipe r) => showRecipePreview(
    context,
    recipe: r,
    plan: widget.plan,
    settings: widget.settings,
    today: widget.today,
    onRemove: () => _remove(r),
  );

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: Recipes.revision,
      builder: (context, _, _) => _build(context),
    );
  }

  Widget _build(BuildContext context) {
    final secondary = CupertinoColors.secondaryLabel.resolveFrom(context);
    final q = _query.text.trim().toLowerCase();
    final hasMine = Recipes.available.any((r) => r.custom);
    if (_filter == _Filter.mine && !hasMine) _filter = _Filter.all;
    final list =
        Recipes.available
            .where(_filter.matches)
            .where(
              (r) =>
                  q.isEmpty ||
                  r.name.toLowerCase().contains(q) ||
                  r.ingredients.any((i) => i.name.toLowerCase().contains(q)),
            )
            .toList()
          ..sort((a, b) {
            if (a.custom != b.custom) return a.custom ? -1 : 1;
            if (a.recommended != b.recommended) return a.recommended ? -1 : 1;
            return a.name.compareTo(b.name);
          });

    return SliverMainAxisGroup(
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: CupertinoSearchTextField(
              controller: _query,
              placeholder: 'Search recipes or ingredients',
              onChanged: (_) => setState(() {}),
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: SizedBox(
            height: 50,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
              children: [
                for (final f in _Filter.values)
                  if (f != _Filter.mine || hasMine)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: FilterPill(
                        label: f.label,
                        on: _filter == f,
                        onTap: () {
                          _tick();
                          setState(() => _filter = f);
                        },
                      ),
                    ),
              ],
            ),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          sliver: SliverToBoxAdapter(
            child: _NewRecipeCard(
              onTap: () => openRecipeEditor(context, plan: widget.plan),
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 4),
            child: Text(
              list.isEmpty
                  ? 'Nothing found.'
                  : '${list.length} ${list.length == 1 ? 'recipe' : 'recipes'}'
                        ' · tap one to see it or add it to your plan',
              style: TextStyle(fontSize: 13, color: secondary),
            ),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
          sliver: SliverList.separated(
            itemCount: list.length,
            separatorBuilder: (_, _) => const SizedBox(height: 8),
            itemBuilder: (context, i) => _RecipeRow(
              key: ValueKey(list[i].id),
              recipe: list[i],
              onTap: () => _open(list[i]),
              onRemove: () => _remove(list[i]),
            ),
          ),
        ),
      ],
    );
  }
}

class _NewRecipeCard extends StatelessWidget {
  const _NewRecipeCard({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final accent = HealthColors.crimson.resolveFrom(context);
    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.all(12),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(CupertinoIcons.add, color: accent),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Add your own recipe',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: accent,
                  ),
                ),
                Text(
                  'Calories and protein are calculated for you',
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

class _RecipeRow extends StatelessWidget {
  const _RecipeRow({
    super.key,
    required this.recipe,
    required this.onTap,
    required this.onRemove,
  });

  final Recipe recipe;
  final VoidCallback onTap;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final secondary = CupertinoColors.secondaryLabel.resolveFrom(context);
    final r = recipe;
    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
      child: Row(
        children: [
          RecipeMark(recipe: r, size: 44),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  r.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w600,
                    color: CupertinoColors.label.resolveFrom(context),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${r.kcal} kcal · ${r.protein} g protein · ${r.minutes} min',
                  style: TextStyle(fontSize: 13, color: secondary),
                ),
                const SizedBox(height: 2),
                Text(
                  [
                    for (final s in MealSlot.values)
                      if (r.slots.contains(s)) s.label,
                    if (r.custom) 'My recipe',
                  ].join(' · '),
                  style: TextStyle(fontSize: 12.5, color: secondary),
                ),
                if (r.recommended) ...[
                  const SizedBox(height: 5),
                  Tag(
                    'Recommended',
                    color: HealthColors.teal.resolveFrom(context),
                  ),
                ],
              ],
            ),
          ),
          CupertinoButton(
            padding: const EdgeInsets.all(8),
            minimumSize: const Size(44, 44),
            onPressed: onRemove,
            child: Icon(
              CupertinoIcons.minus_circle,
              color: secondary,
              semanticLabel: 'Remove ${r.name}',
            ),
          ),
        ],
      ),
    );
  }
}

/// Butonul din colț care apare după ce elimini o rețetă.
class RestorePill extends StatelessWidget {
  const RestorePill({super.key, required this.recipe, required this.onTap});

  final Recipe recipe;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final bg = CupertinoColors.label.resolveFrom(context);
    final fg = CupertinoColors.systemBackground.resolveFrom(context);
    return Semantics(
      button: true,
      excludeSemantics: true,
      label: 'Restore ${recipe.name}',
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(maxWidth: 260),
          padding: const EdgeInsets.fromLTRB(14, 10, 16, 10),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(22),
            boxShadow: const [
              BoxShadow(
                color: Color(0x33000000),
                blurRadius: 16,
                offset: Offset(0, 6),
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(CupertinoIcons.arrow_counterclockwise, size: 18, color: fg),
              const SizedBox(width: 8),
              Flexible(
                child: Text.rich(
                  TextSpan(
                    children: [
                      const TextSpan(
                        text: 'Restore ',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                      TextSpan(text: recipe.name),
                    ],
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 14.5, color: fg),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Rețetele eliminate ─────────────────────────────────────────────

/// Lista rețetelor eliminate, fiecare cu „Restore”.
Future<void> showRemovedRecipes(BuildContext context) {
  return showCupertinoModalPopup<void>(
    context: context,
    builder: (context) => const _RemovedSheet(),
  );
}

class _RemovedSheet extends StatelessWidget {
  const _RemovedSheet();

  @override
  Widget build(BuildContext context) {
    final bg = CupertinoColors.systemGroupedBackground.resolveFrom(context);
    final secondary = CupertinoColors.secondaryLabel.resolveFrom(context);
    return Container(
      height: MediaQuery.sizeOf(context).height * 0.7,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
      ),
      child: SafeArea(
        top: false,
        child: ValueListenableBuilder<int>(
          valueListenable: Recipes.revision,
          builder: (context, _, _) {
            final list = [for (final id in Recipes.hidden) ?Recipes.byId[id]]
              ..sort((a, b) => a.name.compareTo(b.name));
            return Column(
              children: [
                const SheetHandle(),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 8, 0),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Removed recipes',
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            color: CupertinoColors.label.resolveFrom(context),
                          ),
                        ),
                      ),
                      CupertinoButton(
                        onPressed: () => Navigator.pop(context),
                        child: const Text('Done'),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 4),
                  child: Text(
                    'They are not used in new plans. Restore any of them '
                    'whenever you like.',
                    style: TextStyle(fontSize: 13.5, color: secondary),
                  ),
                ),
                Expanded(
                  child: list.isEmpty
                      ? Center(
                          child: Text(
                            'Nothing removed.',
                            style: TextStyle(fontSize: 15, color: secondary),
                          ),
                        )
                      : ListView(
                          padding: const EdgeInsets.only(bottom: 20),
                          children: [
                            CupertinoListSection.insetGrouped(
                              children: [
                                for (final r in list)
                                  CupertinoListTile(
                                    leading: RecipeMark(recipe: r, size: 30),
                                    leadingSize: 30,
                                    title: Text(r.name),
                                    subtitle: Text(
                                      '${r.kcal} kcal · ${r.protein} g protein',
                                    ),
                                    trailing: CupertinoButton(
                                      padding: EdgeInsets.zero,
                                      onPressed: () =>
                                          MyKitchen.restoreRecipe(r.id),
                                      child: const Text('Restore'),
                                    ),
                                  ),
                              ],
                            ),
                            if (list.length > 1)
                              CupertinoButton(
                                onPressed: MyKitchen.restoreAll,
                                child: Text('Restore all ${list.length}'),
                              ),
                          ],
                        ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

// ── Previzualizarea unei rețete ────────────────────────────────────

/// O rețetă din bibliotecă: valori, ingrediente, pași, plus „Add to plan”
/// și „Remove”.
Future<void> showRecipePreview(
  BuildContext context, {
  required Recipe recipe,
  required PlanStore plan,
  required SettingsStore settings,
  required DateTime today,
  required VoidCallback onRemove,
}) {
  return showCupertinoModalPopup<void>(
    context: context,
    builder: (_) => _RecipePreview(
      recipe: recipe,
      plan: plan,
      settings: settings,
      today: today,
      onRemove: onRemove,
    ),
  );
}

class _RecipePreview extends StatelessWidget {
  const _RecipePreview({
    required this.recipe,
    required this.plan,
    required this.settings,
    required this.today,
    required this.onRemove,
  });

  final Recipe recipe;
  final PlanStore plan;
  final SettingsStore settings;
  final DateTime today;
  final VoidCallback onRemove;

  String _dayName(int offset) => switch (offset) {
    0 => 'Today',
    1 => 'Tomorrow',
    _ => () {
      final d = addDays(today, offset);
      return '${weekdayNames[d.weekday - 1]} ${d.day}';
    }(),
  };

  Future<void> _addToPlan(BuildContext context, Recipe r) async {
    final s = settings.value;
    final offset = await showCupertinoModalPopup<int>(
      context: context,
      builder: (context) => CupertinoActionSheet(
        title: Text('Add “${r.name}” to'),
        actions: [
          for (var i = 0; i < 7; i++)
            CupertinoActionSheetAction(
              onPressed: () => Navigator.pop(context, i),
              child: Text(_dayName(i)),
            ),
        ],
        cancelButton: CupertinoActionSheetAction(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
      ),
    );
    if (offset == null || !context.mounted) return;
    final slots = [
      for (final slot in MealSlot.values)
        if (r.slots.contains(slot)) slot,
    ];
    var slot = slots.length == 1 ? slots.single : null;
    slot ??= await showCupertinoModalPopup<MealSlot>(
      context: context,
      builder: (context) => CupertinoActionSheet(
        title: Text(_dayName(offset)),
        actions: [
          for (final sl in slots)
            CupertinoActionSheetAction(
              onPressed: () => Navigator.pop(context, sl),
              child: Text(s.diet.labelOf(sl)),
            ),
        ],
        cancelButton: CupertinoActionSheetAction(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
      ),
    );
    if (slot == null || !context.mounted) return;
    final day = addDays(today, offset);
    await plan.setMeal(
      day,
      slot,
      PlannedMeal(
        recipeId: r.id,
        servings: s.household,
        portion: DietPlanner.portionForSlot(r, slot, s.diet, s.calories),
      ),
    );
    if (s.haptics) Haptics.light();
    if (!context.mounted) return;
    showToast(
      context,
      'Added to ${_dayName(offset)} · ${s.diet.labelOf(slot)}',
    );
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final bg = CupertinoColors.systemGroupedBackground.resolveFrom(context);
    final secondary = CupertinoColors.secondaryLabel.resolveFrom(context);
    final label = CupertinoColors.label.resolveFrom(context);
    final title = TextStyle(
      fontSize: 13,
      fontWeight: FontWeight.w700,
      letterSpacing: 0.5,
      color: secondary,
    );
    return Container(
      height: MediaQuery.sizeOf(context).height * 0.86,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
      ),
      child: ValueListenableBuilder<int>(
        valueListenable: Recipes.revision,
        builder: (context, _, _) {
          final r = Recipes.byId[recipe.id] ?? recipe;
          Widget stat(String value, String unit) => Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value,
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    color: label,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                Text(unit, style: TextStyle(fontSize: 13, color: secondary)),
              ],
            ),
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
                        [
                          for (final s in MealSlot.values)
                            if (r.slots.contains(s)) s.label.toUpperCase(),
                          '${r.minutes} MIN',
                        ].join(' · '),
                        style: title,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        r.name,
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.3,
                          color: label,
                        ),
                      ),
                      if (r.recommended)
                        Align(
                          alignment: Alignment.centerLeft,
                          child: Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Tag(
                              'Recommended',
                              color: HealthColors.teal.resolveFrom(context),
                            ),
                          ),
                        ),
                      if (r.custom)
                        Align(
                          alignment: Alignment.centerLeft,
                          child: CupertinoButton(
                            padding: const EdgeInsets.only(top: 6),
                            minimumSize: const Size(0, 30),
                            onPressed: () => openRecipeEditor(
                              context,
                              existing: r,
                              plan: plan,
                            ),
                            child: const Text('Edit my recipe'),
                          ),
                        ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          stat('${r.kcal}', 'kcal'),
                          stat('${r.protein} g', 'protein'),
                          if (r.carbs + r.fat > 0) ...[
                            stat('${r.carbs} g', 'carbs'),
                            stat('${r.fat} g', 'fat'),
                          ],
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Standard portion. In your plan it is adjusted to '
                        'your calories.',
                        style: TextStyle(fontSize: 13, color: secondary),
                      ),
                      const SizedBox(height: 18),
                      Text('INGREDIENTS', style: title),
                      const SizedBox(height: 6),
                      AppCard(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 6,
                        ),
                        child: Column(
                          children: [
                            for (final ing in r.ingredients)
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 7,
                                ),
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
                                      formatIngredient(ing.amount, ing.unit),
                                      style: TextStyle(
                                        fontSize: 15,
                                        color: secondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ),
                      if (r.spices.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Text(
                          'Spices, as you like: ${r.spices.join(', ')}',
                          style: TextStyle(fontSize: 13.5, color: secondary),
                        ),
                      ],
                      if (r.steps.isNotEmpty) ...[
                        const SizedBox(height: 18),
                        Text('METHOD', style: title),
                        const SizedBox(height: 6),
                        for (final (i, step) in r.steps.indexed)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                SizedBox(
                                  width: 26,
                                  child: Text(
                                    '${i + 1}.',
                                    style: TextStyle(
                                      fontSize: 15.5,
                                      fontWeight: FontWeight.w700,
                                      color: HealthColors.crimson.resolveFrom(
                                        context,
                                      ),
                                    ),
                                  ),
                                ),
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
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
                  child: Row(
                    children: [
                      Expanded(
                        child: CupertinoButton.tinted(
                          borderRadius: BorderRadius.circular(14),
                          onPressed: () {
                            Navigator.pop(context);
                            onRemove();
                          },
                          child: const Text('Remove'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        flex: 2,
                        child: CupertinoButton.filled(
                          borderRadius: BorderRadius.circular(14),
                          onPressed: () => _addToPlan(context, r),
                          child: const Text(
                            'Add to plan',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
