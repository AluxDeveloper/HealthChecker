import '../models/nutrition.dart';

/// Biblioteca de rețete. Numele ingredientelor sunt aceleași în toate
/// rețetele, ca lista de cumpărături să le poată aduna.
abstract final class Recipes {
  static const _v = Aisle.vegetables;
  static const _f = Aisle.fruit;
  static const _d = Aisle.dairy;
  static const _p = Aisle.protein;
  static const _gr = Aisle.grains;
  static const _pa = Aisle.pantry;
  static const _s = Aisle.spices;
  static const _fr = Aisle.frozen;

  static const all = <Recipe>[
    // ── Mic-dejun ────────────────────────────────────────────────
    Recipe(
      id: 'overnight-oats',
      name: 'Overnight oats with berries',
      emoji: '🥣',
      slots: {MealSlot.breakfast},
      minutes: 5,
      kcal: 380,
      protein: 18,
      tags: ['veggie', 'prep ahead'],
      ingredients: [
        Ingredient('Oats', 60, Unit.g, _gr),
        Ingredient('Greek yogurt', 120, Unit.g, _d),
        Ingredient('Milk', 100, Unit.ml, _d),
        Ingredient('Frozen berries', 80, Unit.g, _fr),
        Ingredient('Honey', 10, Unit.g, _pa),
      ],
    ),
    Recipe(
      id: 'veggie-omelette',
      name: 'Spinach & feta omelette',
      emoji: '🍳',
      slots: {MealSlot.breakfast, MealSlot.dinner},
      minutes: 12,
      kcal: 340,
      protein: 24,
      tags: ['veggie', 'high protein'],
      ingredients: [
        Ingredient('Eggs', 3, Unit.pcs, _d),
        Ingredient('Spinach', 50, Unit.g, _v),
        Ingredient('Feta', 30, Unit.g, _d),
        Ingredient('Tomatoes', 1, Unit.pcs, _v),
        Ingredient('Olive oil', 5, Unit.ml, _s),
      ],
    ),
    Recipe(
      id: 'avocado-toast',
      name: 'Avocado toast with egg',
      emoji: '🥑',
      slots: {MealSlot.breakfast},
      minutes: 8,
      kcal: 420,
      protein: 17,
      tags: ['veggie'],
      ingredients: [
        Ingredient('Whole-grain bread', 2, Unit.pcs, _gr),
        Ingredient('Avocado', 0.5, Unit.pcs, _f),
        Ingredient('Eggs', 1, Unit.pcs, _d),
        Ingredient('Lemon', 0.25, Unit.pcs, _f),
      ],
    ),
    Recipe(
      id: 'cottage-bowl',
      name: 'Cottage cheese & fruit bowl',
      emoji: '🍓',
      slots: {MealSlot.breakfast, MealSlot.snack},
      minutes: 3,
      kcal: 260,
      protein: 22,
      tags: ['veggie', 'high protein'],
      ingredients: [
        Ingredient('Cottage cheese', 180, Unit.g, _d),
        Ingredient('Banana', 1, Unit.pcs, _f),
        Ingredient('Walnuts', 15, Unit.g, _pa),
      ],
    ),
    Recipe(
      id: 'protein-pancakes',
      name: 'Banana protein pancakes',
      emoji: '🥞',
      slots: {MealSlot.breakfast},
      minutes: 15,
      kcal: 410,
      protein: 26,
      tags: ['veggie', 'high protein'],
      ingredients: [
        Ingredient('Oats', 50, Unit.g, _gr),
        Ingredient('Eggs', 2, Unit.pcs, _d),
        Ingredient('Banana', 1, Unit.pcs, _f),
        Ingredient('Greek yogurt', 80, Unit.g, _d),
      ],
    ),

    // ── Prânz ────────────────────────────────────────────────────
    Recipe(
      id: 'chicken-quinoa',
      name: 'Chicken quinoa bowl',
      emoji: '🥗',
      slots: {MealSlot.lunch, MealSlot.dinner},
      minutes: 25,
      kcal: 540,
      protein: 42,
      tags: ['high protein', 'prep ahead'],
      ingredients: [
        Ingredient('Chicken breast', 150, Unit.g, _p),
        Ingredient('Quinoa', 70, Unit.g, _gr),
        Ingredient('Cucumber', 0.5, Unit.pcs, _v),
        Ingredient('Tomatoes', 1, Unit.pcs, _v),
        Ingredient('Bell pepper', 0.5, Unit.pcs, _v),
        Ingredient('Olive oil', 10, Unit.ml, _s),
        Ingredient('Lemon', 0.5, Unit.pcs, _f),
      ],
    ),
    Recipe(
      id: 'chickpea-salad',
      name: 'Mediterranean chickpea salad',
      emoji: '🫘',
      slots: {MealSlot.lunch},
      minutes: 10,
      kcal: 460,
      protein: 19,
      tags: ['vegan', 'quick'],
      ingredients: [
        Ingredient('Chickpeas (canned)', 200, Unit.g, _pa),
        Ingredient('Cucumber', 0.5, Unit.pcs, _v),
        Ingredient('Tomatoes', 2, Unit.pcs, _v),
        Ingredient('Red onion', 0.25, Unit.pcs, _v),
        Ingredient('Olive oil', 10, Unit.ml, _s),
        Ingredient('Lemon', 0.5, Unit.pcs, _f),
        Ingredient('Parsley', 10, Unit.g, _v),
      ],
    ),
    Recipe(
      id: 'tuna-wrap',
      name: 'Tuna & veggie wrap',
      emoji: '🌯',
      slots: {MealSlot.lunch},
      minutes: 8,
      kcal: 450,
      protein: 34,
      tags: ['high protein', 'quick'],
      ingredients: [
        Ingredient('Whole-wheat tortillas', 1, Unit.pcs, _gr),
        Ingredient('Tuna (canned)', 120, Unit.g, _pa),
        Ingredient('Greek yogurt', 40, Unit.g, _d),
        Ingredient('Mixed salad leaves', 40, Unit.g, _v),
        Ingredient('Bell pepper', 0.5, Unit.pcs, _v),
      ],
    ),
    Recipe(
      id: 'lentil-soup',
      name: 'Red lentil soup',
      emoji: '🍲',
      slots: {MealSlot.lunch, MealSlot.dinner},
      minutes: 30,
      kcal: 390,
      protein: 21,
      tags: ['vegan', 'prep ahead'],
      ingredients: [
        Ingredient('Red lentils', 80, Unit.g, _pa),
        Ingredient('Carrots', 1, Unit.pcs, _v),
        Ingredient('Onion', 0.5, Unit.pcs, _v),
        Ingredient('Garlic', 1, Unit.pcs, _v),
        Ingredient('Canned tomatoes', 100, Unit.g, _pa),
        Ingredient('Olive oil', 5, Unit.ml, _s),
        Ingredient('Cumin', 2, Unit.g, _s),
      ],
    ),
    Recipe(
      id: 'turkey-pasta',
      name: 'Turkey bolognese pasta',
      emoji: '🍝',
      slots: {MealSlot.lunch, MealSlot.dinner},
      minutes: 30,
      kcal: 610,
      protein: 41,
      tags: ['high protein'],
      ingredients: [
        Ingredient('Whole-wheat pasta', 90, Unit.g, _gr),
        Ingredient('Turkey mince', 130, Unit.g, _p),
        Ingredient('Canned tomatoes', 150, Unit.g, _pa),
        Ingredient('Onion', 0.5, Unit.pcs, _v),
        Ingredient('Garlic', 1, Unit.pcs, _v),
        Ingredient('Carrots', 0.5, Unit.pcs, _v),
        Ingredient('Olive oil', 5, Unit.ml, _s),
      ],
    ),

    // ── Cină ─────────────────────────────────────────────────────
    Recipe(
      id: 'salmon-broccoli',
      name: 'Baked salmon with broccoli',
      emoji: '🐟',
      slots: {MealSlot.dinner},
      minutes: 25,
      kcal: 520,
      protein: 38,
      tags: ['high protein', 'omega-3'],
      ingredients: [
        Ingredient('Salmon fillet', 150, Unit.g, _p),
        Ingredient('Broccoli', 200, Unit.g, _v),
        Ingredient('Sweet potato', 1, Unit.pcs, _v),
        Ingredient('Olive oil', 10, Unit.ml, _s),
        Ingredient('Lemon', 0.5, Unit.pcs, _f),
      ],
    ),
    Recipe(
      id: 'tofu-stirfry',
      name: 'Tofu veggie stir-fry',
      emoji: '🥢',
      slots: {MealSlot.dinner, MealSlot.lunch},
      minutes: 20,
      kcal: 480,
      protein: 27,
      tags: ['vegan', 'high protein'],
      ingredients: [
        Ingredient('Tofu', 180, Unit.g, _p),
        Ingredient('Brown rice', 70, Unit.g, _gr),
        Ingredient('Broccoli', 100, Unit.g, _v),
        Ingredient('Bell pepper', 0.5, Unit.pcs, _v),
        Ingredient('Carrots', 0.5, Unit.pcs, _v),
        Ingredient('Soy sauce', 15, Unit.ml, _s),
        Ingredient('Garlic', 1, Unit.pcs, _v),
      ],
    ),
    Recipe(
      id: 'chicken-veg-tray',
      name: 'Sheet-pan chicken & veggies',
      emoji: '🍗',
      slots: {MealSlot.dinner},
      minutes: 35,
      kcal: 530,
      protein: 44,
      tags: ['high protein', 'one pan'],
      ingredients: [
        Ingredient('Chicken breast', 170, Unit.g, _p),
        Ingredient('Zucchini', 0.5, Unit.pcs, _v),
        Ingredient('Bell pepper', 0.5, Unit.pcs, _v),
        Ingredient('Red onion', 0.5, Unit.pcs, _v),
        Ingredient('Sweet potato', 1, Unit.pcs, _v),
        Ingredient('Olive oil', 10, Unit.ml, _s),
        Ingredient('Paprika', 2, Unit.g, _s),
      ],
    ),
    Recipe(
      id: 'bean-chili',
      name: 'Three-bean chili',
      emoji: '🌶️',
      slots: {MealSlot.dinner, MealSlot.lunch},
      minutes: 30,
      kcal: 470,
      protein: 23,
      tags: ['vegan', 'prep ahead'],
      ingredients: [
        Ingredient('Kidney beans (canned)', 150, Unit.g, _pa),
        Ingredient('Chickpeas (canned)', 80, Unit.g, _pa),
        Ingredient('Canned tomatoes', 200, Unit.g, _pa),
        Ingredient('Onion', 0.5, Unit.pcs, _v),
        Ingredient('Bell pepper', 0.5, Unit.pcs, _v),
        Ingredient('Paprika', 2, Unit.g, _s),
        Ingredient('Cumin', 2, Unit.g, _s),
      ],
    ),
    Recipe(
      id: 'greek-plate',
      name: 'Greek yogurt chicken plate',
      emoji: '🥙',
      slots: {MealSlot.dinner, MealSlot.lunch},
      minutes: 20,
      kcal: 500,
      protein: 46,
      tags: ['high protein'],
      ingredients: [
        Ingredient('Chicken breast', 160, Unit.g, _p),
        Ingredient('Greek yogurt', 80, Unit.g, _d),
        Ingredient('Cucumber', 0.5, Unit.pcs, _v),
        Ingredient('Whole-wheat tortillas', 1, Unit.pcs, _gr),
        Ingredient('Garlic', 1, Unit.pcs, _v),
        Ingredient('Mixed salad leaves', 40, Unit.g, _v),
      ],
    ),

    // ── Gustări ──────────────────────────────────────────────────
    Recipe(
      id: 'apple-pb',
      name: 'Apple with peanut butter',
      emoji: '🍏',
      slots: {MealSlot.snack},
      minutes: 2,
      kcal: 250,
      protein: 7,
      tags: ['vegan', 'quick'],
      ingredients: [
        Ingredient('Apples', 1, Unit.pcs, _f),
        Ingredient('Peanut butter', 25, Unit.g, _pa),
      ],
    ),
    Recipe(
      id: 'hummus-veg',
      name: 'Hummus & veggie sticks',
      emoji: '🥕',
      slots: {MealSlot.snack},
      minutes: 5,
      kcal: 210,
      protein: 8,
      tags: ['vegan', 'quick'],
      ingredients: [
        Ingredient('Hummus', 70, Unit.g, _d),
        Ingredient('Carrots', 1, Unit.pcs, _v),
        Ingredient('Cucumber', 0.5, Unit.pcs, _v),
      ],
    ),
    Recipe(
      id: 'yogurt-nuts',
      name: 'Greek yogurt & walnuts',
      emoji: '🥜',
      slots: {MealSlot.snack},
      minutes: 2,
      kcal: 230,
      protein: 18,
      tags: ['veggie', 'quick'],
      ingredients: [
        Ingredient('Greek yogurt', 150, Unit.g, _d),
        Ingredient('Walnuts', 15, Unit.g, _pa),
        Ingredient('Honey', 5, Unit.g, _pa),
      ],
    ),
    Recipe(
      id: 'boiled-eggs',
      name: 'Two boiled eggs & tomato',
      emoji: '🥚',
      slots: {MealSlot.snack},
      minutes: 10,
      kcal: 170,
      protein: 13,
      tags: ['veggie', 'prep ahead'],
      ingredients: [
        Ingredient('Eggs', 2, Unit.pcs, _d),
        Ingredient('Tomatoes', 1, Unit.pcs, _v),
      ],
    ),
  ];

  static final Map<String, Recipe> byId = {for (final r in all) r.id: r};

  static List<Recipe> forSlot(MealSlot slot) =>
      all.where((r) => r.slots.contains(slot)).toList();

  /// Toate ingredientele cunoscute (pentru cămară), după nume.
  static final Map<String, Ingredient> catalog = {
    for (final r in all)
      for (final i in r.ingredients) i.name: i,
  };
}
