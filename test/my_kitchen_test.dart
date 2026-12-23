import 'package:flutter_test/flutter_test.dart';
import 'package:sarcini/data/foods.dart';
import 'package:sarcini/data/recipes.dart';
import 'package:sarcini/models/diet.dart';
import 'package:sarcini/models/food.dart';
import 'package:sarcini/models/nutrition.dart';
import 'package:sarcini/services/diet_planner.dart';
import 'package:sarcini/services/my_kitchen.dart';
import 'package:shared_preferences/shared_preferences.dart';

const bar = Food(
  'Protein bar',
  Unit.pcs,
  Aisle.pantry,
  kcal: 360,
  protein: 33,
  carbs: 35,
  fat: 10,
  pieceGrams: 60,
  custom: true,
);

Recipe myRecipe({String id = 'my-test-1', List<Ingredient>? items}) => Recipe(
  id: id,
  name: 'Bar & yogurt',
  slots: const {MealSlot.breakfast, MealSlot.snack},
  minutes: 2,
  kcal: 1,
  protein: 0,
  ingredients:
      items ??
      [
        Foods.ingredient(bar, 1),
        Foods.ingredient(Foods.find('Greek yogurt')!, 150),
      ],
);

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    Foods.setCustom(const []);
    Recipes.setCustom(const []);
    Recipes.setHidden(const {});
  });

  group('biblioteca', () {
    test('cel puțin 30 de feluri la mic-dejun, prânz și cină', () {
      for (final slot in [
        MealSlot.breakfast,
        MealSlot.lunch,
        MealSlot.dinner,
      ]) {
        expect(Recipes.forSlot(slot).length, greaterThanOrEqualTo(30));
      }
    });

    test('id-uri unice, valori calculate și plauzibile', () {
      final ids = Recipes.builtIn.map((r) => r.id).toList();
      expect(ids.toSet().length, ids.length);
      for (final r in Recipes.builtIn) {
        expect(Foods.knowsAll(r.ingredients), isTrue, reason: r.id);
        // Rețetele antrenorului păstrează cantitățile din planul lui.
        final (min, max) = r.recommended ? (80, 1100) : (150, 700);
        expect(r.kcal, inInclusiveRange(min, max), reason: r.id);
        // Energia din macronutrienți ≈ caloriile (±15%).
        final fromMacros = Food.kcalFromMacros(
          r.protein.toDouble(),
          r.carbs.toDouble(),
          r.fat.toDouble(),
        );
        expect(
          (fromMacros - r.kcal).abs() / r.kcal,
          lessThan(0.15),
          reason: r.id,
        );
      }
    });

    test('ingredient în bucăți: greutatea bucății contează', () {
      final egg = Foods.find('eggs')!;
      final n = egg.nutrientsOf(2, Unit.pcs);
      expect(n.kcal, closeTo(143, 0.1)); // 2 × 50 g
      expect(bar.nutrientsOf(1, Unit.pcs).protein, closeTo(19.8, 0.01));
    });
  });

  group('produse proprii', () {
    test('Food.fromJson respinge valori imposibile', () {
      expect(Food.fromJson(bar.toJson()), isNotNull);
      expect(
        Food.fromJson({...bar.toJson(), 'protein': 80, 'carbs': 30}),
        isNull,
      );
      expect(Food.fromJson({...bar.toJson(), 'pieceGrams': null}), isNull);
      expect(Food.fromJson({...bar.toJson(), 'kcal': 1200}), isNull);
      expect(Food.fromJson({...bar.toJson(), 'name': ' '}), isNull);
    });

    test('numele nu se poate dubla', () async {
      expect(MyKitchen.foodNameProblem('oats'), contains('already'));
      expect(MyKitchen.foodNameProblem(''), isNotNull);
      await MyKitchen.saveFood(bar);
      expect(MyKitchen.foodNameProblem('PROTEIN BAR'), contains('already'));
      expect(
        MyKitchen.foodNameProblem('Protein bar', editing: 'Protein bar'),
        isNull,
      );
    });
  });

  group('rețete proprii', () {
    test('caloriile se calculează și rețeta intră în plan', () async {
      await MyKitchen.saveFood(bar);
      final r = await MyKitchen.saveRecipe(myRecipe());
      // bară 60 g: 216 kcal + iaurt 150 g: 112.5 kcal
      expect(r.kcal, 329);
      expect(r.protein, 35);
      expect(Recipes.byId[r.id], isNotNull);
      expect(Recipes.forSlot(MealSlot.breakfast), contains(r));

      final week = DietPlanner.generate(
        days: 1,
        prefs: DietPrefs(breakfastId: r.id),
        targets: const DayTargets(kcal: 2000, proteinMin: 110, proteinMax: 120),
        recipes: Recipes.all,
      );
      expect(week.first[MealSlot.breakfast]!.recipeId, r.id);
    });

    test('se păstrează după repornire', () async {
      await MyKitchen.saveFood(bar);
      await MyKitchen.saveRecipe(myRecipe());
      Foods.setCustom(const []);
      Recipes.setCustom(const []);

      await MyKitchen.load();
      expect(Foods.find('Protein bar')?.custom, isTrue);
      expect(Recipes.byId['my-test-1']?.kcal, 329);
    });

    test('produsul modificat sau redenumit actualizează rețetele', () async {
      await MyKitchen.saveFood(bar);
      await MyKitchen.saveRecipe(myRecipe());
      await MyKitchen.saveFood(
        const Food(
          'Protein bar XL',
          Unit.pcs,
          Aisle.pantry,
          kcal: 360,
          protein: 33,
          carbs: 35,
          fat: 10,
          pieceGrams: 120,
        ),
        previousName: 'Protein bar',
      );
      final r = Recipes.byId['my-test-1']!;
      expect(r.ingredients.first.name, 'Protein bar XL');
      expect(r.kcal, 545); // 432 + 112.5
      expect(Foods.find('Protein bar'), isNull);
    });

    test('produs șters: rețeta rămâne, fără valorile lui', () async {
      await MyKitchen.saveFood(bar);
      await MyKitchen.saveRecipe(myRecipe());
      expect(MyKitchen.recipesUsing('protein bar'), hasLength(1));
      await MyKitchen.deleteFood('Protein bar');
      expect(Recipes.byId['my-test-1']!.kcal, 113);

      Recipes.setCustom(const []);
      await MyKitchen.load();
      expect(Recipes.byId['my-test-1'], isNotNull);
    });

    test('ștergerea rețetei', () async {
      await MyKitchen.saveRecipe(myRecipe());
      await MyKitchen.deleteRecipe('my-test-1');
      expect(Recipes.byId['my-test-1'], isNull);
      await MyKitchen.load();
      expect(Recipes.custom, isEmpty);
    });

    test('id nou: prefix, fără caractere ciudate', () {
      final id = MyKitchen.newRecipeId(
        'Ciorbă de burtă!!',
        now: DateTime(2026),
      );
      expect(id, startsWith('my-ciorb-de-burt-'));
      expect(
        Recipe.fromJson({...myRecipe(id: id).toJson(), 'kcal': 1})?.custom,
        isTrue,
      );
    });

    test('rețetele din baza de date nu pot imita una proprie', () {
      Recipes.setRemote([myRecipe(id: 'my-fake')]);
      expect(Recipes.byId['my-fake'], isNull);
      Recipes.setRemote(const []);
    });
  });
  group('rețete eliminate', () {
    test(
      'nu intră în plan, se păstrează după repornire, se restaurează',
      () async {
        await MyKitchen.hideRecipe('shakshuka');
        await MyKitchen.hideRecipe('overnight-oats');
        expect(
          Recipes.available.map((r) => r.id),
          isNot(contains('shakshuka')),
        );
        // Mesele deja planificate cu ea se văd în continuare.
        expect(Recipes.byId['shakshuka'], isNotNull);

        final week = DietPlanner.generate(
          days: 7,
          prefs: const DietPrefs(breakfastId: 'overnight-oats'),
          targets: const DayTargets(
            kcal: 2000,
            proteinMin: 110,
            proteinMax: 120,
          ),
          recipes: Recipes.available,
        );
        for (final day in week) {
          expect(
            day.values.map((m) => m.recipeId),
            isNot(anyOf(contains('shakshuka'), contains('overnight-oats'))),
          );
        }

        Recipes.setHidden(const {});
        await MyKitchen.load();
        expect(Recipes.hidden, {'shakshuka', 'overnight-oats'});

        await MyKitchen.restoreRecipe('shakshuka');
        expect(Recipes.isHidden('shakshuka'), isFalse);
        await MyKitchen.restoreAll();
        await MyKitchen.load();
        expect(Recipes.hidden, isEmpty);
      },
    );
  });
}
