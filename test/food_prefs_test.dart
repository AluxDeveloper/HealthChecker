import 'package:flutter_test/flutter_test.dart';
import 'package:sarcini/data/food_allergens.dart';
import 'package:sarcini/data/foods.dart';
import 'package:sarcini/data/recipes.dart';
import 'package:sarcini/models/allergen.dart';
import 'package:sarcini/models/diet.dart';
import 'package:sarcini/models/meal_plan.dart';
import 'package:sarcini/models/nutrition.dart';
import 'package:sarcini/models/settings.dart';
import 'package:sarcini/services/my_kitchen.dart';
import 'package:sarcini/services/plan_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

Recipe dbRecipe(String ingredient) => Recipe(
  id: 'db-test',
  name: 'Test',
  slots: const {MealSlot.lunch},
  minutes: 5,
  kcal: 400,
  protein: 20,
  ingredients: [Ingredient(ingredient, 100, Unit.g, Aisle.pantry)],
);

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await MyKitchen.load();
  });

  tearDown(() {
    Recipes.setAllergens(const {});
    Recipes.setHidden(const {});
    Recipes.setRemote(const []);
  });

  test('cele 42 de rețete recomandate: 14 din fiecare fel', () {
    final coach = Recipes.builtIn.where((r) => r.recommended).toList();
    expect(coach, hasLength(42));
    for (final slot in [MealSlot.breakfast, MealSlot.lunch, MealSlot.snack]) {
      expect(coach.where((r) => r.slots.contains(slot)), hasLength(14));
    }
  });

  test('fiecare aliment din aplicație are alergenii trecuți', () {
    for (final f in Foods.builtIn) {
      expect(FoodAllergens.isKnown(f.name), isTrue, reason: f.name);
    }
  });

  test('alergenii din ingrediente și condimente', () {
    expect(FoodAllergens.of('Mixed nuts'), {Allergen.nuts, Allergen.peanuts});
    expect(FoodAllergens.of('sesame seeds'), {Allergen.sesame});
    expect(FoodAllergens.of('Smoked trout pâté'), contains(Allergen.fish));
    expect(FoodAllergens.inRecipe(Recipes.byId['coach-herring-rye']!), {
      Allergen.fish,
      Allergen.gluten,
      Allergen.dairy,
    });
  });

  test('ingredient necunoscut: rețeta din baza de date nu se propune', () {
    final r = dbRecipe('Secret sauce');
    expect(FoodAllergens.isSafe(r, const {}), isTrue);
    expect(FoodAllergens.isSafe(r, const {Allergen.fish}), isFalse);
    expect(
      FoodAllergens.isSafe(dbRecipe('Carrots'), const {Allergen.fish}),
      isTrue,
    );
  });

  test('alegerile se păstrează după repornire', () async {
    expect(MyKitchen.foodPrefsReviewed, isFalse);
    await MyKitchen.saveFoodPrefs(
      allergens: {Allergen.fish, Allergen.nuts},
      hidden: {'shakshuka'},
    );
    Recipes.setAllergens(const {});
    Recipes.setHidden(const {});
    await MyKitchen.load();
    expect(MyKitchen.foodPrefsReviewed, isTrue);
    expect(Recipes.allergens, {Allergen.fish, Allergen.nuts});
    expect(Recipes.hidden, {'shakshuka'});
  });

  for (final allergen in Allergen.values) {
    test('planul nu conține niciodată: ${allergen.name}', () async {
      Recipes.setAllergens({allergen});
      final now = DateTime(2026, 12, 23, 10);
      final plan = PlanStore(clock: () => now);
      await plan.generateWeek(
        const AppSettings(diet: DietPrefs(structure: MealStructure.fourMeals)),
      );
      expect(plan.plannedMeals(), 28);
      for (final day in plan.days.values) {
        for (final m in day.values) {
          expect(
            FoodAllergens.inRecipe(Recipes.byId[m.recipeId]!),
            isNot(contains(allergen)),
          );
        }
      }
    });
  }

  test('alergie nouă: mesele viitoare se schimbă, cele mâncate nu', () async {
    final now = DateTime(2026, 12, 23, 10);
    final tomorrow = DateTime(2026, 12, 24);
    final plan = PlanStore(clock: () => now);
    const salmon = PlannedMeal(recipeId: 'coach-salmon-quinoa', servings: 2);
    await plan.setMeal(now, MealSlot.lunch, salmon.copyWith(eaten: true));
    await plan.setMeal(tomorrow, MealSlot.lunch, salmon);

    Recipes.setAllergens({Allergen.fish});
    expect(await plan.replaceUnsafeMeals(const AppSettings()), 1);
    expect(plan.mealsOn(now)[MealSlot.lunch]!.recipeId, salmon.recipeId);
    final meal = plan.mealsOn(tomorrow)[MealSlot.lunch]!;
    expect(Recipes.isUnsafe(meal.recipeId), isFalse);
    expect(meal.servings, 2);
  });
}
