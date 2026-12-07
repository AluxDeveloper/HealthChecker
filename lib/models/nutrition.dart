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
    Aisle.spices => 'Oils & spices',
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

  String get emoji => switch (this) {
    Aisle.vegetables => '🥦',
    Aisle.fruit => '🍎',
    Aisle.dairy => '🥛',
    Aisle.protein => '🐟',
    Aisle.grains => '🌾',
    Aisle.pantry => '🥫',
    Aisle.spices => '🫒',
    Aisle.frozen => '🧊',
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
}

/// Momentele mesei dintr-o zi.
enum MealSlot { breakfast, lunch, snack, dinner }

extension MealSlotStyle on MealSlot {
  String get label => switch (this) {
    MealSlot.breakfast => 'Breakfast',
    MealSlot.lunch => 'Lunch',
    MealSlot.snack => 'Snack',
    MealSlot.dinner => 'Dinner',
  };

  /// Ora obișnuită a mesei (pentru sfaturi și notificări).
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

/// O rețetă din biblioteca aplicației. Cantitățile sunt pentru o porție.
class Recipe {
  const Recipe({
    required this.id,
    required this.name,
    required this.emoji,
    required this.slots,
    required this.minutes,
    required this.kcal,
    required this.protein,
    required this.ingredients,
    this.tags = const [],
  });

  final String id;
  final String name;
  final String emoji;
  final Set<MealSlot> slots;
  final int minutes;
  final int kcal;

  /// Proteine pe porție, în grame.
  final int protein;
  final List<Ingredient> ingredients;
  final List<String> tags;

  bool get highProtein => protein >= 20;
}
