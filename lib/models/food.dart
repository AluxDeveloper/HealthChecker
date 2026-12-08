import 'nutrition.dart';

/// Valorile nutriționale ale unei porții sau ale unei rețete.
class Nutrients {
  const Nutrients({
    this.kcal = 0,
    this.protein = 0,
    this.carbs = 0,
    this.fat = 0,
  });

  final double kcal;
  final double protein;
  final double carbs;
  final double fat;

  static const zero = Nutrients();

  Nutrients operator +(Nutrients o) => Nutrients(
    kcal: kcal + o.kcal,
    protein: protein + o.protein,
    carbs: carbs + o.carbs,
    fat: fat + o.fat,
  );

  Nutrients operator *(double f) => Nutrients(
    kcal: kcal * f,
    protein: protein * f,
    carbs: carbs * f,
    fat: fat * f,
  );
}

/// Un aliment: valorile sunt la 100 g (sau 100 ml pentru lichide).
/// Cele măsurate în bucăți au și greutatea unei bucăți.
class Food {
  const Food(
    this.name,
    this.unit,
    this.aisle, {
    required this.kcal,
    required this.protein,
    required this.carbs,
    required this.fat,
    this.pieceGrams,
    this.custom = false,
  });

  final String name;
  final Unit unit;
  final Aisle aisle;

  /// La 100 g / 100 ml.
  final double kcal;
  final double protein;
  final double carbs;
  final double fat;

  /// Greutatea unei bucăți (doar pentru [Unit.pcs]).
  final double? pieceGrams;

  /// Adăugat de utilizator („produsele mele”).
  final bool custom;

  Nutrients get per100 =>
      Nutrients(kcal: kcal, protein: protein, carbs: carbs, fat: fat);

  /// Câte grame (sau ml) înseamnă [amount] în unitatea alimentului.
  double gramsOf(double amount, Unit unit) => switch (unit) {
    Unit.pcs => amount * (pieceGrams ?? 100),
    _ => amount,
  };

  Nutrients nutrientsOf(double amount, Unit unit) =>
      per100 * (gramsOf(amount, unit) / 100);

  /// Cantitatea obișnuită când e adăugat într-o rețetă.
  double get defaultAmount => switch (unit) {
    Unit.pcs => 1,
    _ => 100,
  };

  Food copyWith({String? name}) => Food(
    name ?? this.name,
    unit,
    aisle,
    kcal: kcal,
    protein: protein,
    carbs: carbs,
    fat: fat,
    pieceGrams: pieceGrams,
    custom: custom,
  );

  Map<String, dynamic> toJson() => {
    'name': name,
    'unit': unit.name,
    'aisle': aisle.name,
    'kcal': kcal,
    'protein': protein,
    'carbs': carbs,
    'fat': fat,
    'pieceGrams': ?pieceGrams,
  };

  /// Întoarce `null` dacă datele sunt incomplete sau imposibile.
  static Food? fromJson(Map<String, dynamic> j) {
    final name = (j['name'] as String?)?.trim() ?? '';
    final unit = Unit.values.asNameMap()[j['unit']];
    double num_(String k) => (j[k] as num?)?.toDouble() ?? -1;
    final kcal = num_('kcal');
    final protein = num_('protein');
    final carbs = num_('carbs');
    final fat = num_('fat');
    final piece = (j['pieceGrams'] as num?)?.toDouble();
    if (name.isEmpty || unit == null) return null;
    if (kcal < 0 || kcal > 900 || protein < 0 || carbs < 0 || fat < 0) {
      return null;
    }
    if (protein + carbs + fat > 100.5) return null;
    if (unit == Unit.pcs && (piece == null || piece <= 0 || piece > 5000)) {
      return null;
    }
    return Food(
      name,
      unit,
      Aisle.values.asNameMap()[j['aisle']] ?? Aisle.pantry,
      kcal: kcal,
      protein: protein,
      carbs: carbs,
      fat: fat,
      pieceGrams: unit == Unit.pcs ? piece : null,
      custom: true,
    );
  }

  /// Caloriile din macronutrienți (4 / 4 / 9 kcal pe gram).
  static double kcalFromMacros(double protein, double carbs, double fat) =>
      protein * 4 + carbs * 4 + fat * 9;
}
