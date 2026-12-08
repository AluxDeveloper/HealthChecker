import 'dart:math' as math;

import '../models/diet.dart';
import '../models/meal_plan.dart';
import '../models/nutrition.dart';

/// Țintele unei zile: calorii și intervalul de proteine.
class DayTargets {
  const DayTargets({
    required this.kcal,
    required this.proteinMin,
    required this.proteinMax,
  });

  final int kcal;
  final int proteinMin;
  final int proteinMax;

  /// Partea din țintă pentru mesele planificate (ex. doar mic-dejun = 25%).
  DayTargets scaled(double f) => DayTargets(
    kcal: (kcal * f).round(),
    proteinMin: (proteinMin * f).round(),
    proteinMax: (proteinMax * f).round(),
  );
}

/// O rețetă potrivită pentru un moment al zilei, cu porția calculată.
class MealOption {
  const MealOption(this.recipe, this.portion, this.score);

  final Recipe recipe;
  final double portion;

  /// Cât de bine se potrivește ziua cu ea (mai mic = mai bine).
  final double score;

  int get kcal => (recipe.kcal * portion).round();
  int get protein => (recipe.protein * portion).round();
}

/// Totalul unei zile.
class DayTotals {
  const DayTotals(this.kcal, this.protein);

  final int kcal;
  final int protein;

  static DayTotals of(Iterable<(MealSlot, PlannedMeal, Recipe)> menu) =>
      DayTotals(
        menu.fold(0, (a, m) => a + m.$2.kcalOf(m.$3)),
        menu.fold(0, (a, m) => a + m.$2.proteinOf(m.$3)),
      );

  /// Caloriile sunt la ±10% de țintă.
  bool kcalOnTarget(DayTargets t) =>
      t.kcal > 0 && (kcal - t.kcal).abs() <= t.kcal * 0.10;

  /// Proteinele sunt în interval (cu o toleranță de 5 g).
  bool proteinOnTarget(DayTargets t) =>
      protein >= t.proteinMin - 5 && protein <= t.proteinMax + 5;
}

/// Generează planul de mese: alege rețetele și calculează porția exactă
/// pentru fiecare masă, astfel încât ziua să atingă caloriile și
/// intervalul de proteine. Determinist: aceleași date dau același plan.
abstract final class DietPlanner {
  static const portionStep = 0.05;

  /// Împărțirea caloriilor când o masă nu face parte din structura aleasă
  /// (ex. utilizatorul a adăugat singur o gustare).
  static const _fallbackShares = {
    MealSlot.breakfast: 0.25,
    MealSlot.lunch: 0.35,
    MealSlot.snack: 0.10,
    MealSlot.dinner: 0.30,
  };

  static double shareOf(MealSlot slot, DietPrefs prefs) =>
      prefs.structure.shares[slot] ?? _fallbackShares[slot]!;

  /// Ce rețete se potrivesc unui moment. Cu post, prima masă poate fi și
  /// un mic-dejun, iar a doua și un prânz.
  static List<Recipe> optionsFor(
    MealSlot slot,
    DietPrefs prefs,
    List<Recipe> recipes,
  ) {
    final allowed = prefs.fasting
        ? switch (slot) {
            MealSlot.lunch => const {MealSlot.breakfast, MealSlot.lunch},
            MealSlot.dinner => const {MealSlot.lunch, MealSlot.dinner},
            _ => {slot},
          }
        : {slot};
    return [
      for (final r in recipes)
        if (r.slots.any(allowed.contains)) r,
    ];
  }

  /// Porția (0.5–2.5, din 5 în 5%) care dă [kcal] calorii.
  static double portionFor(Recipe r, double kcal) {
    if (r.kcal <= 0) return 1;
    final raw = kcal / r.kcal;
    final stepped = (raw / portionStep).round() * portionStep;
    final p = stepped.clamp(PlannedMeal.minPortion, PlannedMeal.maxPortion);
    return double.parse(p.toStringAsFixed(2));
  }

  /// Porția potrivită pentru [slot], din caloriile zilei.
  static double portionForSlot(
    Recipe r,
    MealSlot slot,
    DietPrefs prefs,
    int dayKcal,
  ) => portionFor(r, dayKcal * shareOf(slot, prefs));

  static double _fitScore(int kcal, int protein, DayTargets t) {
    final kcalErr = t.kcal == 0 ? 0 : (kcal - t.kcal).abs() / t.kcal;
    double proteinErr = 0;
    if (protein < t.proteinMin && t.proteinMin > 0) {
      proteinErr = (t.proteinMin - protein) / t.proteinMin;
    } else if (protein > t.proteinMax && t.proteinMax > 0) {
      // Puțin peste interval e mai puțin grav decât sub.
      proteinErr = (protein - t.proteinMax) / t.proteinMax * 0.5;
    }
    // În afara toleranței afișate (±8% calorii, ±4 g proteine) scorul
    // crește abrupt, ca varietatea să nu poată scoate ziua de pe țintă.
    final kcalOver = math.max(0.0, kcalErr - 0.08);
    final proteinOut = protein < t.proteinMin - 4
        ? t.proteinMin - 4 - protein
        : protein > t.proteinMax + 4
        ? protein - t.proteinMax - 4
        : 0;
    final proteinOver = t.proteinMax == 0 ? 0 : proteinOut / t.proteinMax;
    return kcalErr * 2 + proteinErr * 3 + kcalOver * 25 + proteinOver * 15;
  }

  /// Planul pentru [days] zile. [keep] are, pe indexul zilei, mesele care
  /// rămân neatinse (ex. cele deja mâncate). Întoarce mesele noi pe zile.
  static List<Map<MealSlot, PlannedMeal>> generate({
    required int days,
    required DietPrefs prefs,
    required DayTargets targets,
    required List<Recipe> recipes,
    int servings = 1,
    Map<int, Map<MealSlot, PlannedMeal>> keep = const {},
    Map<MealSlot, String> previousDay = const {},
  }) {
    final structure = prefs.structure;
    final dayTargets = targets.scaled(structure.coverage);
    final preferred = prefs.breakfastId == null
        ? null
        : recipes.where((r) => r.id == prefs.breakfastId).firstOrNull;
    final options = {
      for (final slot in structure.slots)
        slot: slot == MealSlot.breakfast && preferred != null
            ? [preferred]
            : optionsFor(slot, prefs, recipes),
    };

    final uses = <String, int>{};
    var yesterday = Map<MealSlot, String>.of(previousDay);
    final out = <Map<MealSlot, PlannedMeal>>[];

    for (var d = 0; d < days; d++) {
      final kept = keep[d] ?? const {};
      final open = [
        for (final s in structure.slots)
          if (!kept.containsKey(s) && options[s]!.isNotEmpty) s,
      ];
      var keptKcal = 0;
      var keptProtein = 0;
      for (final e in kept.entries) {
        final r = recipes.where((x) => x.id == e.value.recipeId).firstOrNull;
        if (r == null) continue;
        keptKcal += e.value.kcalOf(r);
        keptProtein += e.value.proteinOf(r);
      }
      final keptIds = {for (final m in kept.values) m.recipeId};

      // Mesele rămase acoperă ce lipsește din zi după cele păstrate (ex. un
      // mic-dejun mâncat mai mic decât planul).
      final openShare = open.fold(0.0, (a, s) => a + shareOf(s, prefs));
      final dayKcal = kept.isEmpty || openShare == 0
          ? targets.kcal
          : ((dayTargets.kcal - keptKcal) / openShare)
                .clamp(targets.kcal * 0.5, targets.kcal * 1.6)
                .round();

      // Cu multe rețete (din webapp), păstrăm pe fiecare masă doar cele mai
      // promițătoare, ca generarea să rămână instantanee.
      final density = dayTargets.kcal == 0
          ? 0.0
          : (dayTargets.proteinMin + dayTargets.proteinMax) /
                2 *
                100 /
                dayTargets.kcal;
      final candidates = {
        for (final slot in open)
          slot: options[slot]!.length <= _maxCandidates
              ? options[slot]!
              : (List.of(options[slot]!)..sort(
                      (a, b) => _prefilter(a, density, uses, yesterday[slot])
                          .compareTo(
                            _prefilter(b, density, uses, yesterday[slot]),
                          ),
                    ))
                    .take(_maxCandidates)
                    .toList(),
      };

      // Caută combinația cu cel mai bun scor (cel mult câteva mii).
      List<(Recipe, double)>? best;
      var bestScore = double.infinity;
      final pick = <(Recipe, double)>[];
      void search(int i, int kcal, int protein, double variety) {
        if (i == open.length) {
          final score = _fitScore(kcal, protein, dayTargets) + variety;
          if (score < bestScore - 1e-9) {
            bestScore = score;
            best = List.of(pick);
          }
          return;
        }
        final slot = open[i];
        for (final r in candidates[slot]!) {
          if (keptIds.contains(r.id) || pick.any((p) => p.$1.id == r.id)) {
            continue;
          }
          final portion = portionForSlot(r, slot, prefs, dayKcal);
          final v =
              (uses[r.id] ?? 0) * 0.18 +
              (yesterday[slot] == r.id && candidates[slot]!.length > 1
                  ? 0.6
                  : 0);
          pick.add((r, portion));
          search(
            i + 1,
            kcal + (r.kcal * portion).round(),
            protein + (r.protein * portion).round(),
            variety + v,
          );
          pick.removeLast();
        }
      }

      search(0, keptKcal, keptProtein, 0);

      final day = <MealSlot, PlannedMeal>{};
      final chosen = best ?? const <(Recipe, double)>[];
      for (var i = 0; i < chosen.length; i++) {
        final (r, portion) = chosen[i];
        day[open[i]] = PlannedMeal(
          recipeId: r.id,
          servings: servings,
          portion: portion,
        );
        uses[r.id] = (uses[r.id] ?? 0) + 1;
      }
      out.add(day);
      yesterday = {
        for (final e in {...kept, ...day}.entries) e.key: e.value.recipeId,
      };
    }
    return out;
  }

  static const _maxCandidates = 14;

  static double _prefilter(
    Recipe r,
    double density,
    Map<String, int> uses,
    String? yesterday,
  ) =>
      (r.proteinDensity - density).abs() / (density == 0 ? 1 : density) +
      (uses[r.id] ?? 0) * 0.15 +
      (r.id == yesterday ? 0.5 : 0);

  /// Alternativele pentru o masă, cele mai potrivite primele: cum ar arăta
  /// ziua dacă rețeta ar fi înlocuită cu fiecare dintre ele.
  static List<MealOption> alternatives({
    required MealSlot slot,
    required Map<MealSlot, PlannedMeal> day,
    required DietPrefs prefs,
    required DayTargets targets,
    required List<Recipe> recipes,
  }) {
    var kcal = 0;
    var protein = 0;
    var share = 0.0;
    final others = <String>{};
    for (final e in day.entries) {
      share += shareOf(e.key, prefs);
      if (e.key == slot) continue;
      final r = recipes.where((x) => x.id == e.value.recipeId).firstOrNull;
      if (r == null) continue;
      kcal += e.value.kcalOf(r);
      protein += e.value.proteinOf(r);
      others.add(r.id);
    }
    if (!day.containsKey(slot)) share += shareOf(slot, prefs);
    final t = targets.scaled(share.clamp(0.1, 1.0));
    // Masa nouă acoperă ce lipsește din zi (în limite rezonabile).
    final slotKcal = targets.kcal * shareOf(slot, prefs);
    final gap = (t.kcal - kcal).clamp(slotKcal * 0.6, slotKcal * 1.6);
    final list = [
      for (final r in optionsFor(slot, prefs, recipes))
        if (!others.contains(r.id))
          () {
            final portion = portionFor(r, gap.toDouble());
            final score = _fitScore(
              kcal + (r.kcal * portion).round(),
              protein + (r.protein * portion).round(),
              t,
            );
            return MealOption(r, portion, score);
          }(),
    ]..sort((a, b) => a.score.compareTo(b.score));
    return list;
  }
}
