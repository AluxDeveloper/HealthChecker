import 'package:cupertino_ui/cupertino_ui.dart';

import '../data/foods.dart';
import '../models/food.dart';
import '../models/nutrition.dart';
import '../services/haptics.dart';
import '../services/my_kitchen.dart';
import '../services/plan_store.dart';
import '../theme/health.dart';
import '../widgets/flair.dart';
import 'food_picker.dart';

/// Creează sau modifică o rețetă proprie. Întoarce rețeta salvată.
Future<Recipe?> openRecipeEditor(
  BuildContext context, {
  Recipe? existing,
  MealSlot? slot,
  PlanStore? plan,
}) {
  return Navigator.of(context, rootNavigator: true).push(
    CupertinoPageRoute<Recipe>(
      fullscreenDialog: true,
      builder: (_) =>
          RecipeEditorScreen(existing: existing, slot: slot, plan: plan),
    ),
  );
}

class RecipeEditorScreen extends StatefulWidget {
  const RecipeEditorScreen({super.key, this.existing, this.slot, this.plan});

  final Recipe? existing;

  /// Masa bifată de la început (când vii din alternativele unei mese).
  final MealSlot? slot;
  final PlanStore? plan;

  @override
  State<RecipeEditorScreen> createState() => _RecipeEditorScreenState();
}

class _RecipeEditorScreenState extends State<RecipeEditorScreen> {
  late final Recipe? _e = widget.existing;
  late final _name = TextEditingController(text: _e?.name ?? '');
  late final _steps = TextEditingController(text: _e?.steps.join('\n') ?? '');
  late final Set<MealSlot> _slots = {
    ...?_e?.slots,
    if (_e == null && widget.slot != null) widget.slot!,
  };
  late final List<Ingredient> _items = [...?_e?.ingredients];
  late int _minutes = _e?.minutes ?? 15;
  late bool _veggie =
      _e?.tags.any((t) => t == 'veggie' || t == 'vegan') ?? false;
  int _portions = 1;
  bool _tried = false;
  bool _busy = false;

  static const maxPortions = 12;

  @override
  void dispose() {
    _name.dispose();
    _steps.dispose();
    super.dispose();
  }

  Nutrients get _total => Foods.ofIngredients(_items);
  Nutrients get _perPortion => _total * (1 / _portions);

  String? get _problem {
    if (_name.text.trim().isEmpty) return 'Give the recipe a name.';
    if (_slots.isEmpty) return 'Choose at least one meal.';
    if (_items.isEmpty) return 'Add at least one ingredient.';
    final kcal = _perPortion.kcal;
    if (kcal < 20) return 'The ingredients have almost no calories.';
    if (kcal > 2000) {
      return 'Over 2,000 kcal per portion. Is the number of portions right?';
    }
    return null;
  }

  void _tick() {
    Haptics.selection();
  }

  Future<void> _add() async {
    final food = await pickFood(context);
    if (food == null || !mounted) return;
    final r = await askAmount(context, food);
    if (r is! AmountSet || !mounted) return;
    _tick();
    setState(() {
      final i = _items.indexWhere(
        (x) => x.name.toLowerCase() == food.name.toLowerCase(),
      );
      if (i >= 0 && _items[i].unit == food.unit) {
        // Același aliment de două ori: se adună.
        _items[i] = Foods.ingredient(food, _items[i].amount + r.amount);
      } else {
        _items.add(Foods.ingredient(food, r.amount));
      }
    });
  }

  Future<void> _edit(int index) async {
    final ing = _items[index];
    final food = Foods.find(ing.name);
    if (food == null) {
      // Produs șters: îl poți doar scoate.
      final remove = await showCupertinoDialog<bool>(
        context: context,
        builder: (context) => CupertinoAlertDialog(
          title: Text(ing.name),
          content: const Text(
            'This product was deleted, so it has no nutrition values.',
          ),
          actions: [
            CupertinoDialogAction(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Keep'),
            ),
            CupertinoDialogAction(
              isDestructiveAction: true,
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Remove'),
            ),
          ],
        ),
      );
      if (remove ?? false) setState(() => _items.removeAt(index));
      return;
    }
    final amount = ing.unit == food.unit ? ing.amount : food.defaultAmount;
    final r = await askAmount(context, food, initial: amount, canRemove: true);
    if (!mounted) return;
    switch (r) {
      case AmountSet(:final amount):
        setState(() => _items[index] = Foods.ingredient(food, amount));
      case AmountRemoved():
        setState(() => _items.removeAt(index));
      case null:
        break;
    }
  }

  Future<void> _save() async {
    setState(() => _tried = true);
    if (_problem != null || _busy) return;
    _busy = true;
    double round(double v) => (v * 100).round() / 100;
    final recipe = Recipe(
      id: _e?.id ?? MyKitchen.newRecipeId(_name.text),
      name: _name.text.trim(),
      slots: {
        for (final s in MealSlot.values)
          if (_slots.contains(s)) s,
      },
      minutes: _minutes,
      kcal: 1,
      protein: 0,
      ingredients: [
        for (final i in _items)
          Ingredient(i.name, round(i.amount / _portions), i.unit, i.aisle),
      ],
      tags: [
        if (_veggie) 'veggie',
        if (_perPortion.protein >= 20) 'high protein',
      ],
      steps: [
        for (final l in _steps.text.split('\n'))
          if (l.trim().isNotEmpty) l.trim(),
      ],
      spices: _e?.spices ?? const [],
    );
    final saved = await MyKitchen.saveRecipe(recipe);
    Haptics.light();
    if (mounted) Navigator.pop(context, saved);
  }

  Future<void> _delete() async {
    final e = _e;
    if (e == null) return;
    final ok = await showCupertinoDialog<bool>(
      context: context,
      builder: (context) => CupertinoAlertDialog(
        title: Text('Delete “${e.name}”?'),
        content: const Text(
          'It is also removed from upcoming meals in your plan. '
          'Meals you already ate stay in your history.',
        ),
        actions: [
          CupertinoDialogAction(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          CupertinoDialogAction(
            isDestructiveAction: true,
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (!(ok ?? false)) return;
    await widget.plan?.removeRecipe(e.id);
    await MyKitchen.deleteRecipe(e.id);
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final bg = CupertinoColors.systemGroupedBackground.resolveFrom(context);
    final secondary = CupertinoColors.secondaryLabel.resolveFrom(context);
    final accent = HealthColors.crimson.resolveFrom(context);
    final problem = _tried ? _problem : null;
    final unknown = _items.where((i) => Foods.find(i.name) == null).length;

    return CupertinoPageScaffold(
      backgroundColor: bg,
      navigationBar: CupertinoNavigationBar(
        backgroundColor: bg.withValues(alpha: 0.9),
        border: null,
        leading: CupertinoButton(
          padding: EdgeInsets.zero,
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        middle: Text(_e == null ? 'New recipe' : 'Edit recipe'),
        trailing: CupertinoButton(
          padding: EdgeInsets.zero,
          onPressed: _save,
          child: const Text(
            'Save',
            style: TextStyle(fontWeight: FontWeight.w600),
          ),
        ),
      ),
      child: SafeArea(
        child: ListView(
          padding: const EdgeInsets.only(bottom: 30),
          children: [
            CupertinoListSection.insetGrouped(
              header: const Text('Recipe'),
              children: [
                CupertinoTextField(
                  controller: _name,
                  placeholder: 'Name, e.g. Mum’s chicken soup',
                  autofocus: _e == null,
                  maxLength: MyKitchen.maxNameLength,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: null,
                  padding: const EdgeInsets.all(14),
                  onChanged: (_) => setState(() {}),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 6, 14, 12),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final s in MealSlot.values)
                        FilterPill(
                          label: s.label,
                          on: _slots.contains(s),
                          onTap: () {
                            _tick();
                            setState(
                              () => _slots.contains(s)
                                  ? _slots.remove(s)
                                  : _slots.add(s),
                            );
                          },
                        ),
                    ],
                  ),
                ),
              ],
            ),
            _NutritionCard(
              perPortion: _perPortion,
              total: _total,
              portions: _portions,
              incomplete: unknown > 0,
            ),
            CupertinoListSection.insetGrouped(
              header: Text(
                _portions == 1
                    ? 'Ingredients · 1 portion'
                    : 'Ingredients · whole recipe, $_portions portions',
              ),
              children: [
                for (final (i, ing) in _items.indexed)
                  CupertinoListTile(
                    title: Text(ing.name),
                    subtitle: Text(
                      Foods.find(ing.name) == null
                          ? 'No nutrition values'
                          : ingredientLine(ing),
                    ),
                    trailing: Icon(
                      CupertinoIcons.pencil,
                      size: 18,
                      color: secondary,
                    ),
                    onTap: () => _edit(i),
                  ),
                CupertinoListTile(
                  leading: Icon(CupertinoIcons.plus_circle_fill, color: accent),
                  title: Text(
                    'Add ingredient',
                    style: TextStyle(color: accent),
                  ),
                  onTap: _add,
                ),
              ],
            ),
            CupertinoListSection.insetGrouped(
              header: const Text('Details'),
              children: [
                _StepperTile(
                  title: 'Makes',
                  value: _portions == 1 ? '1 portion' : '$_portions portions',
                  onMinus: _portions <= 1
                      ? null
                      : () => setState(() => _portions--),
                  onPlus: _portions >= maxPortions
                      ? null
                      : () => setState(() => _portions++),
                ),
                _StepperTile(
                  title: 'Prep time',
                  value: '$_minutes min',
                  onMinus: _minutes <= 5
                      ? null
                      : () => setState(() => _minutes -= 5),
                  onPlus: _minutes >= 240
                      ? null
                      : () => setState(() => _minutes += 5),
                ),
                CupertinoListTile(
                  title: const Text('Vegetarian'),
                  trailing: CupertinoSwitch(
                    value: _veggie,
                    onChanged: (v) => setState(() => _veggie = v),
                  ),
                ),
              ],
            ),
            if (_portions > 1)
              Padding(
                padding: const EdgeInsets.fromLTRB(32, 0, 32, 8),
                child: Text(
                  'Enter the amounts for the whole pot. They are divided '
                  'into $_portions portions when you save.',
                  style: TextStyle(fontSize: 13, color: secondary),
                ),
              ),
            CupertinoListSection.insetGrouped(
              header: const Text('Method (optional)'),
              children: [
                CupertinoTextField(
                  controller: _steps,
                  placeholder: 'One step per line',
                  minLines: 3,
                  maxLines: 10,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: null,
                  padding: const EdgeInsets.all(14),
                ),
              ],
            ),
            if (problem != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(32, 0, 32, 10),
                child: Text(
                  problem,
                  style: TextStyle(
                    fontSize: 14,
                    color: CupertinoColors.systemRed.resolveFrom(context),
                  ),
                ),
              ),
            if (_e != null)
              CupertinoListSection.insetGrouped(
                children: [
                  CupertinoListTile(
                    title: Text(
                      'Delete recipe',
                      style: TextStyle(
                        color: CupertinoColors.systemRed.resolveFrom(context),
                      ),
                    ),
                    onTap: _delete,
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

class _NutritionCard extends StatelessWidget {
  const _NutritionCard({
    required this.perPortion,
    required this.total,
    required this.portions,
    required this.incomplete,
  });

  final Nutrients perPortion;
  final Nutrients total;
  final int portions;
  final bool incomplete;

  @override
  Widget build(BuildContext context) {
    final secondary = CupertinoColors.secondaryLabel.resolveFrom(context);
    final label = CupertinoColors.label.resolveFrom(context);
    Widget stat(String value, String unit, Color color) => Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: color,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          Text(unit, style: TextStyle(fontSize: 12.5, color: secondary)),
        ],
      ),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
      child: AppCard(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'PER PORTION · CALCULATED',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.5,
                color: secondary,
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                stat('${perPortion.kcal.round()}', 'kcal', label),
                stat(
                  '${numText(perPortion.protein)} g',
                  'protein',
                  HealthColors.crimson.resolveFrom(context),
                ),
                stat('${numText(perPortion.carbs)} g', 'carbs', label),
                stat('${numText(perPortion.fat)} g', 'fat', label),
              ],
            ),
            if (portions > 1 || incomplete) ...[
              const SizedBox(height: 8),
              Text(
                [
                  if (portions > 1) 'Whole recipe: ${total.kcal.round()} kcal',
                  if (incomplete) 'Some ingredients have no values',
                ].join(' · '),
                style: TextStyle(fontSize: 13, color: secondary),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _StepperTile extends StatelessWidget {
  const _StepperTile({
    required this.title,
    required this.value,
    required this.onMinus,
    required this.onPlus,
  });

  final String title;
  final String value;
  final VoidCallback? onMinus;
  final VoidCallback? onPlus;

  @override
  Widget build(BuildContext context) {
    return CupertinoListTile(
      title: Text(title),
      additionalInfo: Text(value),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          CupertinoButton(
            padding: EdgeInsets.zero,
            minimumSize: const Size(34, 34),
            onPressed: onMinus,
            child: Icon(
              CupertinoIcons.minus_circle,
              semanticLabel: 'Less $title',
            ),
          ),
          CupertinoButton(
            padding: EdgeInsets.zero,
            minimumSize: const Size(34, 34),
            onPressed: onPlus,
            child: Icon(
              CupertinoIcons.plus_circle,
              semanticLabel: 'More $title',
            ),
          ),
        ],
      ),
    );
  }
}
