import 'package:cupertino_ui/cupertino_ui.dart';

import 'nutrition.dart';

/// Ce mese planifică aplicația într-o zi.
enum MealStructure {
  breakfastOnly,
  breakfastLunch,
  threeMeals,
  fourMeals,
  fastingTwoMeals,
  fastingTwoMealsSnack,
}

extension MealStructureInfo on MealStructure {
  String get label => switch (this) {
    MealStructure.breakfastOnly => 'Breakfast only',
    MealStructure.breakfastLunch => 'Breakfast + lunch',
    MealStructure.threeMeals => 'Breakfast + lunch + dinner',
    MealStructure.fourMeals => 'Breakfast + lunch + snack + dinner',
    MealStructure.fastingTwoMeals => 'First meal + second meal',
    MealStructure.fastingTwoMealsSnack => 'First meal + second meal + snack',
  };

  String get description => switch (this) {
    MealStructure.breakfastOnly =>
      'Focus on a good start. The rest of the day is up to you.',
    MealStructure.breakfastLunch =>
      'The two meals of a working day. Dinner stays free.',
    MealStructure.threeMeals => 'A full day, three balanced meals.',
    MealStructure.fourMeals =>
      'A snack between lunch and dinner keeps hunger steady.',
    MealStructure.fastingTwoMeals =>
      'Two larger meals inside your eating window.',
    MealStructure.fastingTwoMealsSnack =>
      'Two meals and a small snack, all inside your eating window.',
  };

  /// Doar cu post intermitent (sau doar fără).
  bool get fasting =>
      this == MealStructure.fastingTwoMeals ||
      this == MealStructure.fastingTwoMealsSnack;

  /// Partea din caloriile zilei pentru fiecare masă. Când planul nu acoperă
  /// toată ziua (doar mic-dejun), suma e sub 1: restul e liber.
  Map<MealSlot, double> get shares => switch (this) {
    MealStructure.breakfastOnly => const {MealSlot.breakfast: 0.25},
    MealStructure.breakfastLunch => const {
      MealSlot.breakfast: 0.25,
      MealSlot.lunch: 0.35,
    },
    MealStructure.threeMeals => const {
      MealSlot.breakfast: 0.30,
      MealSlot.lunch: 0.40,
      MealSlot.dinner: 0.30,
    },
    MealStructure.fourMeals => const {
      MealSlot.breakfast: 0.25,
      MealSlot.lunch: 0.35,
      MealSlot.snack: 0.10,
      MealSlot.dinner: 0.30,
    },
    MealStructure.fastingTwoMeals => const {
      MealSlot.lunch: 0.55,
      MealSlot.dinner: 0.45,
    },
    MealStructure.fastingTwoMealsSnack => const {
      MealSlot.lunch: 0.45,
      MealSlot.snack: 0.15,
      MealSlot.dinner: 0.40,
    },
  };

  /// Momentele planificate, în ordinea zilei.
  List<MealSlot> get slots => [
    for (final s in MealSlot.values)
      if (shares.containsKey(s)) s,
  ];

  /// Cât din zi acoperă planul (1 = toată ziua).
  double get coverage => shares.values.fold(0.0, (a, b) => a + b);

  static List<MealStructure> available({required bool fasting}) => [
    for (final s in MealStructure.values)
      if (s.fasting == fasting) s,
  ];
}

/// Fereastra de post intermitent: ore de post : ore de mâncat.
enum FastingWindow { w14, w16, w18 }

extension FastingWindowInfo on FastingWindow {
  int get eatingHours => switch (this) {
    FastingWindow.w14 => 10,
    FastingWindow.w16 => 8,
    FastingWindow.w18 => 6,
  };

  String get label => '${24 - eatingHours}:$eatingHours';
}

/// Cum vrea utilizatorul să-i fie generat planul de mese.
@immutable
class DietPrefs {
  const DietPrefs({
    this.fasting = false,
    this.window = FastingWindow.w16,
    this.windowStart = 12,
    this.structure = MealStructure.threeMeals,
    this.breakfastId,
    this.includeSpices = true,
  });

  final bool fasting;
  final FastingWindow window;

  /// Ora la care începe fereastra de mâncat.
  final int windowStart;
  final MealStructure structure;

  /// Micul-dejun preferat; `null` = fără preferință (variat).
  final String? breakfastId;

  /// Condimentele apar în lista de cumpărături (opționale).
  final bool includeSpices;

  int get windowEnd => windowStart + window.eatingHours;

  /// Ora mesei, după structura aleasă și fereastra de post.
  int hourOf(MealSlot slot) {
    if (!fasting) return slot.hour;
    final first = windowStart;
    final second = (windowEnd - 1).clamp(first + 1, 23);
    return switch (slot) {
      MealSlot.breakfast || MealSlot.lunch => first,
      MealSlot.dinner => second,
      MealSlot.snack => ((first + second) / 2).floor(),
    };
  }

  String labelOf(MealSlot slot) => slot.labelFor(fasting: fasting);

  /// Structura e potrivită cu postul (dacă s-a schimbat postul, alege prima
  /// structură validă).
  DietPrefs normalized() {
    if (structure.fasting == fasting) return this;
    return copyWith(
      structure: fasting
          ? MealStructure.fastingTwoMealsSnack
          : MealStructure.threeMeals,
    );
  }

  DietPrefs copyWith({
    bool? fasting,
    FastingWindow? window,
    int? windowStart,
    MealStructure? structure,
    String? Function()? breakfastId,
    bool? includeSpices,
  }) => DietPrefs(
    fasting: fasting ?? this.fasting,
    window: window ?? this.window,
    windowStart: windowStart ?? this.windowStart,
    structure: structure ?? this.structure,
    breakfastId: breakfastId != null ? breakfastId() : this.breakfastId,
    includeSpices: includeSpices ?? this.includeSpices,
  );

  Map<String, dynamic> toJson() => {
    'fasting': fasting,
    'window': window.name,
    'windowStart': windowStart,
    'structure': structure.name,
    'breakfastId': breakfastId,
    'includeSpices': includeSpices,
  };

  factory DietPrefs.fromJson(Map<String, dynamic> j) {
    const d = DietPrefs();
    return DietPrefs(
      fasting: j['fasting'] is bool ? j['fasting'] as bool : d.fasting,
      window: FastingWindow.values.asNameMap()[j['window']] ?? d.window,
      windowStart: j['windowStart'] is int
          ? (j['windowStart'] as int).clamp(5, 16)
          : d.windowStart,
      structure:
          MealStructure.values.asNameMap()[j['structure']] ?? d.structure,
      breakfastId: j['breakfastId'] is String
          ? j['breakfastId'] as String
          : null,
      includeSpices: j['includeSpices'] is bool
          ? j['includeSpices'] as bool
          : d.includeSpices,
    ).normalized();
  }
}

enum Sex { female, male, unspecified }

extension SexLabel on Sex {
  String get label => switch (this) {
    Sex.female => 'Female',
    Sex.male => 'Male',
    Sex.unspecified => 'Prefer not to say',
  };
}

enum ActivityLevel { sedentary, light, moderate, active }

extension ActivityInfo on ActivityLevel {
  String get label => switch (this) {
    ActivityLevel.sedentary => 'Mostly sitting',
    ActivityLevel.light => 'Lightly active',
    ActivityLevel.moderate => 'Active',
    ActivityLevel.active => 'Very active',
  };

  String get description => switch (this) {
    ActivityLevel.sedentary => 'Desk job, little exercise',
    ActivityLevel.light => 'Walks, exercise 1–2 times a week',
    ActivityLevel.moderate => 'Exercise 3–5 times a week',
    ActivityLevel.active => 'Physical job or daily training',
  };

  double get factor => switch (this) {
    ActivityLevel.sedentary => 1.2,
    ActivityLevel.light => 1.375,
    ActivityLevel.moderate => 1.55,
    ActivityLevel.active => 1.725,
  };
}

enum WeightGoal { lose, maintain, gain }

extension WeightGoalLabel on WeightGoal {
  String get label => switch (this) {
    WeightGoal.lose => 'Lose weight',
    WeightGoal.maintain => 'Keep my weight',
    WeightGoal.gain => 'Build muscle',
  };
}

/// Datele corpului, pentru recomandarea de calorii și proteine.
@immutable
class BodyProfile {
  const BodyProfile({
    this.sex = Sex.unspecified,
    this.age,
    this.heightCm,
    this.weightKg,
    this.activity = ActivityLevel.light,
    this.goal = WeightGoal.maintain,
  });

  final Sex sex;
  final int? age;
  final int? heightCm;
  final int? weightKg;
  final ActivityLevel activity;
  final WeightGoal goal;

  bool get complete => age != null && heightCm != null && weightKg != null;

  /// „Male · 34 y · 180 cm · 82 kg” sau „Not set”.
  String get summary {
    if (!complete) return 'Not set';
    return [
      if (sex != Sex.unspecified) sex.label,
      '$age y',
      '$heightCm cm',
      '$weightKg kg',
    ].join(' · ');
  }

  BodyProfile copyWith({
    Sex? sex,
    int? age,
    int? heightCm,
    int? weightKg,
    ActivityLevel? activity,
    WeightGoal? goal,
  }) => BodyProfile(
    sex: sex ?? this.sex,
    age: age ?? this.age,
    heightCm: heightCm ?? this.heightCm,
    weightKg: weightKg ?? this.weightKg,
    activity: activity ?? this.activity,
    goal: goal ?? this.goal,
  );

  Map<String, dynamic> toJson() => {
    'sex': sex.name,
    'age': age,
    'heightCm': heightCm,
    'weightKg': weightKg,
    'activity': activity.name,
    'goal': goal.name,
  };

  factory BodyProfile.fromJson(Map<String, dynamic> j) {
    int? n(String k, int min, int max) {
      final v = j[k];
      return v is num && v >= min && v <= max ? v.round() : null;
    }

    return BodyProfile(
      sex: Sex.values.asNameMap()[j['sex']] ?? Sex.unspecified,
      age: n('age', 14, 100),
      heightCm: n('heightCm', 120, 230),
      weightKg: n('weightKg', 35, 250),
      activity:
          ActivityLevel.values.asNameMap()[j['activity']] ??
          ActivityLevel.light,
      goal: WeightGoal.values.asNameMap()[j['goal']] ?? WeightGoal.maintain,
    );
  }
}

/// Modelul din spate pentru recomandări: Mifflin-St Jeor pentru consumul
/// de bază, înmulțit cu nivelul de activitate și ajustat după obiectiv.
/// Sunt estimări, nu sfat medical.
abstract final class NutritionModel {
  /// Valoarea folosită când nu știm nimic despre utilizator.
  static const fallbackCalories = 2000;

  static const minCalories = 1200;
  static const maxCalories = 4500;

  /// Intervalele de proteine din care alege utilizatorul (limita de jos).
  static const proteinSteps = [
    60,
    70,
    80,
    90,
    100,
    110,
    120,
    130,
    140,
    150,
    160,
    170,
    180,
    190,
    200,
  ];

  /// Caloriile recomandate pe zi, rotunjite la 50; `null` fără profil.
  static int? recommendedCalories(BodyProfile p) {
    if (!p.complete) return null;
    final base =
        10 * p.weightKg! +
        6.25 * p.heightCm! -
        5 * p.age! +
        switch (p.sex) {
          Sex.male => 5,
          Sex.female => -161,
          Sex.unspecified => -78,
        };
    var kcal = base * p.activity.factor;
    kcal = switch (p.goal) {
      WeightGoal.lose => kcal * 0.85,
      WeightGoal.maintain => kcal,
      WeightGoal.gain => kcal * 1.10,
    };
    final floor = p.sex == Sex.male ? 1500 : minCalories;
    final rounded = (kcal / 50).round() * 50;
    return rounded.clamp(floor, maxCalories);
  }

  /// Limita de jos a intervalului de proteine recomandat (g/zi): 1,6 g/kg
  /// pentru menținere, 1,8 g/kg la slăbit sau masă musculară.
  static int? recommendedProtein(BodyProfile p) {
    final w = p.weightKg;
    if (w == null) return null;
    final perKg = p.goal == WeightGoal.maintain ? 1.6 : 1.8;
    final grams = w * perKg;
    // cel mai apropiat interval din listă
    return proteinSteps.reduce(
      (a, b) => (a + 5 - grams).abs() <= (b + 5 - grams).abs() ? a : b,
    );
  }

  /// „120–130 g”.
  static String proteinRange(int min) => '$min–${min + 10} g';
}
