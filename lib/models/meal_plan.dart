import 'nutrition.dart';

/// O masă planificată într-o zi: ce rețetă, pentru câte porții, dacă a fost
/// mâncată.
class PlannedMeal {
  const PlannedMeal({
    required this.recipeId,
    this.servings = 1,
    this.eaten = false,
  });

  final String recipeId;

  /// Porții gătite (pentru toată casa); utilizatorul mănâncă una.
  final int servings;
  final bool eaten;

  PlannedMeal copyWith({String? recipeId, int? servings, bool? eaten}) =>
      PlannedMeal(
        recipeId: recipeId ?? this.recipeId,
        servings: servings ?? this.servings,
        eaten: eaten ?? this.eaten,
      );

  Map<String, dynamic> toJson() => {
    'recipe': recipeId,
    'servings': servings,
    'eaten': eaten,
  };

  factory PlannedMeal.fromJson(Map<String, dynamic> json) => PlannedMeal(
    recipeId: json['recipe'] as String,
    servings: (json['servings'] as num?)?.toInt() ?? 1,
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
