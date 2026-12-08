import 'package:flutter_test/flutter_test.dart';
import 'package:sarcini/data/recipes.dart';
import 'package:sarcini/models/day.dart';
import 'package:sarcini/models/diet.dart';
import 'package:sarcini/models/meal_plan.dart';
import 'package:sarcini/models/nutrition.dart';
import 'package:sarcini/models/settings.dart';
import 'package:sarcini/services/diet_planner.dart';
import 'package:sarcini/services/recipe_repository.dart';
import 'package:sarcini/services/shopping_list.dart';
import 'package:shared_preferences/shared_preferences.dart';

DayTotals totalsOf(Map<MealSlot, PlannedMeal> day) => DayTotals.of([
  for (final e in day.entries)
    (e.key, e.value, Recipes.byId[e.value.recipeId]!),
]);

void main() {
  group('NutritionModel', () {
    const man = BodyProfile(
      sex: Sex.male,
      age: 34,
      heightCm: 180,
      weightKg: 82,
      activity: ActivityLevel.moderate,
    );

    test('caloriile recomandate (Mifflin-St Jeor)', () {
      expect(NutritionModel.recommendedCalories(man), 2750);
      expect(
        NutritionModel.recommendedCalories(
          const BodyProfile(
            sex: Sex.male,
            age: 34,
            heightCm: 180,
            weightKg: 82,
            activity: ActivityLevel.moderate,
            goal: WeightGoal.lose,
          ),
        ),
        2350,
      );
      expect(
        NutritionModel.recommendedCalories(
          const BodyProfile(
            sex: Sex.female,
            age: 30,
            heightCm: 165,
            weightKg: 65,
          ),
        ),
        1900,
      );
    });

    test('proteinele recomandate și profil incomplet', () {
      expect(NutritionModel.recommendedProtein(man), 130);
      expect(NutritionModel.proteinRange(120), '120–130 g');
      expect(NutritionModel.recommendedCalories(const BodyProfile()), isNull);
      expect(NutritionModel.recommendedProtein(const BodyProfile()), isNull);
    });
  });

  group('DietPlanner', () {
    const targets = DayTargets(kcal: 2200, proteinMin: 120, proteinMax: 130);

    for (final structure in MealStructure.values) {
      test('7 zile pe ținta de calorii și proteine: ${structure.name}', () {
        final prefs = DietPrefs(
          fasting: structure.fasting,
          structure: structure,
        ).normalized();
        final week = DietPlanner.generate(
          days: 7,
          prefs: prefs,
          targets: targets,
          recipes: Recipes.all,
        );
        expect(week, hasLength(7));
        final dayTargets = targets.scaled(structure.coverage);
        for (final day in week) {
          expect(day.keys.toSet(), structure.slots.toSet());
          final t = totalsOf(day);
          expect(t.kcalOnTarget(dayTargets), isTrue, reason: '${t.kcal} kcal');
          expect(
            t.proteinOnTarget(dayTargets),
            isTrue,
            reason: '${t.protein} g protein',
          );
          for (final m in day.values) {
            expect(m.portion, inInclusiveRange(0.5, 2.5));
          }
        }
      });
    }

    test('micul-dejun preferat apare în fiecare zi', () {
      final week = DietPlanner.generate(
        days: 7,
        prefs: const DietPrefs(breakfastId: 'yogurt-berries'),
        targets: targets,
        recipes: Recipes.all,
      );
      for (final day in week) {
        expect(day[MealSlot.breakfast]!.recipeId, 'yogurt-berries');
      }
    });

    test('cu post, prima masă poate fi și un mic-dejun', () {
      const prefs = DietPrefs(
        fasting: true,
        structure: MealStructure.fastingTwoMeals,
      );
      final first = DietPlanner.optionsFor(MealSlot.lunch, prefs, Recipes.all);
      expect(first.any((r) => r.slots.contains(MealSlot.breakfast)), isTrue);
      expect(prefs.labelOf(MealSlot.lunch), 'First meal');
    });

    test('mesele păstrate rămân, iar restul completează ziua', () {
      final kept = {
        MealSlot.breakfast: const PlannedMeal(recipeId: 'yogurt-berries'),
      };
      final week = DietPlanner.generate(
        days: 1,
        prefs: const DietPrefs(),
        targets: targets,
        recipes: Recipes.all,
        keep: {0: kept},
      );
      expect(week.first.containsKey(MealSlot.breakfast), isFalse);
      final day = {...kept, ...week.first};
      expect(totalsOf(day).kcalOnTarget(targets), isTrue);
    });

    test('alternativele: cea mai bună primă, porții calculate', () {
      final options = DietPlanner.alternatives(
        slot: MealSlot.lunch,
        day: const {},
        prefs: const DietPrefs(),
        targets: targets,
        recipes: Recipes.all,
      );
      expect(options, isNotEmpty);
      for (var i = 1; i < options.length; i++) {
        expect(options[i].score, greaterThanOrEqualTo(options[i - 1].score));
      }
      expect(
        options.every((o) => o.recipe.slots.contains(MealSlot.lunch)),
        isTrue,
      );
    });
  });

  group('setări', () {
    test('JSON vechi sau greșit se citește în siguranță', () {
      final s = AppSettings.fromJson({
        'proteinGoal': 9999,
        'calorieTarget': 50,
        'diet': {'structure': 'nope', 'fasting': true},
      });
      expect(s.proteinGoal, 250);
      expect(s.calorieTarget, isNull);
      expect(s.diet.structure.fasting, isTrue);
    });

    test('caloriile: alese de utilizator sau recomandate', () {
      const s = AppSettings();
      expect(s.calories, NutritionModel.fallbackCalories);
      expect(s.copyWith(calorieTarget: () => 1800).calories, 1800);
      final back = AppSettings.fromJson(
        s.copyWith(calorieTarget: () => 1800).toJson(),
      );
      expect(back.calorieTarget, 1800);
    });
  });

  group('rețete din baza de date', () {
    Map<String, dynamic> row(String id) => {
      'id': id,
      'name': 'Test bowl',
      'meal_types': ['lunch'],
      'kcal': 500,
      'protein_g': 40,
      'prep_minutes': 10,
      'steps': ['Cook.', ' '],
      'spices': ['Salt'],
      'diet_option_ingredients': [
        {'position': 2, 'name': 'Rice', 'amount': 80, 'unit': 'g'},
        {
          'position': 1,
          'name': 'Chicken breast',
          'amount': 150,
          'unit': 'g',
          'aisle': 'protein',
        },
      ],
    };

    tearDown(() => Recipes.setRemote(const []));

    test('Recipe.fromJson: valid, ordonat; invalid → null', () {
      final r = Recipe.fromJson(row('test-bowl'))!;
      expect(r.ingredients.first.name, 'Chicken breast');
      expect(r.steps, ['Cook.']);
      expect(Recipe.fromJson(r.toJson())!.kcal, 500);
      expect(Recipe.fromJson({...row('x'), 'kcal': 0}), isNull);
      expect(Recipe.fromJson({...row('x'), 'meal_types': []}), isNull);
      expect(
        Recipe.fromJson({...row('x'), 'diet_option_ingredients': []}),
        isNull,
      );
    });

    test(
      'RecipeRepository: încarcă, salvează și merge fără internet',
      () async {
        SharedPreferences.setMockInitialValues({});
        await RecipeRepository.load(fetch: () async => [row('test-bowl')]);
        expect(Recipes.byId['test-bowl'], isNotNull);

        Recipes.setRemote(const []);
        await RecipeRepository.load(
          fetch: () async => throw Exception('offline'),
        );
        expect(Recipes.byId['test-bowl'], isNotNull, reason: 'din cache');
        expect(Recipes.all.length, Recipes.builtIn.length + 1);
      },
    );
  });

  group('lista de cumpărături', () {
    test('cantitățile țin cont de porție și persoane; condimente separat', () {
      final today = DateTime(2026, 12, 8);
      final r =
          Recipes.byId['chicken-quinoa'] ??
          Recipes.forSlot(MealSlot.lunch).first;
      final list = ShoppingList.build(
        plan: {
          dayKey(today): {
            MealSlot.lunch: PlannedMeal(
              recipeId: r.id,
              portion: 1.5,
              servings: 2,
            ),
          },
        },
        recipes: Recipes.byId,
        from: today,
        days: 1,
      );
      final first = r.ingredients.first;
      final line = list.toBuy.firstWhere((l) => l.name == first.name);
      expect(line.needed, closeTo(first.amount * 2.5, 0.01));
      if (r.spices.isNotEmpty) {
        expect(list.spices.map((s) => s.name), containsAll(r.spices));
      }
    });

    test('formatIngredient', () {
      expect(formatIngredient(63, Unit.g), '65 g');
      expect(formatIngredient(12.4, Unit.g), '12 g');
      expect(formatIngredient(1250, Unit.ml), '1.25 L');
      expect(formatIngredient(1.5, Unit.pcs), '1½ pcs');
      expect(formatIngredient(0.5, Unit.pcs), '½ pc');
    });
  });
}
