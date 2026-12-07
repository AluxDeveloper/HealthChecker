import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/recipes.dart';
import '../models/day.dart';
import '../models/meal_plan.dart';
import '../models/nutrition.dart';
import '../models/settings.dart';
import 'shopping_list.dart';

/// Planul de mese, cămara și starea listei de cumpărături.
class PlanStore extends ChangeNotifier {
  PlanStore({DateTime Function()? clock}) : _clock = clock ?? DateTime.now;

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

  /// Umple golurile din următoarele [days] zile cu rețete variate. Nu
  /// atinge mesele deja alese. Întoarce câte mese a adăugat.
  Future<int> autoPlan({
    int days = 7,
    int servings = 1,
    WeeklyFocus focus = WeeklyFocus.balance,
    Set<MealSlot> slots = const {
      MealSlot.breakfast,
      MealSlot.lunch,
      MealSlot.dinner,
    },
  }) async {
    var added = 0;
    final start = dayStart(_clock());
    for (var i = 0; i < days; i++) {
      final day = addDays(start, i);
      final ordinal = day.difference(DateTime(2024)).inDays;
      final meals = _days[dayKey(day)] ??= {};
      final usedToday = meals.values.map((m) => m.recipeId).toSet();
      for (final slot in slots) {
        if (meals.containsKey(slot)) continue;
        var options = Recipes.forSlot(slot);
        if (focus == WeeklyFocus.protein) {
          final rich = options.where((r) => r.highProtein).toList();
          if (rich.length >= 2) options = rich;
        }
        final yesterday = _days[dayKey(addDays(day, -1))]?[slot]?.recipeId;
        // Rotație deterministă: altă rețetă în fiecare zi, fără repetări
        // față de ieri sau în aceeași zi.
        for (var k = 0; k < options.length; k++) {
          final r = options[(ordinal + slot.index * 3 + k) % options.length];
          if (r.id == yesterday || usedToday.contains(r.id)) continue;
          meals[slot] = PlannedMeal(recipeId: r.id, servings: servings);
          usedToday.add(r.id);
          added++;
          break;
        }
      }
      if (meals.isEmpty) _days.remove(dayKey(day));
    }
    await _commit();
    return added;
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

  /// Toată lista e bifată (pentru insigna „Stocked up”).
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
