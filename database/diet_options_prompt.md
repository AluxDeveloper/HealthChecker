# Generarea opțiunilor de dietă în webapp

Webapp-ul generează rețete („opțiuni de dietă”) cu un model AI, le verifică și
le salvează în Supabase. Aplicația mobilă le citește la pornire, le păstrează
pe telefon și le folosește la generarea planului și în lista de cumpărături.

```
webapp: prompt → model AI → JSON → verificare → import_diet_options(JSON)
                                                     │
aplicația: diet_options + diet_option_ingredients ◄──┘  (doar citire)
```

## 1. Baza de date

Rulează în Supabase → SQL Editor, în ordine:

1. `database/schema.sql` (dacă nu e deja rulat);
2. `database/diet_options.sql`: tabelele `diet_options` și
   `diet_option_ingredients`, securitatea (RLS), funcția
   `import_diet_options` și cele 25 de rețete de pornire.

| Tabel | Ce conține |
|---|---|
| `diet_options` | o rețetă: `id`, `name`, `meal_types`, `prep_minutes`, `kcal`, `protein_g`, `carbs_g`, `fat_g`, `tags`, `steps`, `spices`, `is_published`, `source` |
| `diet_option_ingredients` | ingredientele unei rețete: `option_id`, `position`, `name`, `amount`, `unit` (`g`/`ml`/`pcs`), `aisle` |

- Valorile sunt pentru **o porție standard**. Aplicația calculează singură
  porția fiecărui utilizator (0,5×–2,5×), după caloriile și proteinele lui.
- `is_published = false` ascunde o rețetă din aplicație fără s-o ștergi.
- Aplicația (cheia publică) **doar citește**. Scrie doar serverul webapp-ului,
  cu cheia `service_role`. Nu pune niciodată cheia `service_role` în browser.

## 2. Promptul

Trimite-l modelului ca **system prompt**. Cere răspuns în format JSON
(structured output / `response_format: json_object`), cu schema de la punctul 3.

```text
You are a registered dietitian and recipe developer. You create practical,
healthy recipes for busy adults (30+) who work full time and want to hit a
daily calorie and protein target without thinking about it.

Return ONLY valid JSON: {"options": [ ... ]}, nothing else.

Every option is ONE standard serving and must follow these rules:

1. id: lowercase words joined by hyphens, unique, e.g. "turkey-chili-bowl".
   Never reuse an id from EXISTING_IDS.
2. name: short English name a person would recognise (max 60 characters).
3. meal_types: one or more of "breakfast", "lunch", "snack", "dinner".
   Snacks are 120–350 kcal. Breakfasts 250–500. Lunches and dinners 350–700.
4. prep_minutes: realistic total time, including cooking.
5. kcal and protein_g must match the ingredients (use standard nutrition
   tables, raw/dry weights). Also give carbs_g and fat_g.
   Check: protein_g*4 + carbs_g*4 + fat_g*9 is within 10% of kcal.
6. ingredients: 2–8 items, in the order you use them.
   - name: use EXACTLY a name from CANONICAL_INGREDIENTS when the ingredient
     exists there (same spelling, same unit). Only invent a new name if
     nothing fits; then use a plain supermarket name in singular/plural as
     sold (e.g. "Chickpeas (canned)").
   - amount: number for one serving; unit: "g", "ml" or "pcs".
     Use "pcs" only for things bought by the piece (eggs, lemons, tortillas).
   - aisle: one of vegetables, fruit, dairy, protein, grains, pantry,
     spices, frozen. Oils and sauces go to "spices".
   - Do NOT list salt, pepper, dried herbs or spices here.
7. spices: optional seasonings without amounts (e.g. "Salt", "Paprika").
   Prefer names from CANONICAL_SPICES.
8. steps: 2–5 short imperative steps, max 120 characters each. Include oven
   temperature in °C and times where relevant.
9. tags: choose from "veggie", "vegan", "high protein" (≥ 20 g),
   "quick" (≤ 15 min), "prep ahead", "one pan", "light", "omega-3".
10. Prefer whole foods, lean proteins, vegetables and whole grains.
    No supplements except "Protein powder". No alcohol.
11. Respect every constraint in the user message (diet style, allergies,
    excluded ingredients, meal type, count).
```

**Mesajul utilizatorului** (îl construiește webapp-ul; înlocuiește valorile
dintre acolade):

```text
Create {count} new diet options.
Meal type: {meal_type}            (breakfast | lunch | snack | dinner | any)
Diet style: {diet_style}          (e.g. balanced, vegetarian, vegan, high protein, low carb)
Allergies / exclude: {exclude}    (e.g. nuts, lactose, pork, or "none")
Target protein density: at least {min_protein_per_100kcal} g protein per 100 kcal

EXISTING_IDS: {existing_ids}
CANONICAL_INGREDIENTS (name, unit, aisle):
{canonical_ingredients}
CANONICAL_SPICES: {canonical_spices}
```

`{existing_ids}` și `{canonical_ingredients}` se citesc din baza de date
înainte de fiecare generare:

```sql
SELECT string_agg(id, ', ') FROM diet_options;

SELECT DISTINCT ON (name) name || ', ' || unit || ', ' || aisle
FROM diet_option_ingredients ORDER BY name;
```

Lista canonică de pornire (aceeași ca în aplicație, 120 de alimente, cu valori
nutriționale în `lib/data/foods.dart`; folosește-le ca rețetele noi să intre
corect în lista de cumpărături):

- Almond butter, g, pantry
- Almond milk, ml, dairy
- Almonds, g, pantry
- Apples, pcs, fruit
- Asparagus, g, vegetables
- Avocado, pcs, fruit
- Balsamic vinaigrette, ml, spices
- Banana, pcs, fruit
- Beef steak, g, protein
- Bell pepper, pcs, vegetables
- Black beans (canned), g, pantry
- Blueberries, g, fruit
- Broccoli, g, vegetables
- Brown rice, g, grains
- Brussels sprouts, g, vegetables
- Buckwheat, g, grains
- Bulgur, g, grains
- Butter, g, dairy
- Cabbage, g, vegetables
- Canned tomatoes, g, pantry
- Carrots, pcs, vegetables
- Celery, g, vegetables
- Cheddar, g, dairy
- Cherry tomatoes, g, vegetables
- Chia seeds, g, pantry
- Chicken breast, g, protein
- Chicken thighs, g, protein
- Chickpeas (canned), g, pantry
- Coconut milk (light), ml, pantry
- Cod fillet, g, protein
- Cornmeal, g, grains
- Cottage cheese, g, dairy
- Couscous, g, grains
- Cream cheese (light), g, dairy
- Cucumber, pcs, vegetables
- Edamame, g, frozen
- Eggs, pcs, dairy
- Feta, g, dairy
- Flaxseeds, g, pantry
- Flour, g, pantry
- Frozen berries, g, frozen
- Frozen peas, g, frozen
- Garlic, pcs, vegetables
- Granola, g, grains
- Greek yogurt, g, dairy
- Green beans, g, frozen
- Guacamole, g, dairy
- Ham slices, g, protein
- Honey, g, pantry
- Hummus, g, dairy
- Kefir, ml, dairy
- Kidney beans (canned), g, pantry
- Lamb chops, g, protein
- Lamb leg, g, protein
- Lean beef mince, g, protein
- Lean beef, g, protein
- Lemon, pcs, fruit
- Lentils (canned), g, pantry
- Mackerel, g, protein
- Mango, g, fruit
- Milk, ml, dairy
- Mixed nuts, g, pantry
- Mixed salad leaves, g, vegetables
- Mozzarella, g, dairy
- Muesli, g, grains
- Mushrooms, g, vegetables
- Oat flour, g, grains
- Oats, g, grains
- Olive oil, ml, spices
- Onion, pcs, vegetables
- Parmesan, g, dairy
- Parsley, g, vegetables
- Parsnips, g, vegetables
- Peaches, g, fruit
- Peanut butter, g, pantry
- Pears, pcs, fruit
- Pineapple, g, fruit
- Pita bread, pcs, grains
- Pork loin, g, protein
- Pork tenderloin, g, protein
- Potatoes, g, vegetables
- Protein powder, g, pantry
- Pumpkin seeds, g, pantry
- Quinoa, g, grains
- Raspberries, g, fruit
- Red lentils, g, pantry
- Red onion, pcs, vegetables
- Rice cakes, pcs, grains
- Romaine lettuce, pcs, vegetables
- Rye bread, pcs, grains
- Salmon fillet, g, protein
- Sardines, g, protein
- Shrimp, g, frozen
- Skyr, g, dairy
- Smoked herring, g, protein
- Smoked salmon, g, protein
- Sour cream, g, dairy
- Soy sauce, ml, spices
- Spinach, g, vegetables
- Spring onion, pcs, vegetables
- Strawberries, g, fruit
- Sweet potato, pcs, vegetables
- Sweetcorn (canned), g, pantry
- Tofu, g, protein
- Tomatoes, pcs, vegetables
- Trout fillet, g, protein
- Tuna (canned), g, pantry
- Tuna steak, g, protein
- Turkey breast slices, g, protein
- Turkey breast, g, protein
- Turkey mince, g, protein
- Vinegar, ml, spices
- Walnuts, g, pantry
- White beans (canned), g, pantry
- White rice, g, grains
- Whole-grain bread, pcs, grains
- Whole-wheat noodles, g, grains
- Whole-wheat pasta, g, grains
- Whole-wheat tortillas, pcs, grains
- Zucchini, pcs, vegetables

Condimente: Basil, Bay leaf, Black pepper, Chili flakes, Cinnamon, Cumin, Curry powder, Dill, Garlic powder, Ginger, Mustard, Oregano, Paprika, Salt, Sesame seeds, Thyme, Turmeric.

## 3. Formatul răspunsului (JSON Schema)

```json
{
  "type": "object",
  "required": ["options"],
  "properties": {
    "options": {
      "type": "array",
      "items": {
        "type": "object",
        "required": ["id", "name", "meal_types", "prep_minutes", "kcal",
                     "protein_g", "carbs_g", "fat_g", "ingredients", "steps"],
        "properties": {
          "id":           { "type": "string", "pattern": "^[a-z0-9]+(-[a-z0-9]+)*$" },
          "name":         { "type": "string", "maxLength": 80 },
          "meal_types":   { "type": "array", "minItems": 1,
                            "items": { "enum": ["breakfast", "lunch", "snack", "dinner"] } },
          "prep_minutes": { "type": "integer", "minimum": 1, "maximum": 240 },
          "kcal":         { "type": "integer", "minimum": 50, "maximum": 1500 },
          "protein_g":    { "type": "number", "minimum": 0 },
          "carbs_g":      { "type": "number", "minimum": 0 },
          "fat_g":        { "type": "number", "minimum": 0 },
          "tags":         { "type": "array", "items": { "type": "string" } },
          "spices":       { "type": "array", "items": { "type": "string" } },
          "steps":        { "type": "array", "minItems": 1, "items": { "type": "string" } },
          "ingredients": {
            "type": "array", "minItems": 1,
            "items": {
              "type": "object",
              "required": ["name", "amount", "unit", "aisle"],
              "properties": {
                "name":   { "type": "string" },
                "amount": { "type": "number", "exclusiveMinimum": 0 },
                "unit":   { "enum": ["g", "ml", "pcs"] },
                "aisle":  { "enum": ["vegetables", "fruit", "dairy", "protein",
                                     "grains", "pantry", "spices", "frozen"] }
              }
            }
          }
        }
      }
    }
  }
}
```

Exemplu de opțiune validă:

```json
{
  "id": "turkey-chili-bowl",
  "name": "Turkey chili bowl",
  "meal_types": ["lunch", "dinner"],
  "prep_minutes": 30,
  "kcal": 520,
  "protein_g": 42,
  "carbs_g": 48,
  "fat_g": 15,
  "tags": ["high protein", "prep ahead"],
  "spices": ["Paprika", "Cumin", "Salt"],
  "steps": [
    "Brown the mince with the onion, 6 minutes.",
    "Add the beans and tomatoes, simmer 20 minutes.",
    "Serve over the rice."
  ],
  "ingredients": [
    { "name": "Turkey mince", "amount": 130, "unit": "g", "aisle": "protein" },
    { "name": "Onion", "amount": 0.5, "unit": "pcs", "aisle": "vegetables" },
    { "name": "Kidney beans (canned)", "amount": 100, "unit": "g", "aisle": "pantry" },
    { "name": "Canned tomatoes", "amount": 150, "unit": "g", "aisle": "pantry" },
    { "name": "Brown rice", "amount": 50, "unit": "g", "aisle": "grains" }
  ]
}
```

## 4. Verificări în webapp, înainte de import

Modelul poate greși, așa că verifică fiecare opțiune pe server:

1. JSON-ul respectă schema de mai sus.
2. `|protein_g·4 + carbs_g·4 + fat_g·9 − kcal| ≤ 10% · kcal`.
3. Calorile se potrivesc mesei: gustare 120–350, mic-dejun 250–500,
   prânz/cină 350–700.
4. Ingredientele cu nume din lista canonică au aceeași unitate (`Eggs` e
   mereu `pcs`, `Milk` mereu `ml`).
5. `id` nu există deja (dacă vrei să actualizezi intenționat o rețetă,
   trimite-o cu același `id`: importul o suprascrie).

Opțiunile respinse nu se salvează; cere modelului altele în locul lor.

## 5. Salvarea

Pe server, cu cheia `service_role`:

```ts
const { data, error } = await supabaseAdmin.rpc('import_diet_options', {
  items: validOptions,          // array-ul "options" verificat
});
// data = câte opțiuni s-au salvat
```

Importul e tot-sau-nimic: dacă o opțiune e greșită (ex. fără ingrediente),
nu se salvează nimic și primești eroarea. Aplicația vede opțiunile noi la
următoarea pornire.
