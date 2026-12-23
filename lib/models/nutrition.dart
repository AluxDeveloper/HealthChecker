import 'package:cupertino_ui/cupertino_ui.dart';

/// Raionul din magazin: lista de cumpărături e grupată după el.
enum Aisle { vegetables, fruit, dairy, protein, grains, pantry, spices, frozen }

extension AisleStyle on Aisle {
  String get label => switch (this) {
    Aisle.vegetables => 'Vegetables',
    Aisle.fruit => 'Fruit',
    Aisle.dairy => 'Dairy & eggs',
    Aisle.protein => 'Meat, fish & tofu',
    Aisle.grains => 'Grains & bakery',
    Aisle.pantry => 'Pantry',
    Aisle.spices => 'Oils & sauces',
    Aisle.frozen => 'Frozen',
  };

  IconData get icon => switch (this) {
    Aisle.vegetables => CupertinoIcons.leaf_arrow_circlepath,
    Aisle.fruit => CupertinoIcons.circle_grid_hex,
    Aisle.dairy => CupertinoIcons.drop,
    Aisle.protein => CupertinoIcons.flame,
    Aisle.grains => CupertinoIcons.square_stack_3d_up,
    Aisle.pantry => CupertinoIcons.archivebox,
    Aisle.spices => CupertinoIcons.sparkles,
    Aisle.frozen => CupertinoIcons.snow,
  };
}

/// Unitatea de măsură a unui ingredient.
enum Unit { g, ml, pcs }

/// Un ingredient al unei rețete, pentru o porție.
class Ingredient {
  const Ingredient(this.name, this.amount, this.unit, this.aisle);

  final String name;
  final double amount;
  final Unit unit;
  final Aisle aisle;

  Map<String, dynamic> toJson() => {
    'name': name,
    'amount': amount,
    'unit': unit.name,
    'aisle': aisle.name,
  };

  /// Din rândul tabelului `diet_option_ingredients` (sau din cache).
  static Ingredient? fromJson(Map<String, dynamic> j) {
    final name = (j['name'] as String?)?.trim() ?? '';
    final amount = (j['amount'] as num?)?.toDouble() ?? 0;
    final unit = Unit.values.asNameMap()[j['unit']];
    if (name.isEmpty || amount <= 0 || unit == null) return null;
    return Ingredient(
      name,
      amount,
      unit,
      Aisle.values.asNameMap()[j['aisle']] ?? Aisle.pantry,
    );
  }
}

/// Momentele mesei dintr-o zi. Cu post intermitent, „lunch” e prima masă,
/// iar „dinner” a doua (vezi [MealSlotStyle.labelFor]).
enum MealSlot { breakfast, lunch, snack, dinner }

extension MealSlotStyle on MealSlot {
  String get label => switch (this) {
    MealSlot.breakfast => 'Breakfast',
    MealSlot.lunch => 'Lunch',
    MealSlot.snack => 'Snack',
    MealSlot.dinner => 'Dinner',
  };

  /// Numele mesei, ținând cont de postul intermitent.
  String labelFor({required bool fasting}) {
    if (!fasting) return label;
    return switch (this) {
      MealSlot.lunch => 'First meal',
      MealSlot.dinner => 'Second meal',
      _ => label,
    };
  }

  /// Ora obișnuită a mesei, fără post (vezi `DietPrefs.hourOf`).
  int get hour => switch (this) {
    MealSlot.breakfast => 8,
    MealSlot.lunch => 13,
    MealSlot.snack => 16,
    MealSlot.dinner => 19,
  };

  IconData get icon => switch (this) {
    MealSlot.breakfast => CupertinoIcons.sunrise_fill,
    MealSlot.lunch => CupertinoIcons.sun_max_fill,
    MealSlot.snack => CupertinoIcons.leaf_arrow_circlepath,
    MealSlot.dinner => CupertinoIcons.moon_stars_fill,
  };
}

/// O rețetă (o „opțiune de dietă”). Cantitățile sunt pentru o porție
/// standard; planul le scalează după caloriile utilizatorului.
class Recipe {
  const Recipe({
    required this.id,
    required this.name,
    required this.slots,
    required this.minutes,
    required this.kcal,
    required this.protein,
    required this.ingredients,
    this.carbs = 0,
    this.fat = 0,
    this.tags = const [],
    this.steps = const [],
    this.spices = const [],
  });

  final String id;
  final String name;
  final Set<MealSlot> slots;
  final int minutes;
  final int kcal;

  /// Proteine pe porție, în grame.
  final int protein;

  /// Carbohidrați și grăsimi pe porție, în grame (0 = necunoscut).
  final int carbs;
  final int fat;
  final List<Ingredient> ingredients;
  final List<String> tags;

  /// Pașii de preparare, scurți.
  final List<String> steps;

  /// Condimente opționale (sare, piper...): fără cantități.
  final List<String> spices;

  bool get highProtein => protein >= 20;

  /// Rețetă creată de utilizator în aplicație.
  bool get custom => id.startsWith(customPrefix);

  static const customPrefix = 'my-';

  /// Rețetă aleasă de antrenor (eticheta „Recommended”). Merge și pentru
  /// rețetele din baza de date care au acest tag.
  bool get recommended => tags.contains(recommendedTag);

  static const recommendedTag = 'recommended';

  /// Aceeași rețetă cu alte valori nutriționale.
  Recipe withNutrition({
    required int kcal,
    required int protein,
    required int carbs,
    required int fat,
  }) => Recipe(
    id: id,
    name: name,
    slots: slots,
    minutes: minutes,
    kcal: kcal,
    protein: protein,
    carbs: carbs,
    fat: fat,
    ingredients: ingredients,
    tags: tags,
    steps: steps,
    spices: spices,
  );

  /// Grame de proteine la 100 kcal: cât de „proteică” e rețeta.
  double get proteinDensity => kcal == 0 ? 0 : protein * 100 / kcal;

  /// Formatul tabelului `diet_options` (cu ingredientele incluse).
  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'meal_types': [
      for (final s in MealSlot.values)
        if (slots.contains(s)) s.name,
    ],
    'prep_minutes': minutes,
    'kcal': kcal,
    'protein_g': protein,
    'carbs_g': carbs,
    'fat_g': fat,
    'tags': tags,
    'steps': steps,
    'spices': spices,
    'diet_option_ingredients': [
      for (final (i, ing) in ingredients.indexed)
        {...ing.toJson(), 'position': i + 1},
    ],
  };

  /// Din tabelul `diet_options` (vezi `database/diet_options.sql`).
  /// Întoarce `null` dacă rândul e incomplet, ca o opțiune greșită din
  /// webapp să nu strice aplicația.
  static Recipe? fromJson(Map<String, dynamic> j) {
    try {
      final id = (j['id'] as String?)?.trim() ?? '';
      final name = (j['name'] as String?)?.trim() ?? '';
      final slots = {
        for (final s in (j['meal_types'] as List? ?? const []))
          ?MealSlot.values.asNameMap()[s],
      };
      final kcal = (j['kcal'] as num?)?.round() ?? 0;
      final rows = [...(j['diet_option_ingredients'] as List? ?? const [])]
        ..sort(
          (a, b) => ((a as Map)['position'] as num? ?? 0).compareTo(
            (b as Map)['position'] as num? ?? 0,
          ),
        );
      final ingredients = [
        for (final r in rows)
          ?Ingredient.fromJson(Map<String, dynamic>.from(r as Map)),
      ];
      if (id.isEmpty || name.isEmpty || slots.isEmpty || kcal <= 0) {
        return null;
      }
      if (ingredients.isEmpty) return null;
      List<String> texts(String key) => [
        for (final t in (j[key] as List? ?? const []))
          if (t is String && t.trim().isNotEmpty) t.trim(),
      ];
      return Recipe(
        id: id,
        name: name,
        slots: slots,
        minutes: (j['prep_minutes'] as num?)?.round() ?? 15,
        kcal: kcal,
        protein: (j['protein_g'] as num?)?.round() ?? 0,
        carbs: (j['carbs_g'] as num?)?.round() ?? 0,
        fat: (j['fat_g'] as num?)?.round() ?? 0,
        ingredients: ingredients,
        tags: texts('tags'),
        steps: texts('steps'),
        spices: texts('spices'),
      );
    } catch (_) {
      return null;
    }
  }
}
