import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/recipes.dart';
import '../models/day.dart';
import '../models/meal_plan.dart';
import '../models/nutrition.dart';
import '../models/settings.dart';
import 'diet_planner.dart';
import 'shopping_list.dart';

/// Planul de mese, cămara și starea listei de cumpărături.
class PlanStore extends ChangeNotifier {
  PlanStore({DateTime Function()? clock}) : _clock = clock ?? DateTime.now {
    Recipes.revision.addListener(_onRecipes);
  }

  static const _key = 'plan_v1';
  final DateTime Function() _clock;

  final Map<String, Map<MealSlot, PlannedMeal>> _days = {};
  final Map<String, PantryItem> _pantry = {};
  final Set<String> _bought = {};
  final List<CustomItem> _custom = [];
  int _shoppingDays = 7;
  bool _loaded = false;

  bool get loaded => _loaded;
  Map<String, Map<MealSlot, PlannedMeal>> get days => _days;
  Map<String, PantryItem> get pantry => Map.unmodifiable(_pantry);
  Set<String> get bought => Set.unmodifiable(_bought);
  List<CustomItem> get custom => List.unmodifiable(_custom);
  int get shoppingDays => _shoppingDays;

  Map<MealSlot, PlannedMeal> mealsOn(DateTime day) =>
      Map.unmodifiable(_days[dayKey(day)] ?? const {});

  /// Mesele zilei, în ordinea din zi, cu rețeta lor.
  List<(MealSlot, PlannedMeal, Recipe)> menuOn(DateTime day) {
    final meals = _days[dayKey(day)] ?? const {};
    return [
      for (final slot in MealSlot.values)
        if (meals[slot] case final m?)
          if (Recipes.byId[m.recipeId] case final r?) (slot, m, r),
    ];
  }

  /// Notifică ecranele și când vin rețete noi din baza de date.
  void _onRecipes() => notifyListeners();

  @override
  void dispose() {
    Recipes.revision.removeListener(_onRecipes);
    super.dispose();
  }

  ShoppingList shoppingList() => ShoppingList.build(
    plan: _days,
    recipes: Recipes.byId,
    from: _clock(),
    days: _shoppingDays,
    pantry: _pantry,
  );

  /// Câte mese sunt planificate în următoarele [days] zile (inclusiv azi).
  int plannedMeals({int days = 7}) {
    var n = 0;
    for (var i = 0; i < days; i++) {
      n += _days[dayKey(addDays(_clock(), i))]?.length ?? 0;
    }
    return n;
  }

  /// Câte din următoarele [days] zile au cel puțin o masă.
  int plannedDays({int days = 7}) {
    var n = 0;
    for (var i = 0; i < days; i++) {
      if (_days[dayKey(addDays(_clock(), i))]?.isNotEmpty ?? false) n++;
    }
    return n;
  }

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw != null) {
      try {
        final j = jsonDecode(raw) as Map<String, dynamic>;
        _days.clear();
        (j['days'] as Map<String, dynamic>? ?? {}).forEach((day, meals) {
          final map = <MealSlot, PlannedMeal>{};
          (meals as Map<String, dynamic>).forEach((slot, m) {
            final s = MealSlot.values.asNameMap()[slot];
            if (s != null) {
              map[s] = PlannedMeal.fromJson(m as Map<String, dynamic>);
            }
          });
          if (map.isNotEmpty) _days[day] = map;
        });
        _pantry
          ..clear()
          ..addAll({
            for (final p in (j['pantry'] as List? ?? const []))
              (p['name'] as String).toLowerCase(): PantryItem.fromJson(
                p as Map<String, dynamic>,
              ),
          });
        _bought
          ..clear()
          ..addAll((j['bought'] as List? ?? const []).cast<String>());
        _custom
          ..clear()
          ..addAll(
            (j['custom'] as List? ?? const []).map(
              (e) => CustomItem.fromJson(e as Map<String, dynamic>),
            ),
          );
        _shoppingDays = (j['shoppingDays'] as num?)?.toInt() ?? 7;
      } catch (_) {
        // Date corupte: pornim cu un plan gol.
      }
    }
    _dropOldDays();
    _loaded = true;
    notifyListeners();
  }

  Future<void> setMeal(DateTime day, MealSlot slot, PlannedMeal meal) {
    (_days[dayKey(day)] ??= {})[slot] = meal;
    return _commit();
  }

  Future<void> removeMeal(DateTime day, MealSlot slot) {
    final key = dayKey(day);
    _days[key]?.remove(slot);
    if (_days[key]?.isEmpty ?? false) _days.remove(key);
    return _commit();
  }

  Future<void> toggleEaten(DateTime day, MealSlot slot) {
    final m = _days[dayKey(day)]?[slot];
    if (m == null) return Future.value();
    return setMeal(day, slot, m.copyWith(eaten: !m.eaten));
  }

  Future<void> setServings(DateTime day, MealSlot slot, int servings) {
    final m = _days[dayKey(day)]?[slot];
    if (m == null) return Future.value();
    return setMeal(day, slot, m.copyWith(servings: servings.clamp(1, 12)));
  }

  /// Țintele zilei din setări.
  static DayTargets targetsOf(AppSettings s) => DayTargets(
    kcal: s.calories,
    proteinMin: s.proteinGoal,
    proteinMax: s.proteinMax,
  );

  /// Generează planul pentru următoarele [days] zile după preferințele din
  /// [settings]: înlocuiește mesele nemâncate, păstrează cele mâncate.
  /// Întoarce câte mese a pus în plan.
  Future<int> generateWeek(AppSettings settings, {int days = 7}) async {
    final prefs = settings.diet;
    final start = dayStart(_clock());
    final keep = <int, Map<MealSlot, PlannedMeal>>{};
    for (var i = 0; i < days; i++) {
      final key = dayKey(addDays(start, i));
      final meals = _days[key];
      if (meals == null) continue;
      meals.removeWhere((_, m) => !m.eaten);
      if (meals.isEmpty) {
        _days.remove(key);
      } else {
        keep[i] = Map.of(meals);
      }
    }
    final yesterday = _days[dayKey(addDays(start, -1))] ?? const {};
    final week = DietPlanner.generate(
      days: days,
      prefs: prefs,
      targets: targetsOf(settings),
      recipes: Recipes.available,
      servings: settings.household,
      keep: keep,
      previousDay: {for (final e in yesterday.entries) e.key: e.value.recipeId},
    );
    var added = 0;
    for (var i = 0; i < week.length; i++) {
      if (week[i].isEmpty) continue;
      (_days[dayKey(addDays(start, i))] ??= {}).addAll(week[i]);
      added += week[i].length;
    }
    await _commit();
    return added;
  }

  /// Înlocuiește mesele viitoare, nemâncate, care conțin un alergen al
  /// utilizatorului (sau le scoate, dacă nu există alternativă). Întoarce
  /// câte mese s-au schimbat.
  Future<int> replaceUnsafeMeals(AppSettings settings) async {
    final today = dayStart(_clock());
    final uses = <String, int>{};
    for (final day in _days.values) {
      for (final m in day.values) {
        uses[m.recipeId] = (uses[m.recipeId] ?? 0) + 1;
      }
    }
    var changed = 0;
    for (final key in _days.keys.toList()..sort()) {
      if (parseDayKey(key)?.isBefore(today) ?? true) continue;
      final meals = _days[key]!;
      for (final slot in meals.keys.toList()) {
        final old = meals[slot]!;
        if (old.eaten || !Recipes.isUnsafe(old.recipeId)) continue;
        final options = DietPlanner.alternatives(
          slot: slot,
          day: meals,
          prefs: settings.diet,
          targets: targetsOf(settings),
          recipes: Recipes.available,
        ).take(6).toList();
        changed++;
        if (options.isEmpty) {
          meals.remove(slot);
          continue;
        }
        // Dintre cele mai potrivite, cea mai puțin folosită până acum.
        final pick = options.reduce(
          (a, b) => (uses[b.recipe.id] ?? 0) < (uses[a.recipe.id] ?? 0) ? b : a,
        );
        uses[pick.recipe.id] = (uses[pick.recipe.id] ?? 0) + 1;
        meals[slot] = PlannedMeal(
          recipeId: pick.recipe.id,
          servings: old.servings,
          portion: pick.portion,
        );
      }
    }
    _days.removeWhere((_, d) => d.isEmpty);
    if (changed > 0) await _commit();
    return changed;
  }

  /// Recalculează porțiile meselor nemâncate (ex. după ce s-au schimbat
  /// caloriile). Întoarce câte mese s-au schimbat.
  Future<int> refitPortions(AppSettings settings, {int days = 7}) async {
    var changed = 0;
    for (var i = 0; i < days; i++) {
      final meals = _days[dayKey(addDays(_clock(), i))];
      if (meals == null) continue;
      for (final e in meals.entries.toList()) {
        final r = Recipes.byId[e.value.recipeId];
        if (r == null || e.value.eaten) continue;
        final p = DietPlanner.portionForSlot(
          r,
          e.key,
          settings.diet,
          settings.calories,
        );
        if (p != e.value.portion) {
          meals[e.key] = e.value.copyWith(portion: p);
          changed++;
        }
      }
    }
    if (changed > 0) await _commit();
    return changed;
  }

  Future<void> setPortion(DateTime day, MealSlot slot, double portion) {
    final m = _days[dayKey(day)]?[slot];
    if (m == null) return Future.value();
    final p = double.parse(
      portion
          .clamp(PlannedMeal.minPortion, PlannedMeal.maxPortion)
          .toStringAsFixed(2),
    );
    return setMeal(day, slot, m.copyWith(portion: p));
  }

  /// Șterge mesele nemâncate din următoarele [days] zile.
  Future<void> clearUpcoming({int days = 7}) {
    for (var i = 0; i < days; i++) {
      final key = dayKey(addDays(_clock(), i));
      _days[key]?.removeWhere((_, m) => !m.eaten);
      if (_days[key]?.isEmpty ?? false) _days.remove(key);
    }
    return _commit();
  }

  /// Scoate o rețetă ștearsă din mesele nemâncate (cele mâncate rămân în
  /// istoric). Întoarce câte mese au fost scoase.
  Future<int> removeRecipe(String recipeId) async {
    var removed = 0;
    for (final day in _days.values) {
      final before = day.length;
      day.removeWhere((_, m) => m.recipeId == recipeId && !m.eaten);
      removed += before - day.length;
    }
    _days.removeWhere((_, d) => d.isEmpty);
    if (removed > 0) await _commit();
    return removed;
  }

  // ── Lista de cumpărături ────────────────────────────────────────

  Future<void> setShoppingDays(int days) {
    _shoppingDays = days;
    return _commit();
  }

  Future<void> toggleBought(String key) {
    _bought.contains(key) ? _bought.remove(key) : _bought.add(key);
    return _commit();
  }

  /// Mută produsele bifate în cămară și golește bifele.
  Future<void> moveBoughtToPantry() {
    final list = shoppingList();
    for (final line in list.toBuy) {
      if (!_bought.contains(line.key)) continue;
      final k = line.name.toLowerCase();
      final old = _pantry[k];
      _pantry[k] = PantryItem(
        name: line.name,
        unit: line.unit,
        amount: (old?.unit == line.unit ? old!.amount : 0) + line.toBuy,
        always: old?.always ?? false,
      );
    }
    _bought.clear();
    _custom.removeWhere((c) => c.done);
    return _commit();
  }

  Future<void> addCustom(String text) {
    final t = text.trim();
    if (t.isEmpty) return Future.value();
    _custom.add(CustomItem(id: DateTime.now().microsecondsSinceEpoch, text: t));
    return _commit();
  }

  Future<void> toggleCustom(int id) {
    final i = _custom.indexWhere((c) => c.id == id);
    if (i == -1) return Future.value();
    final c = _custom[i];
    _custom[i] = CustomItem(id: c.id, text: c.text, done: !c.done);
    return _commit();
  }

  Future<void> removeCustom(int id) {
    _custom.removeWhere((c) => c.id == id);
    return _commit();
  }

  /// Toată lista e bifată (pentru insigna „Groceries sorted”). Condimentele
  /// sunt opționale și nu contează.
  bool get shoppingComplete {
    final lines = shoppingList().toBuy;
    if (lines.isEmpty) return false;
    return lines.every((l) => _bought.contains(l.key)) &&
        _custom.every((c) => c.done);
  }

  // ── Cămara ─────────────────────────────────────────────────────

  Future<void> setPantry(PantryItem item) {
    _pantry[item.name.toLowerCase()] = item;
    return _commit();
  }

  Future<void> removePantry(String name) {
    _pantry.remove(name.toLowerCase());
    return _commit();
  }

  /// „Am deja” pentru un rând din listă: îl acoperă complet.
  Future<void> markAtHome(ShoppingLine line) {
    _bought.remove(line.key);
    return setPantry(
      PantryItem(name: line.name, amount: line.needed, unit: line.unit),
    );
  }

  Future<void> resetAll() async {
    _days.clear();
    _pantry.clear();
    _bought.clear();
    _custom.clear();
    await _commit();
  }

  void _dropOldDays() {
    final limit = addDays(dayStart(_clock()), -60);
    _days.removeWhere((k, _) => parseDayKey(k)?.isBefore(limit) ?? true);
  }

  Future<void> _commit() async {
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _key,
      jsonEncode({
        'days': {
          for (final e in _days.entries)
            e.key: {
              for (final m in e.value.entries) m.key.name: m.value.toJson(),
            },
        },
        'pantry': [for (final p in _pantry.values) p.toJson()],
        'bought': _bought.toList(),
        'custom': [for (final c in _custom) c.toJson()],
        'shoppingDays': _shoppingDays,
      }),
    );
  }
}
