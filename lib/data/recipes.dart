import 'package:flutter/foundation.dart';

import '../models/nutrition.dart';

/// Biblioteca de rețete („opțiunile de dietă”). Rețetele incluse în
/// aplicație sunt completate de cele din tabelul `diet_options` (webapp),
/// vezi [Recipes.setRemote]. Numele ingredientelor sunt aceleași în toate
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

  static const builtIn = <Recipe>[
    // ── Mic-dejun ────────────────────────────────────────────────
    Recipe(
      id: 'overnight-oats',
      name: 'Overnight oats with berries',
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
      steps: [
        'Stir the oats, yogurt and milk together in a jar.',
        'Top with the berries and honey, close the lid.',
        'Leave in the fridge overnight. Eat cold.',
      ],
      spices: ['Cinnamon'],
    ),
    Recipe(
      id: 'veggie-omelette',
      name: 'Eggs with spinach & feta',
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
      steps: [
        'Wilt the spinach in the oil over medium heat, 1 minute.',
        'Pour in the beaten eggs and cook gently until just set.',
        'Crumble the feta on top and serve with the sliced tomato.',
      ],
      spices: ['Salt', 'Black pepper'],
    ),
    Recipe(
      id: 'avocado-toast',
      name: 'Avocado toast with egg',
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
      steps: [
        'Toast the bread and boil or poach the egg.',
        'Mash the avocado with a squeeze of lemon.',
        'Spread on the toast and top with the egg.',
      ],
      spices: ['Salt', 'Chili flakes'],
    ),
    Recipe(
      id: 'cottage-bowl',
      name: 'Cottage cheese & fruit bowl',
      slots: {MealSlot.breakfast, MealSlot.snack},
      minutes: 3,
      kcal: 260,
      protein: 22,
      tags: ['veggie', 'high protein', 'quick'],
      ingredients: [
        Ingredient('Cottage cheese', 180, Unit.g, _d),
        Ingredient('Banana', 1, Unit.pcs, _f),
        Ingredient('Walnuts', 15, Unit.g, _pa),
      ],
      steps: [
        'Spoon the cottage cheese into a bowl.',
        'Top with the sliced banana and chopped walnuts.',
      ],
      spices: ['Cinnamon'],
    ),
    Recipe(
      id: 'protein-pancakes',
      name: 'Banana protein pancakes',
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
      steps: [
        'Blend the oats, eggs and banana into a thick batter.',
        'Cook small pancakes in a non-stick pan, 2 minutes per side.',
        'Serve with the yogurt on top.',
      ],
      spices: ['Cinnamon'],
    ),
    Recipe(
      id: 'yogurt-berries',
      name: 'Greek yogurt with berries',
      slots: {MealSlot.breakfast, MealSlot.snack},
      minutes: 3,
      kcal: 370,
      protein: 29,
      tags: ['veggie', 'high protein', 'quick'],
      ingredients: [
        Ingredient('Greek yogurt', 250, Unit.g, _d),
        Ingredient('Frozen berries', 100, Unit.g, _fr),
        Ingredient('Oats', 30, Unit.g, _gr),
        Ingredient('Honey', 10, Unit.g, _pa),
      ],
      steps: [
        'Thaw the berries for a few minutes (or overnight in the fridge).',
        'Layer the yogurt, berries and oats in a bowl.',
        'Finish with the honey.',
      ],
    ),
    Recipe(
      id: 'egg-wrap',
      name: 'Turkey & egg breakfast wrap',
      slots: {MealSlot.breakfast, MealSlot.lunch},
      minutes: 10,
      kcal: 400,
      protein: 31,
      tags: ['high protein', 'quick'],
      ingredients: [
        Ingredient('Whole-wheat tortillas', 1, Unit.pcs, _gr),
        Ingredient('Eggs', 2, Unit.pcs, _d),
        Ingredient('Turkey breast slices', 60, Unit.g, _p),
        Ingredient('Spinach', 30, Unit.g, _v),
      ],
      steps: [
        'Scramble the eggs with the spinach.',
        'Warm the tortilla, add the turkey and the eggs.',
        'Roll up tightly and cut in half.',
      ],
      spices: ['Salt', 'Black pepper'],
    ),
    // ── Prânz ────────────────────────────────────────────────────
    Recipe(
      id: 'chicken-quinoa',
      name: 'Chicken quinoa bowl',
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
      steps: [
        'Cook the quinoa in twice its volume of water, 15 minutes.',
        'Pan-fry the seasoned chicken, 6 minutes per side, then slice.',
        'Chop the vegetables and combine everything in a bowl.',
        'Dress with the olive oil and lemon juice.',
      ],
      spices: ['Salt', 'Black pepper', 'Paprika'],
    ),
    Recipe(
      id: 'chickpea-salad',
      name: 'Mediterranean chickpea salad',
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
      steps: [
        'Rinse and drain the chickpeas.',
        'Dice the cucumber, tomatoes and onion; chop the parsley.',
        'Mix everything with the olive oil and lemon juice.',
      ],
      spices: ['Salt', 'Black pepper', 'Oregano'],
    ),
    Recipe(
      id: 'tuna-wrap',
      name: 'Tuna & veggie wrap',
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
      steps: [
        'Drain the tuna and mix it with the yogurt.',
        'Spread on the tortilla with the leaves and sliced pepper.',
        'Roll up and cut in half.',
      ],
      spices: ['Black pepper'],
    ),
    Recipe(
      id: 'lentil-soup',
      name: 'Red lentil soup',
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
      ],
      steps: [
        'Soften the chopped onion, carrot and garlic in the oil.',
        'Add the rinsed lentils, tomatoes and 500 ml water.',
        'Simmer 20 minutes, then blend until smooth.',
      ],
      spices: ['Salt', 'Cumin', 'Black pepper'],
    ),
    Recipe(
      id: 'turkey-pasta',
      name: 'Turkey bolognese pasta',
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
      steps: [
        'Brown the mince with the onion, garlic and grated carrot.',
        'Add the tomatoes and simmer 15 minutes.',
        'Cook the pasta, drain and toss with the sauce.',
      ],
      spices: ['Salt', 'Oregano', 'Basil'],
    ),
    Recipe(
      id: 'beef-rice-bowl',
      name: 'Lean beef & rice bowl',
      slots: {MealSlot.lunch, MealSlot.dinner},
      minutes: 25,
      kcal: 520,
      protein: 38,
      tags: ['high protein', 'prep ahead'],
      ingredients: [
        Ingredient('Lean beef mince', 150, Unit.g, _p),
        Ingredient('Brown rice', 70, Unit.g, _gr),
        Ingredient('Bell pepper', 0.5, Unit.pcs, _v),
        Ingredient('Onion', 0.5, Unit.pcs, _v),
        Ingredient('Soy sauce', 10, Unit.ml, _s),
      ],
      steps: [
        'Cook the rice according to the pack.',
        'Brown the beef with the onion and pepper, 8 minutes.',
        'Season with the soy sauce and serve over the rice.',
      ],
      spices: ['Garlic powder', 'Black pepper'],
    ),
    Recipe(
      id: 'chicken-caesar',
      name: 'Light chicken Caesar salad',
      slots: {MealSlot.lunch},
      minutes: 15,
      kcal: 410,
      protein: 49,
      tags: ['high protein'],
      ingredients: [
        Ingredient('Chicken breast', 150, Unit.g, _p),
        Ingredient('Romaine lettuce', 0.5, Unit.pcs, _v),
        Ingredient('Parmesan', 20, Unit.g, _d),
        Ingredient('Whole-grain bread', 1, Unit.pcs, _gr),
        Ingredient('Greek yogurt', 50, Unit.g, _d),
        Ingredient('Lemon', 0.25, Unit.pcs, _f),
      ],
      steps: [
        'Grill the chicken, 6 minutes per side, then slice.',
        'Toast the bread and cut it into croutons.',
        'Mix the yogurt, lemon juice and half the parmesan into a dressing.',
        'Toss with the lettuce, chicken and croutons; top with the rest.',
      ],
      spices: ['Black pepper', 'Garlic powder'],
    ),
    // ── Cină ─────────────────────────────────────────────────────
    Recipe(
      id: 'salmon-broccoli',
      name: 'Baked salmon with broccoli',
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
      steps: [
        'Heat the oven to 200 °C. Cube the sweet potato and roast 10 minutes.',
        'Add the salmon and broccoli, drizzle with the oil.',
        'Roast 12–15 minutes more and finish with lemon.',
      ],
      spices: ['Salt', 'Black pepper', 'Dill'],
    ),
    Recipe(
      id: 'tofu-stirfry',
      name: 'Tofu veggie stir-fry',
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
      steps: [
        'Cook the rice according to the pack.',
        'Fry the cubed tofu until golden, then set aside.',
        'Stir-fry the vegetables and garlic 5 minutes.',
        'Return the tofu, add the soy sauce and serve over the rice.',
      ],
      spices: ['Ginger', 'Chili flakes'],
    ),
    Recipe(
      id: 'chicken-veg-tray',
      name: 'Sheet-pan chicken & veggies',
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
      ],
      steps: [
        'Heat the oven to 210 °C.',
        'Cut everything into bite-size pieces and toss with oil and spices.',
        'Spread on a tray and roast 25–30 minutes, turning once.',
      ],
      spices: ['Salt', 'Paprika', 'Black pepper'],
    ),
    Recipe(
      id: 'bean-chili',
      name: 'Three-bean chili',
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
      ],
      steps: [
        'Soften the onion and pepper in a pot.',
        'Add the drained beans, chickpeas and tomatoes.',
        'Simmer 20 minutes until thick.',
      ],
      spices: ['Paprika', 'Cumin', 'Chili flakes', 'Salt'],
    ),
    Recipe(
      id: 'greek-plate',
      name: 'Greek yogurt chicken plate',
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
      steps: [
        'Grill the chicken, then slice.',
        'Grate the cucumber and garlic into the yogurt for a quick tzatziki.',
        'Serve with the warm tortilla and salad leaves.',
      ],
      spices: ['Oregano', 'Salt', 'Black pepper'],
    ),
    Recipe(
      id: 'cod-potatoes',
      name: 'Baked cod with potatoes & green beans',
      slots: {MealSlot.dinner},
      minutes: 30,
      kcal: 470,
      protein: 41,
      tags: ['high protein', 'light'],
      ingredients: [
        Ingredient('Cod fillet', 180, Unit.g, _p),
        Ingredient('Potatoes', 250, Unit.g, _v),
        Ingredient('Green beans', 150, Unit.g, _fr),
        Ingredient('Olive oil', 10, Unit.ml, _s),
        Ingredient('Lemon', 0.5, Unit.pcs, _f),
      ],
      steps: [
        'Heat the oven to 200 °C. Slice the potatoes and roast 15 minutes.',
        'Add the cod and green beans, drizzle with the oil.',
        'Bake 12 minutes more and finish with lemon.',
      ],
      spices: ['Salt', 'Black pepper', 'Dill'],
    ),
    // ── Gustări ──────────────────────────────────────────────────
    Recipe(
      id: 'apple-pb',
      name: 'Apple with peanut butter',
      slots: {MealSlot.snack},
      minutes: 2,
      kcal: 250,
      protein: 7,
      tags: ['vegan', 'quick'],
      ingredients: [
        Ingredient('Apples', 1, Unit.pcs, _f),
        Ingredient('Peanut butter', 25, Unit.g, _pa),
      ],
      steps: ['Slice the apple and dip it in the peanut butter.'],
      spices: ['Cinnamon'],
    ),
    Recipe(
      id: 'hummus-veg',
      name: 'Hummus & veggie sticks',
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
      steps: ['Cut the carrot and cucumber into sticks and dip.'],
    ),
    Recipe(
      id: 'yogurt-nuts',
      name: 'Greek yogurt & walnuts',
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
      steps: ['Top the yogurt with the walnuts and honey.'],
    ),
    Recipe(
      id: 'boiled-eggs',
      name: 'Two boiled eggs & tomato',
      slots: {MealSlot.snack},
      minutes: 10,
      kcal: 170,
      protein: 13,
      tags: ['veggie', 'prep ahead'],
      ingredients: [
        Ingredient('Eggs', 2, Unit.pcs, _d),
        Ingredient('Tomatoes', 1, Unit.pcs, _v),
      ],
      steps: [
        'Boil the eggs for 9 minutes, then cool in cold water.',
        'Peel and serve with the sliced tomato.',
      ],
      spices: ['Salt', 'Black pepper'],
    ),
    Recipe(
      id: 'protein-shake',
      name: 'Banana protein shake',
      slots: {MealSlot.snack, MealSlot.breakfast},
      minutes: 3,
      kcal: 330,
      protein: 32,
      tags: ['high protein', 'quick'],
      ingredients: [
        Ingredient('Milk', 250, Unit.ml, _d),
        Ingredient('Banana', 1, Unit.pcs, _f),
        Ingredient('Protein powder', 30, Unit.g, _pa),
      ],
      steps: ['Blend everything with a few ice cubes until smooth.'],
      spices: ['Cinnamon'],
    ),
  ];

  static List<Recipe> _remote = const [];
  static List<Recipe>? _all;
  static Map<String, Recipe>? _byId;

  /// Crește când se schimbă lista (rețete noi din webapp).
  static final revision = ValueNotifier<int>(0);

  /// Toate rețetele: cele din aplicație, înlocuite sau completate de cele
  /// din baza de date (același `id` = versiunea din baza de date).
  static List<Recipe> get all => _all ??= [
    for (final r in builtIn)
      if (!_remote.any((x) => x.id == r.id)) r,
    ..._remote,
  ];

  static Map<String, Recipe> get byId =>
      _byId ??= {for (final r in all) r.id: r};

  /// Rețetele venite din tabelul `diet_options`.
  static void setRemote(List<Recipe> recipes) {
    _remote = List.unmodifiable(recipes);
    _all = null;
    _byId = null;
    revision.value++;
  }

  static List<Recipe> forSlot(MealSlot slot) =>
      all.where((r) => r.slots.contains(slot)).toList();

  /// Toate ingredientele cunoscute (pentru cămară), după nume.
  static Map<String, Ingredient> get catalog => {
    for (final r in all)
      for (final i in r.ingredients) i.name: i,
  };
}
