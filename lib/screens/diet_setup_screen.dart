import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';

import '../data/recipes.dart';
import '../models/diet.dart';
import '../models/nutrition.dart';
import '../models/settings.dart';
import '../services/my_kitchen.dart';
import '../services/plan_store.dart';
import '../services/settings_store.dart';
import '../theme/health.dart';
import '../widgets/flair.dart';
import '../widgets/sheets.dart';
import 'body_profile_screen.dart';
import 'food_prefs_screen.dart';
import 'recipe_editor_screen.dart';
import '../services/haptics.dart';
import '../widgets/glass.dart';

/// Ce s-a întâmplat în ecranul de configurare.
enum DietSetupResult { generated, saved }

/// Deschide configurarea planului de mese (post, mese pe zi, mic-dejun,
/// proteine, calorii). Întoarce `generated` dacă a generat un plan nou.
Future<DietSetupResult?> openDietSetup(
  BuildContext context, {
  required SettingsStore settings,
  required PlanStore plan,
}) {
  return Navigator.of(context, rootNavigator: true).push(
    CupertinoPageRoute<DietSetupResult>(
      fullscreenDialog: true,
      builder: (_) => DietSetupScreen(settings: settings, plan: plan),
    ),
  );
}

class DietSetupScreen extends StatefulWidget {
  const DietSetupScreen({
    super.key,
    required this.settings,
    required this.plan,
  });

  final SettingsStore settings;
  final PlanStore plan;

  @override
  State<DietSetupScreen> createState() => _DietSetupScreenState();
}

class _DietSetupScreenState extends State<DietSetupScreen> {
  late DietPrefs _diet = widget.settings.value.diet;
  late int _protein = _snapProtein(widget.settings.value.proteinGoal);
  late final _kcal = TextEditingController(
    text: '${widget.settings.value.calories}',
  );
  bool _busy = false;
  bool _allBreakfasts = false;

  AppSettings get _s => widget.settings.value;
  bool get _haptics => _s.haptics;

  static int _snapProtein(int g) => NutritionModel.proteinSteps.reduce(
    (a, b) => (a - g).abs() <= (b - g).abs() ? a : b,
  );

  @override
  void dispose() {
    _kcal.dispose();
    super.dispose();
  }

  void _tick() {
    if (_haptics) Haptics.selection();
  }

  int? get _kcalValue {
    final v = int.tryParse(_kcal.text.trim());
    if (v == null ||
        v < NutritionModel.minCalories ||
        v > NutritionModel.maxCalories) {
      return null;
    }
    return v;
  }

  void _setDiet(DietPrefs d) {
    _tick();
    setState(() => _diet = d.normalized());
  }

  /// Salvează alegerile în setări. Caloriile egale cu recomandarea rămân
  /// „automate”, ca să urmeze profilul dacă acesta se schimbă.
  Future<AppSettings> _save() async {
    final kcal = _kcalValue!;
    final recommended = _s.recommendedCalories;
    await widget.settings.update(
      (s) => s.copyWith(
        diet: _diet,
        proteinGoal: _protein,
        calorieTarget: () => kcal == recommended ? null : kcal,
      ),
    );
    return widget.settings.value;
  }

  Future<void> _generate() async {
    if (_kcalValue == null || _busy) return;
    // Prima dată întrebăm ce nu-i place și ce alergii are.
    if (!MyKitchen.foodPrefsReviewed) {
      final ok = await _openFoodPrefs(generating: true);
      if (!ok || !mounted) return;
    }
    if (widget.plan.plannedMeals() > 0) {
      final ok = await showCupertinoDialog<bool>(
        context: context,
        builder: (context) => CupertinoAlertDialog(
          title: const Text('Replace your plan?'),
          content: const Text(
            'The next 7 days are planned again. Meals you already ate stay.',
          ),
          actions: [
            CupertinoDialogAction(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            CupertinoDialogAction(
              isDefaultAction: true,
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Replace'),
            ),
          ],
        ),
      );
      if (!(ok ?? false)) return;
    }
    setState(() => _busy = true);
    if (_haptics) Haptics.medium();
    final s = await _save();
    await widget.plan.generateWeek(s);
    if (!mounted) return;
    Navigator.of(context).pop(DietSetupResult.generated);
  }

  Future<bool> _openFoodPrefs({bool generating = false}) async {
    final saved = await openFoodPrefs(
      context,
      settings: widget.settings,
      plan: widget.plan,
      generating: generating,
    );
    if (!mounted) return saved;
    // Micul-dejun preferat a fost scos: revenim la „No preference”.
    final gone = !Recipes.available.any((r) => r.id == _diet.breakfastId);
    setState(() {
      if (gone) _diet = _diet.copyWith(breakfastId: () => null);
    });
    return saved;
  }

  Future<void> _saveOnly() async {
    if (_kcalValue == null || _busy) return;
    setState(() => _busy = true);
    final s = await _save();
    // Porțiile planului existent urmează noile calorii.
    await widget.plan.refitPortions(s);
    if (!mounted) return;
    Navigator.of(context).pop(DietSetupResult.saved);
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
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        middle: const Text('Meal plan'),
      ),
      child: ListenableBuilder(
        listenable: widget.settings,
        builder: (context, _) => SafeArea(
          child: Column(
            children: [
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.only(bottom: 20),
                  children: [
                    _fastingSection(context),
                    _structureSection(context),
                    _foodPrefsSection(context),
                    if (_diet.structure.slots.contains(MealSlot.breakfast))
                      _breakfastSection(context),
                    _proteinSection(context),
                    _caloriesSection(context),
                  ],
                ),
              ),
              _bottomBar(context),
            ],
          ),
        ),
      ),
    );
  }

  // ── 1. Post intermitent ─────────────────────────────────────────

  Widget _fastingSection(BuildContext context) {
    final secondary = CupertinoColors.secondaryLabel.resolveFrom(context);
    String hh(int h) => '${(h % 24).toString().padLeft(2, '0')}:00';
    return CupertinoListSection.insetGrouped(
      header: const Text('Intermittent fasting'),
      footer: _diet.fasting
          ? _Footer(
              'You eat between ${hh(_diet.windowStart)} and '
              '${hh(_diet.windowEnd)} and fast the other '
              '${24 - _diet.window.eatingHours} hours.',
            )
          : null,
      children: [
        CupertinoListTile(
          title: const Text('Intermittent fasting'),
          subtitle: const Text('Eat only inside a daily time window'),
          trailing: CupertinoSwitch(
            value: _diet.fasting,
            onChanged: (v) => _setDiet(_diet.copyWith(fasting: v)),
          ),
        ),
        if (_diet.fasting) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
            child: SizedBox(
              width: double.infinity,
              child: GlassSegmentedControl<FastingWindow>(
                groupValue: _diet.window,
                onValueChanged: (v) =>
                    _setDiet(_diet.copyWith(window: v ?? FastingWindow.w16)),
                children: {
                  for (final w in FastingWindow.values) w: Text(w.label),
                },
              ),
            ),
          ),
          CupertinoListTile(
            title: const Text('First meal at'),
            additionalInfo: Text(hh(_diet.windowStart)),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                CupertinoButton(
                  padding: EdgeInsets.zero,
                  minimumSize: const Size(34, 34),
                  onPressed: _diet.windowStart <= 6
                      ? null
                      : () => _setDiet(
                          _diet.copyWith(windowStart: _diet.windowStart - 1),
                        ),
                  child: const Icon(
                    CupertinoIcons.minus_circle,
                    semanticLabel: 'Earlier',
                  ),
                ),
                CupertinoButton(
                  padding: EdgeInsets.zero,
                  minimumSize: const Size(34, 34),
                  onPressed: _diet.windowStart >= 14
                      ? null
                      : () => _setDiet(
                          _diet.copyWith(windowStart: _diet.windowStart + 1),
                        ),
                  child: Icon(
                    CupertinoIcons.plus_circle,
                    semanticLabel: 'Later',
                    color: _diet.windowStart >= 14 ? secondary : null,
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  // ── 2. Mese pe zi ──────────────────────────────────────────────

  Widget _structureSection(BuildContext context) {
    final accent = HealthColors.crimson.resolveFrom(context);
    return CupertinoListSection.insetGrouped(
      header: const Text('Meals per day'),
      children: [
        for (final st in MealStructureInfo.available(fasting: _diet.fasting))
          CupertinoListTile(
            title: Text(st.label),
            subtitle: Text(st.description, maxLines: 2),
            trailing: st == _diet.structure
                ? Icon(CupertinoIcons.checkmark_alt, color: accent)
                : null,
            onTap: () => _setDiet(_diet.copyWith(structure: st)),
          ),
      ],
    );
  }

  Widget _foodPrefsSection(BuildContext context) {
    return CupertinoListSection.insetGrouped(
      children: [
        CupertinoListTile(
          title: const Text('Allergies & dislikes'),
          subtitle: Text(foodPrefsSummary()),
          trailing: const CupertinoListTileChevron(),
          onTap: _openFoodPrefs,
        ),
      ],
    );
  }

  // ── 3. Micul-dejun preferat ─────────────────────────────────────

  Widget _breakfastSection(BuildContext context) {
    final accent = HealthColors.crimson.resolveFrom(context);
    final all = Recipes.forSlot(MealSlot.breakfast)
      ..sort((a, b) => (a.custom ? 0 : 1).compareTo(b.custom ? 0 : 1));
    const preview = 7;
    final options = _allBreakfasts || all.length <= preview + 1
        ? all
        : [
            ...all.take(preview),
            // Alegerea curentă rămâne vizibilă chiar dacă e mai jos.
            ...all.skip(preview).where((r) => r.id == _diet.breakfastId),
          ];
    final hidden = all.length - options.length;
    Widget? check(bool on) =>
        on ? Icon(CupertinoIcons.checkmark_alt, color: accent) : null;
    return CupertinoListSection.insetGrouped(
      header: const Text('Preferred breakfast'),
      footer: const _Footer(
        'Pick one and it is planned every day. You can still change any '
        'single day later.',
      ),
      children: [
        CupertinoListTile(
          title: const Text('No preference'),
          subtitle: const Text('A different breakfast every day'),
          trailing: check(_diet.breakfastId == null),
          onTap: () => _setDiet(_diet.copyWith(breakfastId: () => null)),
        ),
        for (final r in options)
          CupertinoListTile(
            leading: RecipeMark(recipe: r, size: 30),
            leadingSize: 30,
            title: Text(r.name),
            subtitle: Text(
              '${r.kcal} kcal · ${r.protein} g protein'
              '${r.custom ? ' · my recipe' : ''}',
            ),
            trailing: check(_diet.breakfastId == r.id),
            onTap: () => _setDiet(_diet.copyWith(breakfastId: () => r.id)),
          ),
        if (hidden > 0)
          CupertinoListTile(
            title: Text(
              'Show all ${all.length} breakfasts',
              style: TextStyle(color: accent),
            ),
            trailing: Icon(
              CupertinoIcons.chevron_down,
              color: accent,
              size: 18,
            ),
            onTap: () => setState(() => _allBreakfasts = true),
          ),
        CupertinoListTile(
          leading: Icon(CupertinoIcons.plus_circle_fill, color: accent),
          leadingSize: 30,
          title: Text(
            'Add your own breakfast',
            style: TextStyle(color: accent),
          ),
          onTap: () async {
            final r = await openRecipeEditor(
              context,
              slot: MealSlot.breakfast,
              plan: widget.plan,
            );
            if (!mounted) return;
            if (r != null && r.slots.contains(MealSlot.breakfast)) {
              _setDiet(_diet.copyWith(breakfastId: () => r.id));
            }
          },
        ),
      ],
    );
  }

  // ── 4. Proteine ────────────────────────────────────────────────

  Widget _proteinSection(BuildContext context) {
    final recommended = NutritionModel.recommendedProtein(_s.body);
    final accent = HealthColors.crimson.resolveFrom(context);
    final label = CupertinoColors.label.resolveFrom(context);
    return CupertinoListSection.insetGrouped(
      header: const Text('Protein per day'),
      footer: _Footer(
        recommended == null
            ? 'Most adults do well with 1.2–1.6 g per kg of body weight.'
            : 'Recommended for you: '
                  '${NutritionModel.proteinRange(recommended)} '
                  '(about ${_s.body.goal == WeightGoal.maintain ? '1.6' : '1.8'}'
                  ' g per kg).',
      ),
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final p in NutritionModel.proteinSteps)
                Semantics(
                  button: true,
                  selected: p == _protein,
                  child: GestureDetector(
                    onTap: () {
                      _tick();
                      setState(() => _protein = p);
                    },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: p == _protein
                            ? accent
                            : CupertinoColors.tertiarySystemFill.resolveFrom(
                                context,
                              ),
                        borderRadius: BorderRadius.circular(10),
                        border: p == recommended && p != _protein
                            ? Border.all(color: accent, width: 1.2)
                            : null,
                      ),
                      child: Text(
                        NutritionModel.proteinRange(p),
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w600,
                          color: p == _protein ? CupertinoColors.white : label,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  // ── 5. Calorii ─────────────────────────────────────────────────

  Widget _caloriesSection(BuildContext context) {
    final recommended = _s.recommendedCalories;
    final personal = _s.body.complete;
    final secondary = CupertinoColors.secondaryLabel.resolveFrom(context);
    final error = _kcal.text.isNotEmpty && _kcalValue == null;
    return CupertinoListSection.insetGrouped(
      header: const Text('Calories per day'),
      footer: _Footer(
        error
            ? 'Enter a value between ${thousands(NutritionModel.minCalories)} '
                  'and ${thousands(NutritionModel.maxCalories)} kcal.'
            : 'Portions are calculated so each day lands on this number.',
        color: error ? CupertinoColors.systemRed.resolveFrom(context) : null,
      ),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
          child: Row(
            children: [
              Expanded(
                child: CupertinoTextField(
                  controller: _kcal,
                  keyboardType: TextInputType.number,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(4),
                  ],
                  placeholder: 'e.g. 2000',
                  suffix: Padding(
                    padding: const EdgeInsets.only(right: 12),
                    child: Text('kcal', style: TextStyle(color: secondary)),
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 12,
                  ),
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w600,
                  ),
                  onChanged: (_) => setState(() {}),
                ),
              ),
              const SizedBox(width: 10),
              GestureDetector(
                onTap: () {
                  _tick();
                  setState(() => _kcal.text = '$recommended');
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: HealthColors.teal
                        .resolveFrom(context)
                        .withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        personal ? 'Recommended' : 'Average adult',
                        style: TextStyle(fontSize: 11.5, color: secondary),
                      ),
                      Text(
                        '${thousands(recommended)} kcal',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: HealthColors.teal.resolveFrom(context),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        CupertinoListTile(
          title: Text(
            personal ? 'Your body details' : 'Get a personal recommendation',
          ),
          subtitle: Text(
            personal ? _s.body.summary : 'Add age, height, weight and activity',
          ),
          trailing: const CupertinoListTileChevron(),
          onTap: () => Navigator.of(context).push(
            CupertinoPageRoute<void>(
              builder: (_) => BodyProfileScreen(settings: widget.settings),
            ),
          ),
        ),
      ],
    );
  }

  Widget _bottomBar(BuildContext context) {
    final ok = _kcalValue != null && !_busy;
    final meals = _diet.structure.slots.length * 7;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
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
              onPressed: ok ? _generate : null,
              child: Text(
                _busy ? 'Planning…' : 'Generate diet plan',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ),
          CupertinoButton(
            onPressed: ok ? _saveOnly : null,
            child: Text(
              'Save without generating',
              style: TextStyle(
                fontSize: 15,
                color: ok
                    ? null
                    : CupertinoColors.tertiaryLabel.resolveFrom(context),
              ),
            ),
          ),
          Text(
            '7 days from today · about $meals meals · shopping list included',
            style: TextStyle(
              fontSize: 12.5,
              color: CupertinoColors.secondaryLabel.resolveFrom(context),
            ),
          ),
        ],
      ),
    );
  }
}

class _Footer extends StatelessWidget {
  const _Footer(this.text, {this.color});

  final String text;
  final Color? color;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: TextStyle(
      fontSize: 13,
      height: 1.35,
      color: color ?? CupertinoColors.secondaryLabel.resolveFrom(context),
    ),
  );
}
