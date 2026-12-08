import 'nutrition.dart';

/// O masă planificată într-o zi: ce rețetă, cât de mare e porția
/// utilizatorului, pentru câte persoane se gătește și dacă a fost mâncată.
class PlannedMeal {
  const PlannedMeal({
    required this.recipeId,
    this.servings = 1,
    this.portion = 1,
    this.eaten = false,
  });

  final String recipeId;

  /// Câte persoane mănâncă (utilizatorul + restul casei).
  final int servings;

  /// Porția utilizatorului față de rețeta standard (1.2 = cu 20% mai mult),
  /// calculată ca să atingă caloriile zilei. Ceilalți mănâncă o porție
  /// standard.
  final double portion;
  final bool eaten;

  static const minPortion = 0.5;
  static const maxPortion = 2.5;

  /// Cât se gătește, în porții standard (pentru lista de cumpărături).
  double get cookedPortions => portion + (servings - 1);

  int kcalOf(Recipe r) => (r.kcal * portion).round();
  int proteinOf(Recipe r) => (r.protein * portion).round();

  PlannedMeal copyWith({
    String? recipeId,
    int? servings,
    double? portion,
    bool? eaten,
  }) => PlannedMeal(
    recipeId: recipeId ?? this.recipeId,
    servings: servings ?? this.servings,
    portion: portion ?? this.portion,
    eaten: eaten ?? this.eaten,
  );

  Map<String, dynamic> toJson() => {
    'recipe': recipeId,
    'servings': servings,
    'portion': portion,
    'eaten': eaten,
  };

  factory PlannedMeal.fromJson(Map<String, dynamic> json) => PlannedMeal(
    recipeId: json['recipe'] as String,
    servings: ((json['servings'] as num?)?.toInt() ?? 1).clamp(1, 12),
    portion: ((json['portion'] as num?)?.toDouble() ?? 1).clamp(
      minPortion,
      maxPortion,
    ),
    eaten: (json['eaten'] as bool?) ?? false,
  );
}

/// Ceva ce utilizatorul are deja acasă; se scade din lista de cumpărături.
class PantryItem {
  const PantryItem({
    required this.name,
    required this.amount,
    required this.unit,
    this.always = false,
  });

  final String name;
  final double amount;
  final Unit unit;

  /// „Am mereu” (sare, ulei...): acoperă orice cantitate.
  final bool always;

  Map<String, dynamic> toJson() => {
    'name': name,
    'amount': amount,
    'unit': unit.name,
    'always': always,
  };

  factory PantryItem.fromJson(Map<String, dynamic> json) => PantryItem(
    name: json['name'] as String,
    amount: (json['amount'] as num).toDouble(),
    unit: Unit.values.asNameMap()[json['unit']] ?? Unit.pcs,
    always: (json['always'] as bool?) ?? false,
  );
}

/// Un produs adăugat de mână în lista de cumpărături.
class CustomItem {
  const CustomItem({required this.id, required this.text, this.done = false});

  final int id;
  final String text;
  final bool done;

  Map<String, dynamic> toJson() => {'id': id, 'text': text, 'done': done};

  factory CustomItem.fromJson(Map<String, dynamic> json) => CustomItem(
    id: json['id'] as int,
    text: json['text'] as String,
    done: (json['done'] as bool?) ?? false,
  );
}
