import 'dart:math' as math;

import '../models/day.dart';
import '../models/meal_plan.dart';
import '../models/nutrition.dart';

/// Un rând din lista de cumpărături: un ingredient adunat din toate mesele.
class ShoppingLine {
  const ShoppingLine({
    required this.name,
    required this.aisle,
    required this.unit,
    required this.needed,
    required this.have,
    required this.usedIn,
    this.always = false,
  });

  final String name;
  final Aisle aisle;
  final Unit unit;

  /// Cât cer mesele planificate.
  final double needed;

  /// Cât e deja în cămară.
  final double have;

  /// „Am mereu” în cămară: nu trebuie cumpărat.
  final bool always;

  /// Rețetele care folosesc ingredientul.
  final List<String> usedIn;

  String get key => shoppingKey(name, unit);

  double get toBuy {
    if (always) return 0;
    final rest = math.max(0.0, needed - have);
    // Bucățile se cumpără întregi (o lămâie, nu un sfert).
    return unit == Unit.pcs
        ? math.max(0.0, (rest - 1e-9).ceilToDouble())
        : rest;
  }

  bool get covered => toBuy <= 1e-6;
  bool get partlyCovered => !covered && have > 0;
}

String shoppingKey(String name, Unit unit) =>
    '${name.toLowerCase()}|${unit.name}';

/// Un condiment opțional (fără cantitate): sare, piper, boia...
class SpiceLine {
  const SpiceLine({required this.name, required this.usedIn});

  final String name;
  final List<String> usedIn;

  String get key => spiceKey(name);
}

String spiceKey(String name) => 'spice|${name.toLowerCase()}';

class ShoppingSection {
  const ShoppingSection(this.aisle, this.lines);

  final Aisle aisle;
  final List<ShoppingLine> lines;
}

/// Lista de cumpărături: ce trebuie cumpărat, pe raioane, și ce e acasă.
class ShoppingList {
  const ShoppingList({
    required this.sections,
    required this.atHome,
    required this.mealCount,
    this.spices = const [],
  });

  final List<ShoppingSection> sections;

  /// Ingrediente necesare, dar acoperite complet de cămară.
  final List<ShoppingLine> atHome;

  /// Câte mese (nemâncate) au intrat în calcul.
  final int mealCount;

  /// Condimentele folosite de rețete (opționale; cele din cămară nu apar).
  final List<SpiceLine> spices;

  List<ShoppingLine> get toBuy => [for (final s in sections) ...s.lines];
  bool get isEmpty => sections.isEmpty;

  /// Adună ingredientele din plan pentru [days] zile de la [from], le
  /// grupează pe raioane și scade ce e deja în cămară.
  static ShoppingList build({
    required Map<String, Map<MealSlot, PlannedMeal>> plan,
    required Map<String, Recipe> recipes,
    required DateTime from,
    required int days,
    Map<String, PantryItem> pantry = const {},
  }) {
    final needed = <String, double>{};
    final info = <String, Ingredient>{};
    final usedIn = <String, Set<String>>{};
    final spices = <String, (String, Set<String>)>{};
    var meals = 0;

    for (var i = 0; i < days; i++) {
      final day = plan[dayKey(addDays(dayStart(from), i))];
      if (day == null) continue;
      for (final meal in day.values) {
        if (meal.eaten) continue;
        final recipe = recipes[meal.recipeId];
        if (recipe == null) continue;
        meals++;
        for (final ing in recipe.ingredients) {
          final key = shoppingKey(ing.name, ing.unit);
          needed[key] = (needed[key] ?? 0) + ing.amount * meal.cookedPortions;
          info[key] = ing;
          (usedIn[key] ??= <String>{}).add(recipe.name);
        }
        for (final spice in recipe.spices) {
          final k = spice.toLowerCase();
          if (pantry[k] != null) continue;
          (spices[k] ??= (spice, <String>{})).$2.add(recipe.name);
        }
      }
    }

    final byAisle = <Aisle, List<ShoppingLine>>{};
    final atHome = <ShoppingLine>[];
    for (final entry in needed.entries) {
      final ing = info[entry.key]!;
      final p = pantry[ing.name.toLowerCase()];
      final sameUnit = p != null && p.unit == ing.unit;
      final line = ShoppingLine(
        name: ing.name,
        aisle: ing.aisle,
        unit: ing.unit,
        needed: entry.value,
        have: sameUnit ? p.amount : 0,
        always: p?.always ?? false,
        usedIn: usedIn[entry.key]!.toList()..sort(),
      );
      if (line.covered) {
        atHome.add(line);
      } else {
        (byAisle[ing.aisle] ??= []).add(line);
      }
    }

    int byName(ShoppingLine a, ShoppingLine b) => a.name.compareTo(b.name);
    return ShoppingList(
      sections: [
        for (final aisle in Aisle.values)
          if (byAisle[aisle] case final lines?)
            ShoppingSection(aisle, lines..sort(byName)),
      ],
      atHome: atHome..sort(byName),
      mealCount: meals,
      spices: [
        for (final (name, used) in spices.values)
          SpiceLine(name: name, usedIn: used.toList()..sort()),
      ]..sort((a, b) => a.name.compareTo(b.name)),
    );
  }

  /// Text simplu, pentru copiere sau trimis cuiva.
  String toText({
    Set<String> bought = const {},
    List<CustomItem> extra = const [],
    bool includeSpices = false,
  }) {
    final b = StringBuffer('Shopping list\n');
    for (final s in sections) {
      b.writeln('\n${s.aisle.label}');
      for (final l in s.lines) {
        final mark = bought.contains(l.key) ? '✓' : '•';
        b.writeln('$mark ${l.name} – ${formatAmount(l.toBuy, l.unit)}');
      }
    }
    if (includeSpices && spices.isNotEmpty) {
      b.writeln('\nSpices (optional)');
      for (final sp in spices) {
        b.writeln('${bought.contains(sp.key) ? '✓' : '•'} ${sp.name}');
      }
    }
    final open = extra.where((e) => !e.done);
    if (open.isNotEmpty) {
      b.writeln('\nOther');
      for (final e in open) {
        b.writeln('• ${e.text}');
      }
    }
    return b.toString().trimRight();
  }
}

/// „450 g”, „1.2 kg”, „750 ml”, „1.5 L”, „3 pcs”.
String formatAmount(double amount, Unit unit) {
  String trim(double v) {
    final s = v.toStringAsFixed(1);
    return s.endsWith('.0') ? s.substring(0, s.length - 2) : s;
  }

  switch (unit) {
    case Unit.g:
    case Unit.ml:
      final big = unit == Unit.g ? 'kg' : 'L';
      final small = unit.name;
      if (amount >= 1000) return '${trim(amount / 1000)} $big';
      // grame rotunjite „de magazin”: 5 sub 100, 10 peste
      final step = amount < 100 ? 5 : 10;
      final r = math.max(step, (amount / step).ceil() * step);
      return '$r $small';
    case Unit.pcs:
      final n = amount < 1 && amount > 0 ? 1.0 : amount;
      final v = trim(n);
      return '$v ${v == '1' ? 'pc' : 'pcs'}';
  }
}

/// Cantitatea dintr-o rețetă, pentru porția utilizatorului: „65 g”,
/// „250 ml”, „1½ pcs”. Bucățile se rotunjesc la un sfert.
String formatIngredient(double amount, Unit unit) {
  switch (unit) {
    case Unit.g:
    case Unit.ml:
      if (amount >= 1000) {
        final big = unit == Unit.g ? 'kg' : 'L';
        final v = (amount / 1000).toStringAsFixed(2);
        return '${v.replaceFirst(RegExp(r'\.?0+$'), '')} $big';
      }
      final step = amount < 20 ? 1 : 5;
      final r = math.max(step, (amount / step).round() * step);
      return '$r ${unit.name}';
    case Unit.pcs:
      final quarters = math.max(1, (amount * 4).round());
      final whole = quarters ~/ 4;
      final frac = const ['', '¼', '½', '¾'][quarters % 4];
      final text = whole == 0 ? frac : '$whole$frac';
      return '$text ${quarters <= 4 ? 'pc' : 'pcs'}';
  }
}
