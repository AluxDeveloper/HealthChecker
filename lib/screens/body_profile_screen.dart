import 'package:cupertino_ui/cupertino_ui.dart';

import '../models/diet.dart';
import '../services/settings_store.dart';
import '../theme/health.dart';
import '../widgets/sheets.dart';
import '../services/haptics.dart';
import '../widgets/glass.dart';

/// Datele corpului: din ele, modelul recomandă caloriile și proteinele.
/// Fiecare schimbare se salvează imediat.
class BodyProfileScreen extends StatelessWidget {
  const BodyProfileScreen({super.key, required this.settings});

  final SettingsStore settings;

  Future<void> _set(BodyProfile Function(BodyProfile) f) {
    if (settings.value.haptics) Haptics.selection();
    return settings.update((s) => s.copyWith(body: f(s.body)));
  }

  Future<void> _pick(
    BuildContext context, {
    required String title,
    required int min,
    required int max,
    required int initial,
    required String unit,
    required BodyProfile Function(BodyProfile, int) apply,
  }) async {
    final v = await showNumberPicker(
      context,
      title: title,
      min: min,
      max: max,
      initial: initial,
      unit: unit,
    );
    await _set((b) => apply(b, v));
  }

  @override
  Widget build(BuildContext context) {
    final bg = CupertinoColors.systemGroupedBackground.resolveFrom(context);
    return CupertinoPageScaffold(
      backgroundColor: bg,
      navigationBar: CupertinoNavigationBar(
        middle: const Text('Your body'),
        backgroundColor: bg.withValues(alpha: 0.85),
        border: null,
      ),
      child: ListenableBuilder(
        listenable: settings,
        builder: (context, _) {
          final s = settings.value;
          final b = s.body;
          return SafeArea(
            child: ListView(
              padding: const EdgeInsets.only(bottom: 30),
              children: [
                _Recommendation(store: settings),
                CupertinoListSection.insetGrouped(
                  header: const Text('About you'),
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                      child: SizedBox(
                        width: double.infinity,
                        child: GlassSegmentedControl<Sex>(
                          groupValue: b.sex,
                          onValueChanged: (v) => _set(
                            (b) => b.copyWith(sex: v ?? Sex.unspecified),
                          ),
                          children: const {
                            Sex.female: Text('Female'),
                            Sex.male: Text('Male'),
                            Sex.unspecified: Text('Not saying'),
                          },
                        ),
                      ),
                    ),
                    CupertinoListTile(
                      title: const Text('Age'),
                      additionalInfo: Text(
                        b.age == null ? 'Add' : '${b.age} years',
                      ),
                      trailing: const CupertinoListTileChevron(),
                      onTap: () => _pick(
                        context,
                        title: 'Age',
                        min: 14,
                        max: 100,
                        initial: b.age ?? 35,
                        unit: 'years',
                        apply: (b, v) => b.copyWith(age: v),
                      ),
                    ),
                    CupertinoListTile(
                      title: const Text('Height'),
                      additionalInfo: Text(
                        b.heightCm == null ? 'Add' : '${b.heightCm} cm',
                      ),
                      trailing: const CupertinoListTileChevron(),
                      onTap: () => _pick(
                        context,
                        title: 'Height',
                        min: 120,
                        max: 230,
                        initial:
                            b.heightCm ?? (b.sex == Sex.female ? 165 : 175),
                        unit: 'cm',
                        apply: (b, v) => b.copyWith(heightCm: v),
                      ),
                    ),
                    CupertinoListTile(
                      title: const Text('Weight'),
                      additionalInfo: Text(
                        b.weightKg == null ? 'Add' : '${b.weightKg} kg',
                      ),
                      trailing: const CupertinoListTileChevron(),
                      onTap: () => _pick(
                        context,
                        title: 'Weight',
                        min: 35,
                        max: 250,
                        initial: b.weightKg ?? (b.sex == Sex.female ? 65 : 80),
                        unit: 'kg',
                        apply: (b, v) => b.copyWith(weightKg: v),
                      ),
                    ),
                  ],
                ),
                CupertinoListSection.insetGrouped(
                  header: const Text('How active are you?'),
                  children: [
                    for (final a in ActivityLevel.values)
                      CupertinoListTile(
                        title: Text(a.label),
                        subtitle: Text(a.description),
                        trailing: a == b.activity
                            ? Icon(
                                CupertinoIcons.checkmark_alt,
                                color: HealthColors.crimson.resolveFrom(
                                  context,
                                ),
                              )
                            : null,
                        onTap: () => _set((b) => b.copyWith(activity: a)),
                      ),
                  ],
                ),
                CupertinoListSection.insetGrouped(
                  header: const Text('Your goal'),
                  footer: const _Note(
                    'Recommendations use the Mifflin-St Jeor formula and your '
                    'activity level. They are estimates, not medical advice. '
                    'If you have a medical condition, ask your doctor first.',
                  ),
                  children: [
                    for (final g in WeightGoal.values)
                      CupertinoListTile(
                        title: Text(g.label),
                        trailing: g == b.goal
                            ? Icon(
                                CupertinoIcons.checkmark_alt,
                                color: HealthColors.crimson.resolveFrom(
                                  context,
                                ),
                              )
                            : null,
                        onTap: () => _set((b) => b.copyWith(goal: g)),
                      ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// Cardul de sus: ce recomandă modelul, cu butoane de aplicare.
class _Recommendation extends StatelessWidget {
  const _Recommendation({required this.store});

  final SettingsStore store;

  @override
  Widget build(BuildContext context) {
    final settings = store.value;
    final b = settings.body;
    final kcal = NutritionModel.recommendedCalories(b);
    final protein = NutritionModel.recommendedProtein(b);
    final label = CupertinoColors.label.resolveFrom(context);
    final secondary = CupertinoColors.secondaryLabel.resolveFrom(context);
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: CupertinoColors.secondarySystemGroupedBackground.resolveFrom(
          context,
        ),
        borderRadius: BorderRadius.circular(14),
      ),
      child: kcal == null
          ? Text(
              'Add your age, height and weight to get a personal calorie and '
              'protein recommendation.',
              style: TextStyle(fontSize: 15, height: 1.35, color: secondary),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'RECOMMENDED FOR YOU',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.6,
                    color: secondary,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '${thousands(kcal)} kcal · '
                  '${NutritionModel.proteinRange(protein!)} protein',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    color: label,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  settings.calorieTarget == null
                      ? 'Your meal plan uses this automatically.'
                      : 'Your plan uses ${thousands(settings.calorieTarget!)} kcal '
                            '(set by you).',
                  style: TextStyle(fontSize: 13.5, color: secondary),
                ),
                if (settings.calorieTarget != null ||
                    settings.proteinGoal != protein) ...[
                  const SizedBox(height: 10),
                  CupertinoButton.tinted(
                    sizeStyle: CupertinoButtonSize.small,
                    onPressed: () => store.update(
                      (s) => s.copyWith(
                        calorieTarget: () => null,
                        proteinGoal: protein,
                      ),
                    ),
                    child: const Text('Use the recommendation'),
                  ),
                ],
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
