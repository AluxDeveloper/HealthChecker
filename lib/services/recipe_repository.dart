import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show Supabase;

import '../data/foods.dart';
import '../data/recipes.dart';
import '../models/nutrition.dart';

/// Rândurile din `diet_options` (cu ingredientele lor), ca JSON.
typedef DietOptionsFetch = Future<List<Map<String, dynamic>>> Function();

/// Opțiunile de dietă generate în webapp și salvate în tabelul
/// `diet_options`. Aplicația le citește la pornire, le păstrează pe telefon
/// (merge și fără internet) și le adaugă la rețetele incluse.
abstract final class RecipeRepository {
  static const _cacheKey = 'diet_options_v1';

  /// Încarcă întâi ce e salvat pe telefon, apoi încearcă baza de date.
  /// O eroare de rețea nu strică nimic: rămân rețetele de până acum.
  static Future<void> load({DietOptionsFetch? fetch}) async {
    final prefs = await SharedPreferences.getInstance();
    final cached = prefs.getString(_cacheKey);
    if (cached != null) {
      try {
        Recipes.setRemote(_parse(jsonDecode(cached) as List));
      } catch (_) {
        await prefs.remove(_cacheKey);
      }
    }
    try {
      final rows = await (fetch ?? _fromSupabase)().timeout(
        const Duration(seconds: 12),
      );
      final recipes = _parse(rows);
      Recipes.setRemote(recipes);
      await prefs.setString(
        _cacheKey,
        jsonEncode([for (final r in recipes) r.toJson()]),
      );
    } catch (e) {
      debugPrint('Diet options not refreshed: $e');
    }
  }

  static List<Recipe> _parse(List<dynamic> rows) => [
    for (final row in rows)
      if (row is Map)
        if (Recipe.fromJson(Map<String, dynamic>.from(row)) case final r?)
          _complete(r),
  ];

  /// Carbohidrații și grăsimile lipsă se calculează din ingrediente, dacă
  /// toate sunt în tabelul de alimente.
  static Recipe _complete(Recipe r) {
    if (r.carbs > 0 || r.fat > 0 || !Foods.knowsAll(r.ingredients)) return r;
    final n = Foods.ofIngredients(r.ingredients);
    return r.withNutrition(
      kcal: r.kcal,
      protein: r.protein,
      carbs: n.carbs.round(),
      fat: n.fat.round(),
    );
  }

  static Future<List<Map<String, dynamic>>> _fromSupabase() async {
    final rows = await Supabase.instance.client
        .from('diet_options')
        .select('*, diet_option_ingredients(*)')
        .eq('is_published', true);
    return List<Map<String, dynamic>>.from(rows);
  }
}
