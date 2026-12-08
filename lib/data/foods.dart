import '../models/food.dart';
import '../models/nutrition.dart';

/// Tabelul de alimente: valori medii la 100 g (100 ml pentru lichide),
/// pentru alimente crude / uscate, ca pe etichetă. Din el se calculează
/// caloriile și macronutrienții fiecărei rețete.
abstract final class Foods {
  static const _v = Aisle.vegetables;
  static const _f = Aisle.fruit;
  static const _d = Aisle.dairy;
  static const _p = Aisle.protein;
  static const _gr = Aisle.grains;
  static const _pa = Aisle.pantry;
  static const _s = Aisle.spices;
  static const _fr = Aisle.frozen;

  static const builtIn = <Food>[
    // ── Legume ──
    Food(
      'Bell pepper',
      Unit.pcs,
      _v,
      kcal: 31,
      protein: 1,
      carbs: 6,
      fat: 0.3,
      pieceGrams: 150,
    ),
    Food('Broccoli', Unit.g, _v, kcal: 34, protein: 2.8, carbs: 7, fat: 0.4),
    Food('Cabbage', Unit.g, _v, kcal: 25, protein: 1.3, carbs: 6, fat: 0.1),
    Food(
      'Carrots',
      Unit.pcs,
      _v,
      kcal: 41,
      protein: 0.9,
      carbs: 10,
      fat: 0.2,
      pieceGrams: 70,
    ),
    Food(
      'Cucumber',
      Unit.pcs,
      _v,
      kcal: 15,
      protein: 0.7,
      carbs: 3.6,
      fat: 0.1,
      pieceGrams: 200,
    ),
    Food(
      'Garlic',
      Unit.pcs,
      _v,
      kcal: 149,
      protein: 6.4,
      carbs: 33,
      fat: 0.5,
      pieceGrams: 4,
    ),
    Food(
      'Mixed salad leaves',
      Unit.g,
      _v,
      kcal: 17,
      protein: 1.4,
      carbs: 3,
      fat: 0.2,
    ),
    Food('Mushrooms', Unit.g, _v, kcal: 22, protein: 3.1, carbs: 3.3, fat: 0.3),
    Food(
      'Onion',
      Unit.pcs,
      _v,
      kcal: 40,
      protein: 1.1,
      carbs: 9.3,
      fat: 0.1,
      pieceGrams: 110,
    ),
    Food('Parsley', Unit.g, _v, kcal: 36, protein: 3, carbs: 6, fat: 0.8),
    Food('Potatoes', Unit.g, _v, kcal: 77, protein: 2, carbs: 17, fat: 0.1),
    Food(
      'Red onion',
      Unit.pcs,
      _v,
      kcal: 40,
      protein: 1.1,
      carbs: 9.3,
      fat: 0.1,
      pieceGrams: 110,
    ),
    Food(
      'Romaine lettuce',
      Unit.pcs,
      _v,
      kcal: 17,
      protein: 1.2,
      carbs: 3.3,
      fat: 0.3,
      pieceGrams: 300,
    ),
    Food('Spinach', Unit.g, _v, kcal: 23, protein: 2.9, carbs: 3.6, fat: 0.4),
    Food(
      'Spring onion',
      Unit.pcs,
      _v,
      kcal: 32,
      protein: 1.8,
      carbs: 7,
      fat: 0.2,
      pieceGrams: 15,
    ),
    Food(
      'Sweet potato',
      Unit.pcs,
      _v,
      kcal: 86,
      protein: 1.6,
      carbs: 20,
      fat: 0.1,
      pieceGrams: 200,
    ),
    Food(
      'Tomatoes',
      Unit.pcs,
      _v,
      kcal: 18,
      protein: 0.9,
      carbs: 3.9,
      fat: 0.2,
      pieceGrams: 120,
    ),
    Food(
      'Zucchini',
      Unit.pcs,
      _v,
      kcal: 17,
      protein: 1.2,
      carbs: 3.1,
      fat: 0.3,
      pieceGrams: 200,
    ),
    // ── Fructe ──
    Food(
      'Apples',
      Unit.pcs,
      _f,
      kcal: 52,
      protein: 0.3,
      carbs: 14,
      fat: 0.2,
      pieceGrams: 180,
    ),
    Food(
      'Avocado',
      Unit.pcs,
      _f,
      kcal: 160,
      protein: 2,
      carbs: 8.5,
      fat: 14.7,
      pieceGrams: 150,
    ),
    Food(
      'Banana',
      Unit.pcs,
      _f,
      kcal: 89,
      protein: 1.1,
      carbs: 23,
      fat: 0.3,
      pieceGrams: 120,
    ),
    Food(
      'Lemon',
      Unit.pcs,
      _f,
      kcal: 29,
      protein: 1.1,
      carbs: 9,
      fat: 0.3,
      pieceGrams: 60,
    ),
    // ── Lactate și ouă ──
    Food('Butter', Unit.g, _d, kcal: 717, protein: 0.9, carbs: 0.1, fat: 81),
    Food('Cheddar', Unit.g, _d, kcal: 403, protein: 25, carbs: 1.3, fat: 33),
    Food(
      'Cottage cheese',
      Unit.g,
      _d,
      kcal: 98,
      protein: 11,
      carbs: 3.4,
      fat: 4.3,
    ),
    Food(
      'Cream cheese (light)',
      Unit.g,
      _d,
      kcal: 160,
      protein: 8,
      carbs: 5,
      fat: 12,
    ),
    Food(
      'Eggs',
      Unit.pcs,
      _d,
      kcal: 143,
      protein: 12.6,
      carbs: 0.7,
      fat: 9.5,
      pieceGrams: 50,
    ),
    Food('Feta', Unit.g, _d, kcal: 264, protein: 14, carbs: 4, fat: 21),
    Food('Greek yogurt', Unit.g, _d, kcal: 75, protein: 10, carbs: 4, fat: 2),
    Food('Hummus', Unit.g, _d, kcal: 166, protein: 7.9, carbs: 14, fat: 9.6),
    Food('Milk', Unit.ml, _d, kcal: 47, protein: 3.4, carbs: 4.8, fat: 1.5),
    Food('Mozzarella', Unit.g, _d, kcal: 254, protein: 24, carbs: 2.8, fat: 16),
    Food('Parmesan', Unit.g, _d, kcal: 392, protein: 36, carbs: 3.2, fat: 26),
    Food('Skyr', Unit.g, _d, kcal: 63, protein: 11, carbs: 4, fat: 0.2),
    Food(
      'Sour cream',
      Unit.g,
      _d,
      kcal: 160,
      protein: 2.7,
      carbs: 3.5,
      fat: 15,
    ),
    // ── Carne, pește, tofu ──
    Food('Beef steak', Unit.g, _p, kcal: 155, protein: 22, carbs: 0, fat: 7.5),
    Food(
      'Chicken breast',
      Unit.g,
      _p,
      kcal: 120,
      protein: 22.5,
      carbs: 0,
      fat: 2.6,
    ),
    Food('Cod fillet', Unit.g, _p, kcal: 82, protein: 18, carbs: 0, fat: 0.7),
    Food(
      'Ham slices',
      Unit.g,
      _p,
      kcal: 110,
      protein: 18,
      carbs: 1.5,
      fat: 3.5,
    ),
    Food('Lean beef', Unit.g, _p, kcal: 140, protein: 21, carbs: 0, fat: 6),
    Food(
      'Lean beef mince',
      Unit.g,
      _p,
      kcal: 137,
      protein: 21,
      carbs: 0,
      fat: 5,
    ),
    Food('Pork loin', Unit.g, _p, kcal: 143, protein: 21, carbs: 0, fat: 6.5),
    Food(
      'Salmon fillet',
      Unit.g,
      _p,
      kcal: 208,
      protein: 20,
      carbs: 0,
      fat: 13,
    ),
    Food(
      'Smoked salmon',
      Unit.g,
      _p,
      kcal: 117,
      protein: 18,
      carbs: 0,
      fat: 4.3,
    ),
    Food('Tofu', Unit.g, _p, kcal: 145, protein: 15, carbs: 3, fat: 8.5),
    Food(
      'Turkey breast',
      Unit.g,
      _p,
      kcal: 111,
      protein: 24,
      carbs: 0,
      fat: 1.5,
    ),
    Food(
      'Turkey breast slices',
      Unit.g,
      _p,
      kcal: 100,
      protein: 19,
      carbs: 2.5,
      fat: 1.5,
    ),
    Food('Turkey mince', Unit.g, _p, kcal: 140, protein: 21, carbs: 0, fat: 6),
    // ── Cereale și panificație ──
    Food(
      'Brown rice',
      Unit.g,
      _gr,
      kcal: 370,
      protein: 7.9,
      carbs: 77,
      fat: 2.9,
    ),
    Food('Buckwheat', Unit.g, _gr, kcal: 343, protein: 13, carbs: 71, fat: 3.4),
    Food('Cornmeal', Unit.g, _gr, kcal: 362, protein: 8, carbs: 77, fat: 3.6),
    Food(
      'Couscous',
      Unit.g,
      _gr,
      kcal: 376,
      protein: 12.8,
      carbs: 77,
      fat: 0.6,
    ),
    Food('Granola', Unit.g, _gr, kcal: 450, protein: 9, carbs: 64, fat: 17),
    Food('Muesli', Unit.g, _gr, kcal: 360, protein: 10, carbs: 66, fat: 6),
    Food('Oats', Unit.g, _gr, kcal: 379, protein: 13, carbs: 67, fat: 6.5),
    Food(
      'Pita bread',
      Unit.pcs,
      _gr,
      kcal: 275,
      protein: 9,
      carbs: 55,
      fat: 1.2,
      pieceGrams: 60,
    ),
    Food('Quinoa', Unit.g, _gr, kcal: 368, protein: 14, carbs: 64, fat: 6),
    Food(
      'Rice cakes',
      Unit.pcs,
      _gr,
      kcal: 387,
      protein: 8,
      carbs: 81,
      fat: 2.8,
      pieceGrams: 9,
    ),
    Food(
      'Rye bread',
      Unit.pcs,
      _gr,
      kcal: 259,
      protein: 8.5,
      carbs: 48,
      fat: 3.3,
      pieceGrams: 35,
    ),
    Food('White rice', Unit.g, _gr, kcal: 360, protein: 7, carbs: 79, fat: 0.7),
    Food(
      'Whole-grain bread',
      Unit.pcs,
      _gr,
      kcal: 250,
      protein: 10,
      carbs: 43,
      fat: 3.5,
      pieceGrams: 40,
    ),
    Food(
      'Whole-wheat pasta',
      Unit.g,
      _gr,
      kcal: 350,
      protein: 13,
      carbs: 70,
      fat: 2.5,
    ),
    Food(
      'Whole-wheat tortillas',
      Unit.pcs,
      _gr,
      kcal: 300,
      protein: 9,
      carbs: 48,
      fat: 7.5,
      pieceGrams: 60,
    ),
    // ── Cămară ──
    Food(
      'Black beans (canned)',
      Unit.g,
      _pa,
      kcal: 110,
      protein: 7,
      carbs: 19,
      fat: 0.5,
    ),
    Food(
      'Canned tomatoes',
      Unit.g,
      _pa,
      kcal: 21,
      protein: 1.1,
      carbs: 3.9,
      fat: 0.2,
    ),
    Food('Chia seeds', Unit.g, _pa, kcal: 486, protein: 17, carbs: 42, fat: 31),
    Food(
      'Chickpeas (canned)',
      Unit.g,
      _pa,
      kcal: 139,
      protein: 7,
      carbs: 22,
      fat: 2.6,
    ),
    Food(
      'Coconut milk (light)',
      Unit.ml,
      _pa,
      kcal: 75,
      protein: 0.7,
      carbs: 2,
      fat: 7,
    ),
    Food('Flour', Unit.g, _pa, kcal: 364, protein: 10, carbs: 76, fat: 1),
    Food('Honey', Unit.g, _pa, kcal: 304, protein: 0.3, carbs: 82, fat: 0),
    Food(
      'Kidney beans (canned)',
      Unit.g,
      _pa,
      kcal: 115,
      protein: 7.8,
      carbs: 20,
      fat: 0.5,
    ),
    Food(
      'Peanut butter',
      Unit.g,
      _pa,
      kcal: 588,
      protein: 25,
      carbs: 20,
      fat: 50,
    ),
    Food(
      'Protein powder',
      Unit.g,
      _pa,
      kcal: 380,
      protein: 78,
      carbs: 8,
      fat: 5,
    ),
    Food(
      'Red lentils',
      Unit.g,
      _pa,
      kcal: 358,
      protein: 24,
      carbs: 60,
      fat: 2.2,
    ),
    Food(
      'Sweetcorn (canned)',
      Unit.g,
      _pa,
      kcal: 80,
      protein: 2.5,
      carbs: 15,
      fat: 1.2,
    ),
    Food(
      'Tuna (canned)',
      Unit.g,
      _pa,
      kcal: 116,
      protein: 26,
      carbs: 0,
      fat: 1,
    ),
    Food('Walnuts', Unit.g, _pa, kcal: 654, protein: 15, carbs: 14, fat: 65),
    Food(
      'White beans (canned)',
      Unit.g,
      _pa,
      kcal: 110,
      protein: 7,
      carbs: 19,
      fat: 0.4,
    ),
    // ── Uleiuri și sosuri ──
    Food('Olive oil', Unit.ml, _s, kcal: 810, protein: 0, carbs: 0, fat: 91),
    Food('Soy sauce', Unit.ml, _s, kcal: 60, protein: 8, carbs: 6, fat: 0),
    // ── Congelate ──
    Food('Edamame', Unit.g, _fr, kcal: 121, protein: 12, carbs: 9, fat: 5),
    Food(
      'Frozen berries',
      Unit.g,
      _fr,
      kcal: 50,
      protein: 0.8,
      carbs: 11,
      fat: 0.3,
    ),
    Food('Frozen peas', Unit.g, _fr, kcal: 77, protein: 5, carbs: 13, fat: 0.4),
    Food(
      'Green beans',
      Unit.g,
      _fr,
      kcal: 31,
      protein: 1.8,
      carbs: 7,
      fat: 0.2,
    ),
    Food('Shrimp', Unit.g, _fr, kcal: 80, protein: 18, carbs: 0.5, fat: 0.8),
  ];

  static List<Food> _custom = const [];
  static Map<String, Food>? _byName;

  /// Produsele adăugate de utilizator.
  static List<Food> get custom => _custom;

  static List<Food> get all => [..._custom, ...builtIn];

  /// După nume, fără să conteze literele mari.
  /// Alimentele din tabel au întâietate față de un produs cu același nume.
  static Map<String, Food> get byName => _byName ??= {
    for (final f in _custom) f.name.toLowerCase(): f,
    for (final f in builtIn) f.name.toLowerCase(): f,
  };

  static final Map<String, Food> _builtInByName = {
    for (final f in builtIn) f.name.toLowerCase(): f,
  };

  /// Doar din tabelul inclus (pentru rețetele aplicației).
  static Food? builtInFind(String name) => _builtInByName[name.toLowerCase()];

  static Food? find(String name) => byName[name.trim().toLowerCase()];

  static void setCustom(List<Food> foods) {
    _custom = List.unmodifiable(foods);
    _byName = null;
  }

  /// Valorile unui ingredient; `null` dacă alimentul nu e cunoscut.
  static Nutrients? ofIngredient(Ingredient i) =>
      find(i.name)?.nutrientsOf(i.amount, i.unit);

  /// Totalul ingredientelor (cele necunoscute nu contează).
  static Nutrients ofIngredients(Iterable<Ingredient> list) => list.fold(
    Nutrients.zero,
    (a, i) => a + (ofIngredient(i) ?? Nutrients.zero),
  );

  /// Toate ingredientele sunt în tabel, deci totalul e complet.
  static bool knowsAll(Iterable<Ingredient> list) =>
      list.every((i) => find(i.name) != null);

  /// Ingredientul pentru [amount] din [food], cu raionul alimentului.
  static Ingredient ingredient(Food food, double amount) =>
      Ingredient(food.name, amount, food.unit, food.aisle);
}
