import 'package:flutter/foundation.dart';

import '../models/nutrition.dart';
import 'foods.dart';

/// Biblioteca de rețete („opțiunile de dietă”). Rețetele incluse în
/// aplicație sunt completate de cele din tabelul `diet_options` (webapp),
/// vezi [Recipes.setRemote]. Numele ingredientelor sunt aceleași în toate
/// rețetele, ca lista de cumpărături să le poată aduna.
abstract final class Recipes {
  /// O rețetă inclusă: valorile nutriționale se calculează din ingrediente
  /// (vezi [Foods]), pentru o porție standard.
  static Recipe _r({
    required String id,
    required String name,
    required Set<MealSlot> slots,
    required int minutes,
    required List<(String, double)> items,
    List<String> tags = const [],
    List<String> steps = const [],
    List<String> spices = const [],
  }) {
    final ingredients = [
      for (final (food, amount) in items)
        Foods.ingredient(
          Foods.builtInFind(food) ?? (throw StateError('Unknown food: $food')),
          amount,
        ),
    ];
    final n = Foods.ofIngredients(ingredients);
    return Recipe(
      id: id,
      name: name,
      slots: slots,
      minutes: minutes,
      kcal: n.kcal.round(),
      protein: n.protein.round(),
      carbs: n.carbs.round(),
      fat: n.fat.round(),
      ingredients: ingredients,
      tags: tags,
      steps: steps,
      spices: spices,
    );
  }

  static final List<Recipe> builtIn = List.unmodifiable(<Recipe>[
    // ── Mic-dejun ────────────────────────────────────────────────
    _r(
      id: 'overnight-oats',
      name: 'Overnight oats with berries',
      slots: {MealSlot.breakfast},
      minutes: 5,
      tags: ['veggie', 'prep ahead'],
      items: [
        ('Oats', 60),
        ('Greek yogurt', 120),
        ('Milk', 100),
        ('Frozen berries', 80),
        ('Honey', 10),
      ],
      steps: [
        'Stir the oats, yogurt and milk together in a jar.',
        'Top with the berries and honey, close the lid.',
        'Leave in the fridge overnight. Eat cold.',
      ],
      spices: ['Cinnamon'],
    ),
    _r(
      id: 'veggie-omelette',
      name: 'Eggs with spinach & feta',
      slots: {MealSlot.breakfast, MealSlot.dinner},
      minutes: 12,
      tags: ['veggie', 'high protein'],
      items: [
        ('Eggs', 3),
        ('Spinach', 50),
        ('Feta', 30),
        ('Tomatoes', 1),
        ('Olive oil', 5),
      ],
      steps: [
        'Wilt the spinach in the oil over medium heat, 1 minute.',
        'Pour in the beaten eggs and cook gently until just set.',
        'Crumble the feta on top and serve with the sliced tomato.',
      ],
      spices: ['Salt', 'Black pepper'],
    ),
    _r(
      id: 'avocado-toast',
      name: 'Avocado toast with egg',
      slots: {MealSlot.breakfast},
      minutes: 8,
      tags: ['veggie'],
      items: [
        ('Whole-grain bread', 2),
        ('Avocado', 0.5),
        ('Eggs', 1),
        ('Lemon', 0.25),
      ],
      steps: [
        'Toast the bread and boil or poach the egg.',
        'Mash the avocado with a squeeze of lemon.',
        'Spread on the toast and top with the egg.',
      ],
      spices: ['Salt', 'Chili flakes'],
    ),
    _r(
      id: 'cottage-bowl',
      name: 'Cottage cheese & fruit bowl',
      slots: {MealSlot.breakfast, MealSlot.snack},
      minutes: 3,
      tags: ['veggie', 'high protein', 'quick'],
      items: [('Cottage cheese', 180), ('Banana', 1), ('Walnuts', 15)],
      steps: [
        'Spoon the cottage cheese into a bowl.',
        'Top with the sliced banana and chopped walnuts.',
      ],
      spices: ['Cinnamon'],
    ),
    _r(
      id: 'protein-pancakes',
      name: 'Banana protein pancakes',
      slots: {MealSlot.breakfast},
      minutes: 15,
      tags: ['veggie', 'high protein'],
      items: [('Oats', 50), ('Eggs', 2), ('Banana', 1), ('Greek yogurt', 80)],
      steps: [
        'Blend the oats, eggs and banana into a thick batter.',
        'Cook small pancakes in a non-stick pan, 2 minutes per side.',
        'Serve with the yogurt on top.',
      ],
      spices: ['Cinnamon'],
    ),
    _r(
      id: 'yogurt-berries',
      name: 'Greek yogurt with berries',
      slots: {MealSlot.breakfast, MealSlot.snack},
      minutes: 3,
      tags: ['veggie', 'high protein', 'quick'],
      items: [
        ('Greek yogurt', 250),
        ('Frozen berries', 100),
        ('Oats', 30),
        ('Honey', 10),
      ],
      steps: [
        'Thaw the berries for a few minutes (or overnight in the fridge).',
        'Layer the yogurt, berries and oats in a bowl.',
        'Finish with the honey.',
      ],
    ),
    _r(
      id: 'egg-wrap',
      name: 'Turkey & egg breakfast wrap',
      slots: {MealSlot.breakfast, MealSlot.lunch},
      minutes: 10,
      tags: ['high protein', 'quick'],
      items: [
        ('Whole-wheat tortillas', 1),
        ('Eggs', 2),
        ('Turkey breast slices', 60),
        ('Spinach', 30),
      ],
      steps: [
        'Scramble the eggs with the spinach.',
        'Warm the tortilla, add the turkey and the eggs.',
        'Roll up tightly and cut in half.',
      ],
      spices: ['Salt', 'Black pepper'],
    ),
    // ── Prânz ────────────────────────────────────────────────────
    _r(
      id: 'chicken-quinoa',
      name: 'Chicken quinoa bowl',
      slots: {MealSlot.lunch, MealSlot.dinner},
      minutes: 25,
      tags: ['high protein', 'prep ahead'],
      items: [
        ('Chicken breast', 150),
        ('Quinoa', 70),
        ('Cucumber', 0.5),
        ('Tomatoes', 1),
        ('Bell pepper', 0.5),
        ('Olive oil', 10),
        ('Lemon', 0.5),
      ],
      steps: [
        'Cook the quinoa in twice its volume of water, 15 minutes.',
        'Pan-fry the seasoned chicken, 6 minutes per side, then slice.',
        'Chop the vegetables and combine everything in a bowl.',
        'Dress with the olive oil and lemon juice.',
      ],
      spices: ['Salt', 'Black pepper', 'Paprika'],
    ),
    _r(
      id: 'chickpea-salad',
      name: 'Mediterranean chickpea salad',
      slots: {MealSlot.lunch},
      minutes: 10,
      tags: ['vegan', 'quick'],
      items: [
        ('Chickpeas (canned)', 200),
        ('Cucumber', 0.5),
        ('Tomatoes', 2),
        ('Red onion', 0.25),
        ('Olive oil', 10),
        ('Lemon', 0.5),
        ('Parsley', 10),
      ],
      steps: [
        'Rinse and drain the chickpeas.',
        'Dice the cucumber, tomatoes and onion; chop the parsley.',
        'Mix everything with the olive oil and lemon juice.',
      ],
      spices: ['Salt', 'Black pepper', 'Oregano'],
    ),
    _r(
      id: 'tuna-wrap',
      name: 'Tuna & veggie wrap',
      slots: {MealSlot.lunch},
      minutes: 8,
      tags: ['high protein', 'quick'],
      items: [
        ('Whole-wheat tortillas', 1),
        ('Tuna (canned)', 120),
        ('Greek yogurt', 40),
        ('Mixed salad leaves', 40),
        ('Bell pepper', 0.5),
      ],
      steps: [
        'Drain the tuna and mix it with the yogurt.',
        'Spread on the tortilla with the leaves and sliced pepper.',
        'Roll up and cut in half.',
      ],
      spices: ['Black pepper'],
    ),
    _r(
      id: 'lentil-soup',
      name: 'Red lentil soup',
      slots: {MealSlot.lunch, MealSlot.dinner},
      minutes: 30,
      tags: ['vegan', 'prep ahead'],
      items: [
        ('Red lentils', 80),
        ('Carrots', 1),
        ('Onion', 0.5),
        ('Garlic', 1),
        ('Canned tomatoes', 100),
        ('Olive oil', 5),
      ],
      steps: [
        'Soften the chopped onion, carrot and garlic in the oil.',
        'Add the rinsed lentils, tomatoes and 500 ml water.',
        'Simmer 20 minutes, then blend until smooth.',
      ],
      spices: ['Salt', 'Cumin', 'Black pepper'],
    ),
    _r(
      id: 'turkey-pasta',
      name: 'Turkey bolognese pasta',
      slots: {MealSlot.lunch, MealSlot.dinner},
      minutes: 30,
      tags: ['high protein'],
      items: [
        ('Whole-wheat pasta', 90),
        ('Turkey mince', 130),
        ('Canned tomatoes', 150),
        ('Onion', 0.5),
        ('Garlic', 1),
        ('Carrots', 0.5),
        ('Olive oil', 5),
      ],
      steps: [
        'Brown the mince with the onion, garlic and grated carrot.',
        'Add the tomatoes and simmer 15 minutes.',
        'Cook the pasta, drain and toss with the sauce.',
      ],
      spices: ['Salt', 'Oregano', 'Basil'],
    ),
    _r(
      id: 'beef-rice-bowl',
      name: 'Lean beef & rice bowl',
      slots: {MealSlot.lunch, MealSlot.dinner},
      minutes: 25,
      tags: ['high protein', 'prep ahead'],
      items: [
        ('Lean beef mince', 150),
        ('Brown rice', 70),
        ('Bell pepper', 0.5),
        ('Onion', 0.5),
        ('Soy sauce', 10),
      ],
      steps: [
        'Cook the rice according to the pack.',
        'Brown the beef with the onion and pepper, 8 minutes.',
        'Season with the soy sauce and serve over the rice.',
      ],
      spices: ['Garlic powder', 'Black pepper'],
    ),
    _r(
      id: 'chicken-caesar',
      name: 'Light chicken Caesar salad',
      slots: {MealSlot.lunch},
      minutes: 15,
      tags: ['high protein'],
      items: [
        ('Chicken breast', 150),
        ('Romaine lettuce', 0.5),
        ('Parmesan', 20),
        ('Whole-grain bread', 1),
        ('Greek yogurt', 50),
        ('Lemon', 0.25),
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
    _r(
      id: 'salmon-broccoli',
      name: 'Baked salmon with broccoli',
      slots: {MealSlot.dinner},
      minutes: 25,
      tags: ['high protein', 'omega-3'],
      items: [
        ('Salmon fillet', 150),
        ('Broccoli', 200),
        ('Sweet potato', 1),
        ('Olive oil', 10),
        ('Lemon', 0.5),
      ],
      steps: [
        'Heat the oven to 200 °C. Cube the sweet potato and roast 10 minutes.',
        'Add the salmon and broccoli, drizzle with the oil.',
        'Roast 12–15 minutes more and finish with lemon.',
      ],
      spices: ['Salt', 'Black pepper', 'Dill'],
    ),
    _r(
      id: 'tofu-stirfry',
      name: 'Tofu veggie stir-fry',
      slots: {MealSlot.dinner, MealSlot.lunch},
      minutes: 20,
      tags: ['vegan', 'high protein'],
      items: [
        ('Tofu', 180),
        ('Brown rice', 70),
        ('Broccoli', 100),
        ('Bell pepper', 0.5),
        ('Carrots', 0.5),
        ('Soy sauce', 15),
        ('Garlic', 1),
      ],
      steps: [
        'Cook the rice according to the pack.',
        'Fry the cubed tofu until golden, then set aside.',
        'Stir-fry the vegetables and garlic 5 minutes.',
        'Return the tofu, add the soy sauce and serve over the rice.',
      ],
      spices: ['Ginger', 'Chili flakes'],
    ),
    _r(
      id: 'chicken-veg-tray',
      name: 'Sheet-pan chicken & veggies',
      slots: {MealSlot.dinner},
      minutes: 35,
      tags: ['high protein', 'one pan'],
      items: [
        ('Chicken breast', 170),
        ('Zucchini', 0.5),
        ('Bell pepper', 0.5),
        ('Red onion', 0.5),
        ('Sweet potato', 1),
        ('Olive oil', 10),
      ],
      steps: [
        'Heat the oven to 210 °C.',
        'Cut everything into bite-size pieces and toss with oil and spices.',
        'Spread on a tray and roast 25–30 minutes, turning once.',
      ],
      spices: ['Salt', 'Paprika', 'Black pepper'],
    ),
    _r(
      id: 'bean-chili',
      name: 'Three-bean chili',
      slots: {MealSlot.dinner, MealSlot.lunch},
      minutes: 30,
      tags: ['vegan', 'prep ahead'],
      items: [
        ('Kidney beans (canned)', 150),
        ('Chickpeas (canned)', 80),
        ('Canned tomatoes', 200),
        ('Onion', 0.5),
        ('Bell pepper', 0.5),
      ],
      steps: [
        'Soften the onion and pepper in a pot.',
        'Add the drained beans, chickpeas and tomatoes.',
        'Simmer 20 minutes until thick.',
      ],
      spices: ['Paprika', 'Cumin', 'Chili flakes', 'Salt'],
    ),
    _r(
      id: 'greek-plate',
      name: 'Greek yogurt chicken plate',
      slots: {MealSlot.dinner, MealSlot.lunch},
      minutes: 20,
      tags: ['high protein'],
      items: [
        ('Chicken breast', 160),
        ('Greek yogurt', 80),
        ('Cucumber', 0.5),
        ('Whole-wheat tortillas', 1),
        ('Garlic', 1),
        ('Mixed salad leaves', 40),
      ],
      steps: [
        'Grill the chicken, then slice.',
        'Grate the cucumber and garlic into the yogurt for a quick tzatziki.',
        'Serve with the warm tortilla and salad leaves.',
      ],
      spices: ['Oregano', 'Salt', 'Black pepper'],
    ),
    _r(
      id: 'cod-potatoes',
      name: 'Baked cod with potatoes & green beans',
      slots: {MealSlot.dinner},
      minutes: 30,
      tags: ['high protein', 'light'],
      items: [
        ('Cod fillet', 180),
        ('Potatoes', 250),
        ('Green beans', 150),
        ('Olive oil', 10),
        ('Lemon', 0.5),
      ],
      steps: [
        'Heat the oven to 200 °C. Slice the potatoes and roast 15 minutes.',
        'Add the cod and green beans, drizzle with the oil.',
        'Bake 12 minutes more and finish with lemon.',
      ],
      spices: ['Salt', 'Black pepper', 'Dill'],
    ),
    // ── Gustări ──────────────────────────────────────────────────
    _r(
      id: 'apple-pb',
      name: 'Apple with peanut butter',
      slots: {MealSlot.snack},
      minutes: 2,
      tags: ['vegan', 'quick'],
      items: [('Apples', 1), ('Peanut butter', 25)],
      steps: ['Slice the apple and dip it in the peanut butter.'],
      spices: ['Cinnamon'],
    ),
    _r(
      id: 'hummus-veg',
      name: 'Hummus & veggie sticks',
      slots: {MealSlot.snack},
      minutes: 5,
      tags: ['vegan', 'quick'],
      items: [('Hummus', 70), ('Carrots', 1), ('Cucumber', 0.5)],
      steps: ['Cut the carrot and cucumber into sticks and dip.'],
    ),
    _r(
      id: 'yogurt-nuts',
      name: 'Greek yogurt & walnuts',
      slots: {MealSlot.snack},
      minutes: 2,
      tags: ['veggie', 'quick'],
      items: [('Greek yogurt', 150), ('Walnuts', 15), ('Honey', 5)],
      steps: ['Top the yogurt with the walnuts and honey.'],
    ),
    _r(
      id: 'boiled-eggs',
      name: 'Two boiled eggs & tomato',
      slots: {MealSlot.snack},
      minutes: 10,
      tags: ['veggie', 'prep ahead'],
      items: [('Eggs', 2), ('Tomatoes', 1)],
      steps: [
        'Boil the eggs for 9 minutes, then cool in cold water.',
        'Peel and serve with the sliced tomato.',
      ],
      spices: ['Salt', 'Black pepper'],
    ),
    _r(
      id: 'protein-shake',
      name: 'Banana protein shake',
      slots: {MealSlot.snack, MealSlot.breakfast},
      minutes: 3,
      tags: ['high protein', 'quick'],
      items: [('Milk', 250), ('Banana', 1), ('Protein powder', 30)],
      steps: ['Blend everything with a few ice cubes until smooth.'],
      spices: ['Cinnamon'],
    ),
    // ── Mic-dejun (nou) ──────────────────────────────────────────
    _r(
      id: 'porridge-banana',
      name: 'Oat porridge with banana & walnuts',
      slots: {MealSlot.breakfast},
      minutes: 10,
      tags: ['veggie'],
      items: [
        ('Oats', 50),
        ('Milk', 250),
        ('Banana', 1),
        ('Walnuts', 10),
        ('Honey', 5),
      ],
      steps: [
        'Simmer the oats in the milk for 5 minutes, stirring.',
        'Top with sliced banana, chopped walnuts and honey.',
      ],
      spices: ['Cinnamon'],
    ),
    _r(
      id: 'scrambled-eggs-toast',
      name: 'Scrambled eggs on toast',
      slots: {MealSlot.breakfast},
      minutes: 8,
      tags: ['veggie', 'quick'],
      items: [
        ('Eggs', 3),
        ('Whole-grain bread', 2),
        ('Butter', 5),
        ('Tomatoes', 1),
      ],
      steps: [
        'Melt the butter over low heat and add the beaten eggs.',
        'Stir slowly until soft and just set.',
        'Serve on toast with the sliced tomato.',
      ],
      spices: ['Salt', 'Black pepper'],
    ),
    _r(
      id: 'ham-cheese-omelette',
      name: 'Ham & cheese omelette',
      slots: {MealSlot.breakfast, MealSlot.dinner},
      minutes: 10,
      tags: ['high protein', 'quick'],
      items: [
        ('Eggs', 3),
        ('Ham slices', 50),
        ('Cheddar', 20),
        ('Bell pepper', 0.5),
      ],
      steps: [
        'Soften the diced pepper in a non-stick pan, 2 minutes.',
        'Pour in the beaten eggs, add the ham and grated cheese.',
        'Fold when the eggs are set.',
      ],
      spices: ['Salt', 'Black pepper'],
    ),
    _r(
      id: 'shakshuka',
      name: 'Shakshuka',
      slots: {MealSlot.breakfast, MealSlot.dinner},
      minutes: 20,
      tags: ['veggie'],
      items: [
        ('Eggs', 2),
        ('Canned tomatoes', 200),
        ('Bell pepper', 1),
        ('Onion', 0.5),
        ('Olive oil', 5),
        ('Whole-grain bread', 1),
      ],
      steps: [
        'Soften the onion and pepper in the oil, 5 minutes.',
        'Add the tomatoes and simmer for 8 minutes.',
        'Make two wells, crack in the eggs, cover and cook 5 minutes.',
        'Serve with the bread.',
      ],
      spices: ['Cumin', 'Paprika', 'Salt'],
    ),
    _r(
      id: 'muesli-milk',
      name: 'Muesli with milk & apple',
      slots: {MealSlot.breakfast},
      minutes: 3,
      tags: ['veggie', 'quick'],
      items: [('Muesli', 60), ('Milk', 200), ('Apples', 0.5)],
      steps: ['Pour the milk over the muesli and top with grated apple.'],
    ),
    _r(
      id: 'chia-pudding',
      name: 'Chia pudding with berries',
      slots: {MealSlot.breakfast, MealSlot.snack},
      minutes: 5,
      tags: ['veggie', 'prep ahead'],
      items: [
        ('Chia seeds', 25),
        ('Milk', 200),
        ('Greek yogurt', 100),
        ('Frozen berries', 80),
        ('Honey', 10),
      ],
      steps: [
        'Stir the chia into the milk and leave in the fridge overnight.',
        'Top with the yogurt, berries and honey.',
      ],
    ),
    _r(
      id: 'smoked-salmon-rye',
      name: 'Smoked salmon on rye',
      slots: {MealSlot.breakfast, MealSlot.lunch},
      minutes: 5,
      tags: ['high protein', 'quick'],
      items: [
        ('Rye bread', 2),
        ('Cream cheese (light)', 30),
        ('Smoked salmon', 70),
        ('Cucumber', 0.3),
      ],
      steps: [
        'Spread the cream cheese on the bread.',
        'Top with the salmon and thin cucumber slices.',
      ],
      spices: ['Dill', 'Black pepper'],
    ),
    _r(
      id: 'syrniki',
      name: 'Cottage cheese pancakes',
      slots: {MealSlot.breakfast},
      minutes: 20,
      tags: ['veggie', 'high protein'],
      items: [
        ('Cottage cheese', 200),
        ('Eggs', 1),
        ('Flour', 30),
        ('Olive oil', 5),
        ('Sour cream', 30),
      ],
      steps: [
        'Mix the cottage cheese, egg and flour into a soft dough.',
        'Shape 6 small patties and fry in the oil, 3 minutes a side.',
        'Serve with the sour cream.',
      ],
      spices: ['Cinnamon'],
    ),
    _r(
      id: 'french-toast',
      name: 'French toast with berries',
      slots: {MealSlot.breakfast},
      minutes: 12,
      tags: ['veggie'],
      items: [
        ('Whole-grain bread', 2),
        ('Eggs', 2),
        ('Milk', 50),
        ('Butter', 5),
        ('Frozen berries', 80),
      ],
      steps: [
        'Beat the eggs with the milk and soak the bread in it.',
        'Fry in the butter until golden on both sides.',
        'Top with the warmed berries.',
      ],
      spices: ['Cinnamon'],
    ),
    _r(
      id: 'granola-yogurt',
      name: 'Yogurt with granola & banana',
      slots: {MealSlot.breakfast, MealSlot.snack},
      minutes: 3,
      tags: ['veggie', 'quick'],
      items: [('Greek yogurt', 200), ('Granola', 40), ('Banana', 0.5)],
      steps: ['Spoon the yogurt into a bowl, top with granola and banana.'],
    ),
    _r(
      id: 'egg-muffins',
      name: 'Egg & spinach muffins',
      slots: {MealSlot.breakfast, MealSlot.snack},
      minutes: 25,
      tags: ['veggie', 'prep ahead', 'high protein'],
      items: [('Eggs', 3), ('Spinach', 40), ('Bell pepper', 0.5), ('Feta', 25)],
      steps: [
        'Beat the eggs, stir in chopped spinach, pepper and feta.',
        'Pour into 4 muffin cups and bake at 180 °C for 18 minutes.',
        'Keep in the fridge for up to 3 days.',
      ],
      spices: ['Black pepper'],
    ),
    _r(
      id: 'pb-banana-toast',
      name: 'Peanut butter & banana toast',
      slots: {MealSlot.breakfast},
      minutes: 4,
      tags: ['veggie', 'quick'],
      items: [('Whole-grain bread', 2), ('Peanut butter', 20), ('Banana', 1)],
      steps: ['Toast the bread, spread the peanut butter, add banana slices.'],
      spices: ['Cinnamon'],
    ),
    _r(
      id: 'tofu-scramble',
      name: 'Tofu scramble with spinach',
      slots: {MealSlot.breakfast},
      minutes: 12,
      tags: ['vegan', 'high protein'],
      items: [
        ('Tofu', 150),
        ('Spinach', 50),
        ('Tomatoes', 1),
        ('Olive oil', 5),
        ('Whole-grain bread', 1),
      ],
      steps: [
        'Crumble the tofu into the hot oil and cook for 5 minutes.',
        'Add the spinach and diced tomato, cook 2 more minutes.',
        'Serve with toast.',
      ],
      spices: ['Turmeric', 'Salt', 'Black pepper'],
    ),
    _r(
      id: 'buckwheat-milk',
      name: 'Buckwheat with milk',
      slots: {MealSlot.breakfast},
      minutes: 20,
      tags: ['veggie'],
      items: [('Buckwheat', 60), ('Milk', 250), ('Honey', 10)],
      steps: [
        'Rinse the buckwheat and simmer in 150 ml water for 15 minutes.',
        'Pour over the warm milk and add the honey.',
      ],
    ),
    _r(
      id: 'ham-cheese-sandwich',
      name: 'Ham & cheese sandwich',
      slots: {MealSlot.breakfast, MealSlot.lunch},
      minutes: 5,
      tags: ['quick'],
      items: [
        ('Whole-grain bread', 2),
        ('Ham slices', 60),
        ('Cheddar', 20),
        ('Cucumber', 0.3),
        ('Butter', 5),
      ],
      steps: [
        'Butter the bread thinly.',
        'Layer the ham, cheese and cucumber slices.',
      ],
    ),
    _r(
      id: 'polenta-feta',
      name: 'Polenta with feta, sour cream & egg',
      slots: {MealSlot.breakfast},
      minutes: 20,
      tags: ['veggie'],
      items: [('Cornmeal', 60), ('Feta', 40), ('Sour cream', 30), ('Eggs', 1)],
      steps: [
        'Whisk the cornmeal into 250 ml salted boiling water.',
        'Cook on low for 12 minutes, stirring often.',
        'Serve with crumbled feta, sour cream and a fried egg.',
      ],
      spices: ['Salt'],
    ),
    _r(
      id: 'breakfast-burrito',
      name: 'Breakfast burrito',
      slots: {MealSlot.breakfast, MealSlot.lunch},
      minutes: 12,
      tags: ['veggie'],
      items: [
        ('Whole-wheat tortillas', 1),
        ('Eggs', 2),
        ('Black beans (canned)', 60),
        ('Cheddar', 15),
        ('Tomatoes', 1),
      ],
      steps: [
        'Scramble the eggs and warm the beans.',
        'Fill the tortilla with eggs, beans, cheese and diced tomato.',
        'Roll up tightly and toast in a dry pan.',
      ],
      spices: ['Cumin', 'Chili flakes', 'Salt'],
    ),
    _r(
      id: 'skyr-apple',
      name: 'Skyr with apple & walnuts',
      slots: {MealSlot.breakfast, MealSlot.snack},
      minutes: 3,
      tags: ['veggie', 'high protein', 'quick'],
      items: [('Skyr', 200), ('Apples', 1), ('Walnuts', 15), ('Honey', 5)],
      steps: ['Top the skyr with diced apple, walnuts and honey.'],
      spices: ['Cinnamon'],
    ),
    _r(
      id: 'protein-oatmeal',
      name: 'Protein oatmeal',
      slots: {MealSlot.breakfast},
      minutes: 8,
      tags: ['veggie', 'high protein'],
      items: [
        ('Oats', 50),
        ('Milk', 200),
        ('Protein powder', 25),
        ('Banana', 0.5),
      ],
      steps: [
        'Cook the oats in the milk for 4 minutes.',
        'Take off the heat and stir in the protein powder.',
        'Top with banana slices.',
      ],
      spices: ['Cinnamon'],
    ),
    _r(
      id: 'eggs-rye-veg',
      name: 'Boiled eggs, rye bread & vegetables',
      slots: {MealSlot.breakfast},
      minutes: 10,
      tags: ['veggie'],
      items: [
        ('Eggs', 2),
        ('Rye bread', 2),
        ('Cottage cheese', 50),
        ('Cucumber', 0.5),
        ('Tomatoes', 1),
      ],
      steps: [
        'Boil the eggs for 8 minutes, then cool in cold water.',
        'Spread the cottage cheese on the bread, serve with the vegetables.',
      ],
      spices: ['Salt', 'Black pepper', 'Dill'],
    ),
    _r(
      id: 'rice-cakes-pb',
      name: 'Rice cakes with peanut butter & banana',
      slots: {MealSlot.breakfast, MealSlot.snack},
      minutes: 3,
      tags: ['vegan', 'quick'],
      items: [('Rice cakes', 3), ('Peanut butter', 20), ('Banana', 1)],
      steps: ['Spread the peanut butter on the rice cakes, top with banana.'],
    ),
    _r(
      id: 'green-smoothie',
      name: 'Green protein smoothie',
      slots: {MealSlot.breakfast},
      minutes: 4,
      tags: ['veggie', 'high protein', 'quick'],
      items: [
        ('Spinach', 40),
        ('Banana', 1),
        ('Milk', 250),
        ('Protein powder', 25),
        ('Oats', 30),
      ],
      steps: ['Blend everything until smooth, about 1 minute.'],
    ),

    // ── Prânz și cină (nou) ──────────────────────────────────────
    _r(
      id: 'teriyaki-chicken-rice',
      name: 'Honey-soy chicken with rice',
      slots: {MealSlot.lunch, MealSlot.dinner},
      minutes: 25,
      tags: ['high protein'],
      items: [
        ('Chicken breast', 150),
        ('White rice', 70),
        ('Broccoli', 120),
        ('Carrots', 1),
        ('Soy sauce', 15),
        ('Honey', 5),
      ],
      steps: [
        'Cook the rice. Steam the broccoli and sliced carrot.',
        'Brown the diced chicken in a hot pan, 6 minutes.',
        'Add the soy sauce and honey, toss until glossy.',
      ],
      spices: ['Ginger', 'Garlic powder'],
    ),
    _r(
      id: 'chicken-noodle-soup',
      name: 'Chicken noodle soup',
      slots: {MealSlot.lunch, MealSlot.dinner},
      minutes: 35,
      tags: ['high protein'],
      items: [
        ('Chicken breast', 120),
        ('Whole-wheat pasta', 40),
        ('Potatoes', 100),
        ('Carrots', 1),
        ('Onion', 0.5),
        ('Parsley', 5),
      ],
      steps: [
        'Simmer the chicken, onion, carrot and potato in 600 ml water, 20 minutes.',
        'Take out the chicken, shred it and return it to the pot.',
        'Add the pasta and cook 8 minutes. Finish with parsley.',
      ],
      spices: ['Salt', 'Black pepper', 'Bay leaf'],
    ),
    _r(
      id: 'beef-goulash',
      name: 'Beef goulash with potatoes',
      slots: {MealSlot.lunch, MealSlot.dinner},
      minutes: 60,
      tags: ['high protein', 'prep ahead'],
      items: [
        ('Lean beef', 150),
        ('Potatoes', 200),
        ('Onion', 1),
        ('Bell pepper', 1),
        ('Canned tomatoes', 100),
        ('Olive oil', 5),
      ],
      steps: [
        'Brown the diced beef and onion in the oil.',
        'Add paprika, tomatoes and 300 ml water. Simmer 35 minutes.',
        'Add the potatoes and pepper, cook 20 more minutes.',
      ],
      spices: ['Paprika', 'Cumin', 'Salt', 'Bay leaf'],
    ),
    _r(
      id: 'spaghetti-bolognese',
      name: 'Spaghetti bolognese',
      slots: {MealSlot.lunch, MealSlot.dinner},
      minutes: 30,
      tags: ['high protein'],
      items: [
        ('Whole-wheat pasta', 80),
        ('Lean beef mince', 120),
        ('Canned tomatoes', 150),
        ('Onion', 0.5),
        ('Olive oil', 5),
        ('Parmesan', 10),
      ],
      steps: [
        'Brown the mince and onion in the oil, 6 minutes.',
        'Add the tomatoes and simmer 15 minutes.',
        'Serve over the cooked pasta with grated parmesan.',
      ],
      spices: ['Oregano', 'Basil', 'Salt', 'Black pepper'],
    ),
    _r(
      id: 'tuna-pasta-salad',
      name: 'Tuna pasta salad',
      slots: {MealSlot.lunch},
      minutes: 15,
      tags: ['high protein', 'prep ahead'],
      items: [
        ('Whole-wheat pasta', 70),
        ('Tuna (canned)', 100),
        ('Sweetcorn (canned)', 50),
        ('Cucumber', 0.5),
        ('Greek yogurt', 50),
      ],
      steps: [
        'Cook the pasta, rinse under cold water.',
        'Mix with the tuna, corn, diced cucumber and yogurt.',
      ],
      spices: ['Salt', 'Black pepper', 'Dill'],
    ),
    _r(
      id: 'burrito-bowl',
      name: 'Chicken burrito bowl',
      slots: {MealSlot.lunch, MealSlot.dinner},
      minutes: 25,
      tags: ['high protein'],
      items: [
        ('Brown rice', 60),
        ('Chicken breast', 130),
        ('Black beans (canned)', 80),
        ('Sweetcorn (canned)', 50),
        ('Tomatoes', 1),
        ('Avocado', 0.25),
      ],
      steps: [
        'Cook the rice. Season and pan-fry the chicken, then slice.',
        'Warm the beans and corn.',
        'Build the bowl with rice, chicken, beans, corn, tomato and avocado.',
      ],
      spices: ['Cumin', 'Paprika', 'Salt'],
    ),
    _r(
      id: 'chicken-hummus-pita',
      name: 'Chicken & hummus pita',
      slots: {MealSlot.lunch},
      minutes: 15,
      tags: ['high protein'],
      items: [
        ('Pita bread', 1),
        ('Chicken breast', 120),
        ('Hummus', 40),
        ('Cucumber', 0.3),
        ('Tomatoes', 1),
      ],
      steps: [
        'Pan-fry the chicken strips, 6 minutes.',
        'Spread hummus inside the warm pita and fill with chicken and vegetables.',
      ],
      spices: ['Paprika', 'Salt'],
    ),
    _r(
      id: 'caprese-chicken-sandwich',
      name: 'Chicken & mozzarella sandwich',
      slots: {MealSlot.lunch},
      minutes: 15,
      tags: ['high protein'],
      items: [
        ('Whole-grain bread', 2),
        ('Chicken breast', 100),
        ('Mozzarella', 50),
        ('Tomatoes', 1),
        ('Spinach', 20),
      ],
      steps: [
        'Grill or pan-fry the chicken, then slice.',
        'Layer chicken, mozzarella, tomato and spinach on the bread.',
      ],
      spices: ['Basil', 'Black pepper'],
    ),
    _r(
      id: 'pork-buckwheat',
      name: 'Pork loin with buckwheat & salad',
      slots: {MealSlot.lunch, MealSlot.dinner},
      minutes: 25,
      tags: ['high protein'],
      items: [
        ('Pork loin', 150),
        ('Buckwheat', 60),
        ('Cucumber', 0.5),
        ('Tomatoes', 1),
        ('Sour cream', 20),
      ],
      steps: [
        'Simmer the buckwheat in 150 ml water for 15 minutes.',
        'Pan-fry the pork, 4 minutes a side, rest 3 minutes.',
        'Serve with a cucumber-tomato salad and the sour cream.',
      ],
      spices: ['Salt', 'Black pepper', 'Dill'],
    ),
    _r(
      id: 'stuffed-peppers',
      name: 'Stuffed peppers',
      slots: {MealSlot.lunch, MealSlot.dinner},
      minutes: 50,
      tags: ['high protein', 'prep ahead'],
      items: [
        ('Bell pepper', 2),
        ('Lean beef mince', 120),
        ('White rice', 40),
        ('Onion', 0.5),
        ('Canned tomatoes', 150),
        ('Sour cream', 20),
      ],
      steps: [
        'Mix the mince, raw rice and chopped onion. Fill the peppers.',
        'Stand them in a pot, pour over the tomatoes and 200 ml water.',
        'Cover and simmer 40 minutes. Serve with sour cream.',
      ],
      spices: ['Salt', 'Black pepper', 'Dill', 'Paprika'],
    ),
    _r(
      id: 'bean-soup',
      name: 'White bean soup',
      slots: {MealSlot.lunch, MealSlot.dinner},
      minutes: 30,
      tags: ['vegan'],
      items: [
        ('White beans (canned)', 200),
        ('Carrots', 1),
        ('Onion', 0.5),
        ('Bell pepper', 0.5),
        ('Canned tomatoes', 100),
        ('Olive oil', 5),
        ('Whole-grain bread', 1),
      ],
      steps: [
        'Soften the onion, carrot and pepper in the oil, 5 minutes.',
        'Add the beans, tomatoes and 400 ml water. Simmer 20 minutes.',
        'Serve with the bread.',
      ],
      spices: ['Thyme', 'Bay leaf', 'Salt'],
    ),
    _r(
      id: 'chicken-shawarma-wrap',
      name: 'Chicken shawarma wrap',
      slots: {MealSlot.lunch},
      minutes: 20,
      tags: ['high protein'],
      items: [
        ('Whole-wheat tortillas', 1),
        ('Chicken breast', 140),
        ('Greek yogurt', 50),
        ('Cucumber', 0.3),
        ('Tomatoes', 1),
        ('Mixed salad leaves', 20),
      ],
      steps: [
        'Season the chicken strips and pan-fry, 7 minutes.',
        'Mix the yogurt with grated cucumber for the sauce.',
        'Fill the tortilla with chicken, leaves, tomato and sauce.',
      ],
      spices: ['Cumin', 'Paprika', 'Garlic powder', 'Salt'],
    ),
    _r(
      id: 'salmon-poke',
      name: 'Salmon poke bowl',
      slots: {MealSlot.lunch},
      minutes: 25,
      tags: ['high protein'],
      items: [
        ('White rice', 50),
        ('Salmon fillet', 120),
        ('Edamame', 50),
        ('Cucumber', 0.5),
        ('Avocado', 0.25),
        ('Soy sauce', 10),
      ],
      steps: [
        'Cook the rice and the edamame.',
        'Bake or pan-fry the salmon, 8 minutes, then flake.',
        'Arrange everything on the rice and drizzle with soy sauce.',
      ],
      spices: ['Sesame seeds', 'Ginger'],
    ),
    _r(
      id: 'egg-fried-rice',
      name: 'Egg fried rice with peas',
      slots: {MealSlot.lunch, MealSlot.dinner},
      minutes: 20,
      tags: ['veggie'],
      items: [
        ('Brown rice', 60),
        ('Eggs', 2),
        ('Frozen peas', 80),
        ('Spring onion', 2),
        ('Soy sauce', 10),
        ('Olive oil', 5),
      ],
      steps: [
        'Cook the rice and let it cool (or use yesterday’s).',
        'Scramble the eggs in the oil, push aside, add rice and peas.',
        'Stir-fry 4 minutes, add soy sauce and spring onion.',
      ],
      spices: ['Ginger', 'Garlic powder'],
    ),
    _r(
      id: 'quinoa-feta-salad',
      name: 'Quinoa, chickpea & feta salad',
      slots: {MealSlot.lunch},
      minutes: 20,
      tags: ['veggie', 'prep ahead'],
      items: [
        ('Quinoa', 60),
        ('Chickpeas (canned)', 80),
        ('Feta', 40),
        ('Cucumber', 0.5),
        ('Tomatoes', 1),
        ('Olive oil', 5),
      ],
      steps: [
        'Cook the quinoa and let it cool.',
        'Mix with chickpeas, diced vegetables, feta and oil.',
      ],
      spices: ['Oregano', 'Salt', 'Black pepper'],
    ),
    _r(
      id: 'turkey-meatballs',
      name: 'Turkey meatballs in tomato sauce',
      slots: {MealSlot.lunch, MealSlot.dinner},
      minutes: 35,
      tags: ['high protein', 'prep ahead'],
      items: [
        ('Turkey mince', 150),
        ('Onion', 0.5),
        ('Parsley', 5),
        ('Canned tomatoes', 150),
        ('Brown rice', 60),
      ],
      steps: [
        'Mix the mince with grated onion and parsley, roll 8 balls.',
        'Simmer them in the tomatoes for 20 minutes.',
        'Serve with the cooked rice.',
      ],
      spices: ['Salt', 'Black pepper', 'Oregano'],
    ),
    _r(
      id: 'chicken-pilaf',
      name: 'Chicken pilaf',
      slots: {MealSlot.lunch, MealSlot.dinner},
      minutes: 40,
      tags: ['high protein'],
      items: [
        ('Chicken breast', 140),
        ('White rice', 70),
        ('Carrots', 1),
        ('Onion', 0.5),
        ('Garlic', 2),
        ('Olive oil', 10),
      ],
      steps: [
        'Brown the diced chicken, onion and carrot strips in the oil.',
        'Add the rice, garlic and 160 ml hot water.',
        'Cover and cook on low for 20 minutes without stirring.',
      ],
      spices: ['Cumin', 'Turmeric', 'Salt', 'Black pepper'],
    ),
    _r(
      id: 'lentil-curry',
      name: 'Lentil & spinach curry with rice',
      slots: {MealSlot.lunch, MealSlot.dinner},
      minutes: 30,
      tags: ['vegan'],
      items: [
        ('Red lentils', 70),
        ('Coconut milk (light)', 100),
        ('Canned tomatoes', 100),
        ('Spinach', 60),
        ('Onion', 0.5),
        ('Brown rice', 40),
      ],
      steps: [
        'Soften the onion, add curry powder, lentils, tomatoes and coconut milk.',
        'Add 200 ml water and simmer 18 minutes.',
        'Stir in the spinach and serve with rice.',
      ],
      spices: ['Curry powder', 'Ginger', 'Salt'],
    ),
    _r(
      id: 'turkey-avocado-sandwich',
      name: 'Turkey & avocado sandwich',
      slots: {MealSlot.lunch},
      minutes: 5,
      tags: ['quick'],
      items: [
        ('Whole-grain bread', 2),
        ('Turkey breast slices', 80),
        ('Avocado', 0.25),
        ('Mixed salad leaves', 20),
        ('Tomatoes', 1),
      ],
      steps: [
        'Mash the avocado onto the bread.',
        'Layer the turkey, leaves and tomato slices.',
      ],
      spices: ['Salt', 'Black pepper'],
    ),
    _r(
      id: 'tuna-nicoise',
      name: 'Tuna niçoise salad',
      slots: {MealSlot.lunch, MealSlot.dinner},
      minutes: 20,
      tags: ['high protein'],
      items: [
        ('Tuna (canned)', 100),
        ('Eggs', 1),
        ('Potatoes', 150),
        ('Green beans', 80),
        ('Mixed salad leaves', 40),
        ('Olive oil', 10),
      ],
      steps: [
        'Boil the potatoes 15 minutes; add the beans and egg for the last 8.',
        'Arrange on the leaves with the tuna and halved egg.',
        'Dress with the oil.',
      ],
      spices: ['Salt', 'Black pepper', 'Mustard'],
    ),

    // ── Cină (nou) ───────────────────────────────────────────────
    _r(
      id: 'garlic-shrimp-pasta',
      name: 'Garlic shrimp with zucchini & pasta',
      slots: {MealSlot.dinner},
      minutes: 20,
      tags: ['high protein'],
      items: [
        ('Shrimp', 150),
        ('Zucchini', 1),
        ('Whole-wheat pasta', 50),
        ('Garlic', 2),
        ('Olive oil', 10),
        ('Parmesan', 10),
      ],
      steps: [
        'Cook the pasta. Slice the zucchini into thin ribbons.',
        'Fry the garlic in the oil, add the shrimp, 3 minutes.',
        'Toss in the zucchini and pasta for 2 minutes, finish with parmesan.',
      ],
      spices: ['Chili flakes', 'Salt'],
    ),
    _r(
      id: 'chicken-mushrooms',
      name: 'Creamy chicken & mushrooms with rice',
      slots: {MealSlot.dinner},
      minutes: 25,
      tags: ['high protein'],
      items: [
        ('Chicken breast', 150),
        ('Mushrooms', 150),
        ('Onion', 0.5),
        ('Sour cream', 40),
        ('Brown rice', 50),
      ],
      steps: [
        'Cook the rice. Brown the chicken pieces, 6 minutes.',
        'Add onion and mushrooms, cook until golden.',
        'Stir in the sour cream and a splash of water, simmer 3 minutes.',
      ],
      spices: ['Thyme', 'Salt', 'Black pepper'],
    ),
    _r(
      id: 'pork-potato-cabbage',
      name: 'Pork loin, potatoes & cabbage salad',
      slots: {MealSlot.dinner},
      minutes: 30,
      tags: ['high protein'],
      items: [
        ('Pork loin', 150),
        ('Potatoes', 200),
        ('Cabbage', 150),
        ('Olive oil', 10),
      ],
      steps: [
        'Boil the potatoes, 18 minutes.',
        'Pan-fry the pork, 4 minutes a side.',
        'Shred the cabbage, toss with oil, salt and a pinch of dill.',
      ],
      spices: ['Salt', 'Black pepper', 'Dill'],
    ),
    _r(
      id: 'turkey-couscous',
      name: 'Turkey steak with couscous & vegetables',
      slots: {MealSlot.dinner, MealSlot.lunch},
      minutes: 20,
      tags: ['high protein'],
      items: [
        ('Turkey breast', 150),
        ('Couscous', 50),
        ('Zucchini', 0.5),
        ('Bell pepper', 1),
        ('Olive oil', 10),
      ],
      steps: [
        'Pour 80 ml boiling water over the couscous, cover 5 minutes.',
        'Grill the turkey and the sliced vegetables in the oil.',
      ],
      spices: ['Paprika', 'Oregano', 'Salt'],
    ),
    _r(
      id: 'cottage-veg-salad',
      name: 'Cottage cheese & vegetable plate',
      slots: {MealSlot.dinner},
      minutes: 5,
      tags: ['veggie', 'high protein', 'quick'],
      items: [
        ('Cottage cheese', 200),
        ('Cucumber', 0.5),
        ('Tomatoes', 1),
        ('Spring onion', 1),
        ('Rye bread', 1),
      ],
      steps: [
        'Mix the cottage cheese with chopped vegetables, serve with the bread.',
      ],
      spices: ['Dill', 'Salt', 'Black pepper'],
    ),
    _r(
      id: 'steak-green-beans',
      name: 'Beef steak with potatoes & green beans',
      slots: {MealSlot.dinner},
      minutes: 25,
      tags: ['high protein'],
      items: [
        ('Beef steak', 150),
        ('Potatoes', 200),
        ('Green beans', 150),
        ('Olive oil', 5),
        ('Butter', 5),
      ],
      steps: [
        'Boil the potatoes, 18 minutes; steam the beans for the last 6.',
        'Sear the steak in the hot oil, 3 minutes a side, rest 5 minutes.',
        'Toss the vegetables with the butter.',
      ],
      spices: ['Salt', 'Black pepper', 'Garlic powder'],
    ),
    _r(
      id: 'chicken-fajitas',
      name: 'Chicken fajitas',
      slots: {MealSlot.dinner, MealSlot.lunch},
      minutes: 20,
      tags: ['high protein'],
      items: [
        ('Whole-wheat tortillas', 2),
        ('Chicken breast', 120),
        ('Bell pepper', 1),
        ('Red onion', 0.5),
        ('Greek yogurt', 40),
      ],
      steps: [
        'Fry the chicken strips with the sliced pepper and onion, 8 minutes.',
        'Fill the warm tortillas and top with yogurt.',
      ],
      spices: ['Cumin', 'Paprika', 'Chili flakes', 'Salt'],
    ),
  ]);

  static List<Recipe> _remote = const [];
  static List<Recipe> _custom = const [];
  static Set<String> _hidden = const {};
  static List<Recipe>? _all;
  static List<Recipe>? _available;
  static Map<String, Recipe>? _byId;

  /// Crește când se schimbă lista (rețete noi din webapp sau ale tale).
  static final revision = ValueNotifier<int>(0);

  /// Toate rețetele: cele din aplicație, înlocuite sau completate de cele
  /// din baza de date (același `id` = versiunea din baza de date), plus
  /// rețetele create de utilizator.
  static List<Recipe> get all => _all ??= [
    for (final r in builtIn)
      if (!_remote.any((x) => x.id == r.id)) r,
    ..._remote,
    ..._custom,
  ];

  static Map<String, Recipe> get byId =>
      _byId ??= {for (final r in all) r.id: r};

  /// Rețetele create de utilizator.
  static List<Recipe> get custom => _custom;

  /// Rețetele eliminate de utilizator: nu mai intră în plan, alternative
  /// sau liste, dar mesele deja planificate cu ele se văd în continuare.
  static Set<String> get hidden => _hidden;

  static bool isHidden(String id) => _hidden.contains(id);

  /// Rețetele din care se poate alege (fără cele eliminate).
  static List<Recipe> get available => _available ??= [
    for (final r in all)
      if (!_hidden.contains(r.id)) r,
  ];

  static void setHidden(Set<String> ids) {
    _hidden = Set.unmodifiable(ids);
    _changed();
  }

  /// Rețetele venite din tabelul `diet_options`.
  static void setRemote(List<Recipe> recipes) {
    _remote = List.unmodifiable(recipes.where((r) => !r.custom));
    _changed();
  }

  /// Rețetele utilizatorului (vezi `MyKitchen`).
  static void setCustom(List<Recipe> recipes) {
    _custom = List.unmodifiable(recipes);
    _changed();
  }

  static void _changed() {
    _all = null;
    _available = null;
    _byId = null;
    revision.value++;
  }

  static List<Recipe> forSlot(MealSlot slot) =>
      available.where((r) => r.slots.contains(slot)).toList();

  /// Toate ingredientele cunoscute (pentru cămară), după nume.
  static Map<String, Ingredient> get catalog => {
    for (final f in Foods.all) f.name: Foods.ingredient(f, f.defaultAmount),
    for (final r in all)
      for (final i in r.ingredients) i.name: i,
  };
}
