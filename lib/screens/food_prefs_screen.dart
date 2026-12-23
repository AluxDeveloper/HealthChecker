import 'package:cupertino_ui/cupertino_ui.dart';

import '../data/food_allergens.dart';
import '../data/recipes.dart';
import '../models/allergen.dart';
import '../models/nutrition.dart';
import '../services/haptics.dart';
import '../services/my_kitchen.dart';
import '../services/plan_store.dart';
import '../services/settings_store.dart';
import '../theme/health.dart';
import '../widgets/flair.dart';

/// Deschide „What don’t you like?”: alergii și rețete de scos. Cu
/// [generating], butonul de jos duce mai departe la generarea planului.
/// Întoarce `true` dacă alegerile au fost salvate.
Future<bool> openFoodPrefs(
  BuildContext context, {
  required SettingsStore settings,
  required PlanStore plan,
  bool generating = false,
}) async {
  final saved = await Navigator.of(context, rootNavigator: true).push<bool>(
    CupertinoPageRoute<bool>(
      builder: (_) => FoodPrefsScreen(
        settings: settings,
        plan: plan,
        generating: generating,
      ),
    ),
  );
  return saved ?? false;
}

/// „Milk, Fish · 3 recipes removed”, pentru rândurile din setări.
String foodPrefsSummary() {
  final allergies = [
    for (final a in Allergen.values)
      if (Recipes.allergens.contains(a)) a.label,
  ];
  final removed = Recipes.hidden.where(Recipes.byId.containsKey).length;
  if (allergies.isEmpty && removed == 0) return 'Nothing excluded';
  return [
    if (allergies.isNotEmpty) allergies.join(', '),
    if (removed > 0) '$removed ${removed == 1 ? 'recipe' : 'recipes'} removed',
  ].join(' · ');
}

/// Grupele din listă: prânzul și cina au aceleași rețete.
enum _Group {
  breakfast('Breakfast', 'breakfasts', {MealSlot.breakfast}),
  main('Main meals', 'main meals', {MealSlot.lunch, MealSlot.dinner}),
  snack('Snacks', 'snacks', {MealSlot.snack});

  const _Group(this.label, this.plural, this.slots);

  final String label;
  final String plural;
  final Set<MealSlot> slots;

  bool has(Recipe r) => r.slots.any(slots.contains);
}

class FoodPrefsScreen extends StatefulWidget {
  const FoodPrefsScreen({
    super.key,
    required this.settings,
    required this.plan,
    this.generating = false,
  });

  final SettingsStore settings;
  final PlanStore plan;
  final bool generating;

  @override
  State<FoodPrefsScreen> createState() => _FoodPrefsScreenState();
}

class _FoodPrefsScreenState extends State<FoodPrefsScreen> {
  // Se salvează abia la butonul de jos; „Back” renunță la schimbări.
  late final Set<Allergen> _allergens = {...Recipes.allergens};
  late final Set<String> _hidden = {...Recipes.hidden};
  _Group _group = _Group.breakfast;
  bool _showAll = false;
  bool _busy = false;

  void _tick() {
    if (widget.settings.value.haptics) Haptics.selection();
  }

  bool _safe(Recipe r) => FoodAllergens.isSafe(r, _allergens);

  int _left(_Group g) => Recipes.all
      .where((r) => g.has(r) && !_hidden.contains(r.id) && _safe(r))
      .length;

  void _toggleAllergen(Allergen a) {
    _tick();
    setState(() {
      if (!_allergens.remove(a)) _allergens.add(a);
    });
  }

  void _toggleRecipe(Recipe r) {
    _tick();
    setState(() {
      if (!_hidden.remove(r.id)) _hidden.add(r.id);
    });
  }

  Future<void> _save() async {
    if (_busy) return;
    setState(() => _busy = true);
    await MyKitchen.saveFoodPrefs(allergens: _allergens, hidden: _hidden);
    // Mesele deja planificate cu un alergen nu trebuie să rămână în plan.
    await widget.plan.replaceUnsafeMeals(widget.settings.value);
    if (!mounted) return;
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final bg = CupertinoColors.systemGroupedBackground.resolveFrom(context);
    return CupertinoPageScaffold(
      backgroundColor: bg,
      navigationBar: CupertinoNavigationBar(
        backgroundColor: bg.withValues(alpha: 0.9),
        border: null,
        leading: CupertinoButton(
          padding: EdgeInsets.zero,
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Back'),
        ),
        middle: const Text('What don’t you like?'),
      ),
      child: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.only(bottom: 20),
                children: [_allergySection(context), ..._recipes(context)],
              ),
            ),
            _bottomBar(context),
          ],
        ),
      ),
    );
  }

  Widget _allergySection(BuildContext context) {
    return CupertinoListSection.insetGrouped(
      header: const Text('Allergies'),
      footer: _Note(
        _allergens.isEmpty
            ? 'Tap everything you are allergic to.'
            : 'Recipes with these ingredients are left out. The app cannot '
                  'check for traces, so always read the label. Your own '
                  'products are checked by name only.',
      ),
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final a in Allergen.values)
                FilterPill(
                  label: a.label,
                  on: _allergens.contains(a),
                  onTap: () => _toggleAllergen(a),
                ),
            ],
          ),
        ),
      ],
    );
  }

  List<Widget> _recipes(BuildContext context) {
    final accent = HealthColors.crimson.resolveFrom(context);
    final inGroup = Recipes.all.where(_group.has).toList();
    final shown = _showAll
        ? inGroup
        : inGroup.where((r) => r.recommended).toList();
    // Recomandatele primele, apoi alfabetic.
    shown.sort((a, b) {
      if (a.recommended != b.recommended) return a.recommended ? -1 : 1;
      return a.name.compareTo(b.name);
    });
    final more = inGroup.length - shown.length;
    return [
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
        child: SizedBox(
          width: double.infinity,
          child: CupertinoSlidingSegmentedControl<_Group>(
            groupValue: _group,
            onValueChanged: (g) {
              _tick();
              setState(() {
                _group = g ?? _Group.breakfast;
                _showAll = false;
              });
            },
            children: {for (final g in _Group.values) g: Text(g.label)},
          ),
        ),
      ),
      CupertinoListSection.insetGrouped(
        header: const Text('Tap the ones you don’t like'),
        children: [
          for (final r in shown) _tile(context, r),
          if (more > 0)
            CupertinoListTile(
              title: Text(
                'Show $more more ${_group.plural}',
                style: TextStyle(color: accent),
              ),
              trailing: Icon(
                CupertinoIcons.chevron_down,
                color: accent,
                size: 18,
              ),
              onTap: () => setState(() => _showAll = true),
            ),
        ],
      ),
    ];
  }

  Widget _tile(BuildContext context, Recipe r) {
    final secondary = CupertinoColors.secondaryLabel.resolveFrom(context);
    final safe = _safe(r);
    final on = safe && !_hidden.contains(r.id);
    final found = [
      for (final a in Allergen.values)
        if (_allergens.contains(a) && FoodAllergens.inRecipe(r).contains(a))
          a.label,
    ];
    final String detail;
    if (safe) {
      detail = r.ingredients.map((i) => i.name).join(', ');
    } else if (found.isEmpty) {
      detail = 'Has ingredients we can’t check';
    } else {
      detail = 'Contains: ${found.join(', ')}';
    }
    return Semantics(
      selected: on,
      child: CupertinoListTile(
        leading: Opacity(
          opacity: on ? 1 : 0.4,
          child: RecipeMark(recipe: r, size: 30),
        ),
        leadingSize: 30,
        title: Text(
          r.name,
          style: on
              ? null
              : TextStyle(
                  color: secondary,
                  decoration: TextDecoration.lineThrough,
                ),
        ),
        subtitle: Text(detail),
        trailing: Icon(
          on
              ? CupertinoIcons.checkmark_circle_fill
              : safe
              ? CupertinoIcons.circle
              : CupertinoIcons.nosign,
          color: on ? HealthColors.teal.resolveFrom(context) : secondary,
        ),
        onTap: safe ? () => _toggleRecipe(r) : null,
      ),
    );
  }

  Widget _bottomBar(BuildContext context) {
    final empty = [
      for (final g in _Group.values)
        if (_left(g) == 0) g.plural,
    ];
    final left = Recipes.all
        .where((r) => !_hidden.contains(r.id) && _safe(r))
        .length;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
      decoration: BoxDecoration(
        color: CupertinoColors.systemGroupedBackground.resolveFrom(context),
        border: Border(
          top: BorderSide(
            color: CupertinoColors.separator.resolveFrom(context),
            width: 0.5,
          ),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: double.infinity,
            child: CupertinoButton.filled(
              borderRadius: BorderRadius.circular(14),
              onPressed: _busy ? null : _save,
              child: Text(
                widget.generating ? 'Create my plan' : 'Save choices',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            empty.isEmpty
                ? '$left of ${Recipes.all.length} recipes can be planned'
                : 'No ${empty.join(' or ')} left. '
                      'Those meals will stay empty.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12.5,
              color: empty.isEmpty
                  ? CupertinoColors.secondaryLabel.resolveFrom(context)
                  : CupertinoColors.systemRed.resolveFrom(context),
            ),
          ),
        ],
      ),
    );
  }
}

class _Note extends StatelessWidget {
  const _Note(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: TextStyle(
      fontSize: 13,
      height: 1.35,
      color: CupertinoColors.secondaryLabel.resolveFrom(context),
    ),
  );
}
