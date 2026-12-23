import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/foods.dart';
import '../data/recipes.dart';
import '../models/allergen.dart';
import '../models/food.dart';
import '../models/nutrition.dart';

/// Rețetele și produsele adăugate de utilizator. Stau pe telefon și intră
/// în plan, în alternative și în lista de cumpărături ca oricare altele.
/// Valorile nutriționale se recalculează din ingrediente, deci dacă
/// modifici un produs, rețetele care îl folosesc se actualizează singure.
abstract final class MyKitchen {
  static const _recipesKey = 'my_recipes_v1';
  static const _foodsKey = 'my_foods_v1';
  static const _hiddenKey = 'hidden_recipes_v1';
  static const _allergensKey = 'allergens_v1';
  static const _reviewedKey = 'food_prefs_reviewed_v1';

  static bool _reviewed = false;

  /// Utilizatorul a trecut deja prin „What don’t you like?”.
  static bool get foodPrefsReviewed => _reviewed;

  static const maxNameLength = 60;

  static Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    Recipes.setHidden({...?prefs.getStringList(_hiddenKey)});
    final allergens = Allergen.values.asNameMap();
    Recipes.setAllergens({
      for (final a in prefs.getStringList(_allergensKey) ?? const <String>[])
        ?allergens[a],
    });
    _reviewed = prefs.getBool(_reviewedKey) ?? false;
    Foods.setCustom(_decode(prefs.getString(_foodsKey), Food.fromJson));
    // Caloriile se recalculează oricum; nu pierdem o rețetă doar pentru că
    // un produs din ea a fost șters (și ar ieși 0 kcal).
    final recipes = _decode(
      prefs.getString(_recipesKey),
      (j) => Recipe.fromJson({...j, 'kcal': 1}),
    );
    Recipes.setCustom([
      for (final r in recipes)
        if (r.custom) withComputedNutrition(r),
    ]);
  }

  static List<T> _decode<T>(
    String? raw,
    T? Function(Map<String, dynamic>) parse,
  ) {
    if (raw == null) return const [];
    try {
      return [
        for (final j in jsonDecode(raw) as List)
          if (j is Map) ?parse(Map<String, dynamic>.from(j)),
      ];
    } catch (e) {
      debugPrint('My kitchen data skipped: $e');
      return const [];
    }
  }

  /// Valorile nutriționale calculate din ingredientele cunoscute.
  static Recipe withComputedNutrition(Recipe r) {
    final n = Foods.ofIngredients(r.ingredients);
    return r.withNutrition(
      kcal: n.kcal.round(),
      protein: n.protein.round(),
      carbs: n.carbs.round(),
      fat: n.fat.round(),
    );
  }

  /// Un id nou, unic: `my-<nume>-<timp>`.
  static String newRecipeId(String name, {DateTime? now}) {
    final slug = name
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
        .replaceAll(RegExp(r'^-+|-+$'), '');
    final short = slug.length > 24 ? slug.substring(0, 24) : slug;
    final t = (now ?? DateTime.now()).microsecondsSinceEpoch.toRadixString(36);
    return '${Recipe.customPrefix}${short.isEmpty ? 'recipe' : short}-$t';
  }

  /// Salvează (sau înlocuiește, după id) o rețetă.
  static Future<Recipe> saveRecipe(Recipe recipe) async {
    final r = withComputedNutrition(recipe);
    final list = [
      for (final x in Recipes.custom)
        if (x.id != r.id) x,
      r,
    ];
    Recipes.setCustom(list);
    await _persistRecipes();
    return r;
  }

  static Future<void> deleteRecipe(String id) async {
    Recipes.setCustom([
      for (final x in Recipes.custom)
        if (x.id != id) x,
    ]);
    await _persistRecipes();
    if (Recipes.isHidden(id)) await restoreRecipe(id);
  }

  /// Motivul pentru care numele unui produs nu poate fi folosit, sau `null`.
  static String? foodNameProblem(String name, {String? editing}) {
    final n = name.trim();
    if (n.isEmpty) return 'Give the product a name.';
    if (n.length > maxNameLength) return 'The name is too long.';
    final same = Foods.find(n);
    if (same == null) return null;
    if (editing != null && same.name.toLowerCase() == editing.toLowerCase()) {
      return null;
    }
    return same.custom
        ? 'You already have a product called “${same.name}”.'
        : '“${same.name}” is already in the food list.';
  }

  /// Salvează un produs. Dacă i s-a schimbat numele ([previousName]),
  /// rețetele tale care îl foloseau primesc numele nou.
  static Future<void> saveFood(Food food, {String? previousName}) async {
    final old = previousName?.toLowerCase();
    final f = Food(
      food.name.trim(),
      food.unit,
      food.aisle,
      kcal: food.kcal,
      protein: food.protein,
      carbs: food.carbs,
      fat: food.fat,
      pieceGrams: food.unit == Unit.pcs ? food.pieceGrams : null,
      custom: true,
    );
    final key = f.name.toLowerCase();
    Foods.setCustom([
      for (final x in Foods.custom)
        if (x.name.toLowerCase() != key && x.name.toLowerCase() != old) x,
      f,
    ]);
    await _refreshRecipes((i) {
      final n = i.name.toLowerCase();
      if (n != key && n != old) return i;
      return Ingredient(
        f.name,
        i.unit == f.unit ? i.amount : f.defaultAmount,
        f.unit,
        f.aisle,
      );
    });
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _foodsKey,
      jsonEncode([for (final x in Foods.custom) x.toJson()]),
    );
  }

  static Future<void> deleteFood(String name) async {
    final key = name.toLowerCase();
    Foods.setCustom([
      for (final x in Foods.custom)
        if (x.name.toLowerCase() != key) x,
    ]);
    await _refreshRecipes((i) => i);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _foodsKey,
      jsonEncode([for (final x in Foods.custom) x.toJson()]),
    );
  }

  /// Rețetele tale care folosesc produsul [name].
  static List<Recipe> recipesUsing(String name) => [
    for (final r in Recipes.custom)
      if (r.ingredients.any((i) => i.name.toLowerCase() == name.toLowerCase()))
        r,
  ];

  static Future<void> _refreshRecipes(
    Ingredient Function(Ingredient) map,
  ) async {
    Recipes.setCustom([
      for (final r in Recipes.custom)
        withComputedNutrition(
          Recipe(
            id: r.id,
            name: r.name,
            slots: r.slots,
            minutes: r.minutes,
            kcal: r.kcal,
            protein: r.protein,
            ingredients: [for (final i in r.ingredients) map(i)],
            tags: r.tags,
            steps: r.steps,
            spices: r.spices,
          ),
        ),
    ]);
    await _persistRecipes();
  }

  static Future<void> _persistRecipes() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _recipesKey,
      jsonEncode([for (final r in Recipes.custom) r.toJson()]),
    );
  }

  /// Elimină rețeta din aplicație (se poate restaura oricând).
  static Future<void> hideRecipe(String id) =>
      _setHidden({...Recipes.hidden, id});

  static Future<void> restoreRecipe(String id) =>
      _setHidden({...Recipes.hidden}..remove(id));

  static Future<void> restoreAll() => _setHidden(const {});

  static Future<void> _setHidden(Set<String> ids) async {
    Recipes.setHidden(ids);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_hiddenKey, ids.toList()..sort());
  }

  /// Alegerile din „What don’t you like?”: alergiile și rețetele scoase.
  static Future<void> saveFoodPrefs({
    required Set<Allergen> allergens,
    required Set<String> hidden,
  }) async {
    _reviewed = true;
    Recipes.setAllergens(allergens);
    await _setHidden(hidden);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_allergensKey, [
      for (final a in allergens) a.name,
    ]);
    await prefs.setBool(_reviewedKey, true);
  }

  /// Pentru „Export my data”.
  static Map<String, dynamic> toJson() => {
    'recipes': [for (final r in Recipes.custom) r.toJson()],
    'products': [for (final f in Foods.custom) f.toJson()],
  };
}
