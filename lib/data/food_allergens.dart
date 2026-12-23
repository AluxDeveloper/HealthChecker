import '../models/allergen.dart';
import '../models/nutrition.dart';

/// Ce alergeni are fiecare aliment. Regula e prudentă: dacă nu știm sigur,
/// rețeta nu se propune.
abstract final class FoodAllergens {
  /// Toate alimentele din `Foods.builtIn`, și cele fără alergeni (un test
  /// verifică să nu lipsească niciunul). Ovăzul e trecut la gluten, pentru
  /// că de obicei e contaminat; pudra proteică, la lapte și soia.
  static const _known = <String, Set<Allergen>>{
    'almond butter': {Allergen.nuts},
    'almond milk': {Allergen.nuts},
    'almonds': {Allergen.nuts},
    'apples': {},
    'asparagus': {},
    'avocado': {},
    'balsamic vinaigrette': {Allergen.mustard},
    'banana': {},
    'beef steak': {},
    'bell pepper': {},
    'black beans (canned)': {},
    'blueberries': {},
    'broccoli': {},
    'brown rice': {},
    'brussels sprouts': {},
    'buckwheat': {},
    'bulgur': {Allergen.gluten},
    'butter': {Allergen.dairy},
    'cabbage': {},
    'canned tomatoes': {},
    'carrots': {},
    'celery': {Allergen.celery},
    'cheddar': {Allergen.dairy},
    'cherry tomatoes': {},
    'chia seeds': {},
    'chicken breast': {},
    'chicken thighs': {},
    'chickpeas (canned)': {},
    'coconut milk (light)': {},
    'cod fillet': {Allergen.fish},
    'cornmeal': {},
    'cottage cheese': {Allergen.dairy},
    'couscous': {Allergen.gluten},
    'cream cheese (light)': {Allergen.dairy},
    'cucumber': {},
    'edamame': {Allergen.soy},
    'eggs': {Allergen.eggs},
    'feta': {Allergen.dairy},
    'flaxseeds': {},
    'flour': {Allergen.gluten},
    'frozen berries': {},
    'frozen peas': {},
    'garlic': {},
    'granola': {Allergen.gluten, Allergen.nuts},
    'greek yogurt': {Allergen.dairy},
    'green beans': {},
    'guacamole': {},
    'ham slices': {},
    'honey': {},
    'hummus': {Allergen.sesame},
    'kefir': {Allergen.dairy},
    'kidney beans (canned)': {},
    'lamb chops': {},
    'lamb leg': {},
    'lean beef': {},
    'lean beef mince': {},
    'lemon': {},
    'lentils (canned)': {},
    'mackerel': {Allergen.fish},
    'mango': {},
    'milk': {Allergen.dairy},
    'mixed nuts': {Allergen.nuts, Allergen.peanuts},
    'mixed salad leaves': {},
    'mozzarella': {Allergen.dairy},
    'muesli': {Allergen.gluten, Allergen.nuts},
    'mushrooms': {},
    'oat flour': {Allergen.gluten},
    'oats': {Allergen.gluten},
    'olive oil': {},
    'onion': {},
    'parmesan': {Allergen.dairy},
    'parsley': {},
    'parsnips': {},
    'peaches': {},
    'peanut butter': {Allergen.peanuts},
    'pears': {},
    'pineapple': {},
    'pita bread': {Allergen.gluten},
    'pork loin': {},
    'pork tenderloin': {},
    'potatoes': {},
    'protein powder': {Allergen.dairy, Allergen.soy},
    'pumpkin seeds': {},
    'quinoa': {},
    'raspberries': {},
    'red lentils': {},
    'red onion': {},
    'rice cakes': {},
    'romaine lettuce': {},
    'rye bread': {Allergen.gluten},
    'salmon fillet': {Allergen.fish},
    'sardines': {Allergen.fish},
    'shrimp': {Allergen.shellfish},
    'skyr': {Allergen.dairy},
    'smoked herring': {Allergen.fish},
    'smoked salmon': {Allergen.fish},
    'sour cream': {Allergen.dairy},
    'soy sauce': {Allergen.soy, Allergen.gluten},
    'spinach': {},
    'spring onion': {},
    'strawberries': {},
    'sweet potato': {},
    'sweetcorn (canned)': {},
    'tofu': {Allergen.soy},
    'tomatoes': {},
    'trout fillet': {Allergen.fish},
    'tuna (canned)': {Allergen.fish},
    'tuna steak': {Allergen.fish},
    'turkey breast': {},
    'turkey breast slices': {},
    'turkey mince': {},
    'vinegar': {},
    'walnuts': {Allergen.nuts},
    'white beans (canned)': {},
    'white rice': {},
    'whole-grain bread': {Allergen.gluten},
    'whole-wheat noodles': {Allergen.gluten},
    'whole-wheat pasta': {Allergen.gluten},
    'whole-wheat tortillas': {Allergen.gluten},
    'zucchini': {},
  };

  /// Pentru produsele utilizatorului, rețetele din baza de date și
  /// condimente: după cuvintele din nume.
  static const _keywords = <Allergen, List<String>>{
    Allergen.gluten: [
      'wheat', 'gluten', 'bread', 'pasta', 'noodle', 'spaghetti', 'flour',
      'couscous', 'bulgur', 'barley', 'rye', 'oat', 'spelt', 'semolina',
      'seitan', 'cracker', 'biscuit', 'cookie', 'granola', 'muesli', 'pita',
      'tortilla', 'bun', 'bagel', 'soy sauce', //
    ],
    Allergen.dairy: [
      'milk', 'yogurt', 'yoghurt', 'cheese', 'butter', 'cream', 'kefir',
      'skyr', 'whey', 'casein', 'feta', 'mozzarella', 'parmesan', 'cheddar',
      'ricotta', 'halloumi', 'quark', 'ghee', 'protein', //
    ],
    Allergen.eggs: ['egg', 'mayo'],
    Allergen.nuts: [
      'nut', 'almond', 'cashew', 'pistachio', 'pecan', 'macadamia', 'pesto',
      'marzipan', 'praline', 'granola', 'muesli', //
    ],
    Allergen.peanuts: ['peanut', 'mixed nut', 'satay'],
    Allergen.fish: [
      'fish', 'salmon', 'tuna', 'cod', 'trout', 'herring', 'mackerel',
      'sardine', 'anchov', 'haddock', 'halibut', 'sea bass', 'tilapia',
      'caviar', 'worcestershire', //
    ],
    Allergen.shellfish: [
      'shrimp', 'prawn', 'crab', 'lobster', 'mussel', 'clam', 'oyster',
      'scallop', 'squid', 'calamari', 'octopus', 'seafood', 'shellfish', //
    ],
    Allergen.soy: ['soy', 'soja', 'tofu', 'tempeh', 'edamame', 'miso'],
    Allergen.sesame: ['sesame', 'tahini', 'hummus', 'halva'],
    Allergen.celery: ['celery', 'celeriac', 'stock', 'bouillon', 'curry'],
    Allergen.mustard: ['mustard', 'vinaigrette', 'curry'],
  };

  static Set<Allergen> _byKeywords(String name) => {
    for (final e in _keywords.entries)
      if (e.value.any(name.contains)) e.key,
  };

  /// Alimentul e în tabelul de mai sus.
  static bool isKnown(String food) =>
      _known.containsKey(food.trim().toLowerCase());

  static Set<Allergen> of(String food) {
    final name = food.trim().toLowerCase();
    return _known[name] ?? _byKeywords(name);
  }

  /// Toți alergenii găsiți în ingredientele și condimentele rețetei.
  static Set<Allergen> inRecipe(Recipe r) => {
    for (final i in r.ingredients) ...of(i.name),
    for (final s in r.spices) ...of(s),
  };

  /// Rețeta poate fi propusă cuiva cu aceste alergii. Un ingredient pe care
  /// nu îl recunoaștem deloc blochează rețeta, în afară de rețetele proprii:
  /// acolo utilizatorul știe ce a pus.
  static bool isSafe(Recipe r, Set<Allergen> allergies) {
    if (allergies.isEmpty) return true;
    if (inRecipe(r).any(allergies.contains)) return false;
    return r.custom ||
        r.ingredients.every((i) => isKnown(i.name) || of(i.name).isNotEmpty);
  }
}
