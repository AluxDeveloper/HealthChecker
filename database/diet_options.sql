-- Opțiunile de dietă (rețetele) pentru planul de mese.
--
-- Se rulează în Supabase → SQL Editor, după schema.sql. Poate fi rulată de
-- mai multe ori. Webapp-ul generează opțiunile (vezi diet_options_prompt.md)
-- și le salvează cu import_diet_options(); aplicația le citește la pornire
-- și le adaugă la rețetele ei.
--
-- Toate cantitățile sunt pentru O PORȚIE standard. Aplicația calculează
-- singură porția fiecărui utilizator (0,5×–2,5×) ca ziua să atingă exact
-- caloriile și proteinele alese.

-- ── Tabele ────────────────────────────────────────────────────────────

CREATE TABLE IF NOT EXISTS diet_options (
  id           text        PRIMARY KEY
               CHECK (id ~ '^[a-z0-9]+(-[a-z0-9]+)*$'),   -- ex. 'chicken-quinoa'
  name         text        NOT NULL CHECK (length(name) BETWEEN 3 AND 80),
  -- la ce mese se potrivește: breakfast, lunch, snack, dinner
  meal_types   text[]      NOT NULL
               CHECK (cardinality(meal_types) > 0
                      AND meal_types <@ ARRAY['breakfast', 'lunch', 'snack', 'dinner']),
  prep_minutes integer     NOT NULL CHECK (prep_minutes BETWEEN 1 AND 240),
  kcal         integer     NOT NULL CHECK (kcal BETWEEN 50 AND 1500),  -- pe porție
  protein_g    numeric(5,1) NOT NULL CHECK (protein_g >= 0),           -- pe porție
  carbs_g      numeric(5,1) CHECK (carbs_g >= 0),                      -- opțional
  fat_g        numeric(5,1) CHECK (fat_g >= 0),                        -- opțional
  -- etichete libere; aplicația folosește: veggie, vegan, high protein,
  -- quick, prep ahead, one pan, light, omega-3
  tags         text[]      NOT NULL DEFAULT '{}',
  steps        text[]      NOT NULL DEFAULT '{}',   -- pașii, în ordine
  spices       text[]      NOT NULL DEFAULT '{}',   -- condimente opționale, fără cantități
  is_published boolean     NOT NULL DEFAULT true,   -- false = ascunsă în aplicație
  source       text        NOT NULL DEFAULT 'webapp'
               CHECK (source IN ('app', 'webapp', 'ai')),
  created_at   timestamptz NOT NULL DEFAULT now(),
  updated_at   timestamptz NOT NULL DEFAULT now(),
  CHECK (protein_g * 4 <= kcal * 1.1)               -- proteinele nu depășesc caloriile
);

COMMENT ON TABLE diet_options IS
  'Rețetele din care aplicația generează planul de mese. O porție standard.';

-- Ingredientele, în ordinea din rețetă. Numele trebuie să fie EXACT cele din
-- lista canonică (diet_options_prompt.md), ca lista de cumpărături să le adune.
CREATE TABLE IF NOT EXISTS diet_option_ingredients (
  option_id text         NOT NULL REFERENCES diet_options (id) ON DELETE CASCADE,
  position  smallint     NOT NULL CHECK (position > 0),
  name      text         NOT NULL CHECK (length(name) BETWEEN 2 AND 60),
  amount    numeric(8,2) NOT NULL CHECK (amount > 0),
  unit      text         NOT NULL CHECK (unit IN ('g', 'ml', 'pcs')),
  -- raionul din magazin (grupează lista de cumpărături)
  aisle     text         NOT NULL
            CHECK (aisle IN ('vegetables', 'fruit', 'dairy', 'protein',
                             'grains', 'pantry', 'spices', 'frozen')),
  PRIMARY KEY (option_id, position)
);

CREATE INDEX IF NOT EXISTS diet_options_meal_types_idx
  ON diet_options USING gin (meal_types);

-- updated_at se actualizează singur.
CREATE OR REPLACE FUNCTION touch_updated_at() RETURNS trigger
LANGUAGE plpgsql AS $$
BEGIN
  NEW.updated_at := now();
  RETURN NEW;
END
$$;

DROP TRIGGER IF EXISTS diet_options_touch ON diet_options;
CREATE TRIGGER diet_options_touch BEFORE UPDATE ON diet_options
  FOR EACH ROW EXECUTE FUNCTION touch_updated_at();

-- ── Import din webapp ─────────────────────────────────────────────────

-- Primește exact JSON-ul generat de model (un array de opțiuni, vezi
-- diet_options_prompt.md), adaugă opțiunile noi, le actualizează pe cele
-- existente și le înlocuiește ingredientele. Întoarce câte opțiuni a salvat.
--
--   SELECT import_diet_options('[{"id": "...", ...}]'::jsonb);
CREATE OR REPLACE FUNCTION import_diet_options(items jsonb) RETURNS integer
LANGUAGE plpgsql SET search_path = public AS $$
DECLARE
  item  jsonb;
  saved integer := 0;
BEGIN
  IF jsonb_typeof(items) <> 'array' THEN
    RAISE EXCEPTION 'import_diet_options: expected a JSON array';
  END IF;

  FOR item IN SELECT * FROM jsonb_array_elements(items) LOOP
    INSERT INTO diet_options (id, name, meal_types, prep_minutes, kcal,
                              protein_g, carbs_g, fat_g, tags, steps, spices,
                              is_published, source)
    VALUES (
      item->>'id',
      item->>'name',
      ARRAY(SELECT jsonb_array_elements_text(item->'meal_types')),
      (item->>'prep_minutes')::integer,
      round((item->>'kcal')::numeric)::integer,
      (item->>'protein_g')::numeric,
      (item->>'carbs_g')::numeric,
      (item->>'fat_g')::numeric,
      ARRAY(SELECT jsonb_array_elements_text(COALESCE(item->'tags', '[]'))),
      ARRAY(SELECT jsonb_array_elements_text(COALESCE(item->'steps', '[]'))),
      ARRAY(SELECT jsonb_array_elements_text(COALESCE(item->'spices', '[]'))),
      COALESCE((item->>'is_published')::boolean, true),
      COALESCE(item->>'source', 'ai')
    )
    ON CONFLICT (id) DO UPDATE SET
      name         = EXCLUDED.name,
      meal_types   = EXCLUDED.meal_types,
      prep_minutes = EXCLUDED.prep_minutes,
      kcal         = EXCLUDED.kcal,
      protein_g    = EXCLUDED.protein_g,
      carbs_g      = EXCLUDED.carbs_g,
      fat_g        = EXCLUDED.fat_g,
      tags         = EXCLUDED.tags,
      steps        = EXCLUDED.steps,
      spices       = EXCLUDED.spices,
      is_published = EXCLUDED.is_published;

    DELETE FROM diet_option_ingredients WHERE option_id = item->>'id';
    INSERT INTO diet_option_ingredients (option_id, position, name, amount,
                                         unit, aisle)
    SELECT item->>'id', i.ord, i.value->>'name',
           (i.value->>'amount')::numeric, i.value->>'unit', i.value->>'aisle'
    FROM jsonb_array_elements(item->'ingredients') WITH ORDINALITY AS i(value, ord);

    IF NOT EXISTS (SELECT 1 FROM diet_option_ingredients
                   WHERE option_id = item->>'id') THEN
      RAISE EXCEPTION 'Option % has no ingredients', item->>'id';
    END IF;
    saved := saved + 1;
  END LOOP;
  RETURN saved;
END
$$;

-- ── Securitate ────────────────────────────────────────────────────────

-- Oricine (și aplicația fără cont) citește opțiunile publicate. Doar
-- serverul webapp-ului (cheia service_role, care ocolește RLS) scrie.
ALTER TABLE diet_options ENABLE ROW LEVEL SECURITY;
ALTER TABLE diet_option_ingredients ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "optiunile publicate se citesc" ON diet_options;
CREATE POLICY "optiunile publicate se citesc" ON diet_options
  FOR SELECT TO anon, authenticated
  USING (is_published);

DROP POLICY IF EXISTS "ingredientele optiunilor publicate" ON diet_option_ingredients;
CREATE POLICY "ingredientele optiunilor publicate" ON diet_option_ingredients
  FOR SELECT TO anon, authenticated
  USING (EXISTS (SELECT 1 FROM diet_options o
                 WHERE o.id = option_id AND o.is_published));

REVOKE ALL ON diet_options, diet_option_ingredients FROM anon, authenticated;
GRANT SELECT ON diet_options, diet_option_ingredients TO anon, authenticated;
GRANT ALL ON diet_options, diet_option_ingredients TO service_role;

REVOKE ALL ON FUNCTION import_diet_options(jsonb) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION import_diet_options(jsonb) TO service_role;

-- ── Rețetele de pornire (aceleași ca în aplicație) ─────────────────────

INSERT INTO diet_options
  (id, name, meal_types, prep_minutes, kcal, protein_g, tags, steps, spices, source)
VALUES
  ('overnight-oats', 'Overnight oats with berries', ARRAY['breakfast'], 5, 380, 18,
   ARRAY['veggie', 'prep ahead'],
   ARRAY['Stir the oats, yogurt and milk together in a jar.', 'Top with the berries and honey, close the lid.', 'Leave in the fridge overnight. Eat cold.'],
   ARRAY['Cinnamon'], 'app'),
  ('veggie-omelette', 'Eggs with spinach & feta', ARRAY['breakfast', 'dinner'], 12, 340, 24,
   ARRAY['veggie', 'high protein'],
   ARRAY['Wilt the spinach in the oil over medium heat, 1 minute.', 'Pour in the beaten eggs and cook gently until just set.', 'Crumble the feta on top and serve with the sliced tomato.'],
   ARRAY['Salt', 'Black pepper'], 'app'),
  ('avocado-toast', 'Avocado toast with egg', ARRAY['breakfast'], 8, 420, 17,
   ARRAY['veggie'],
   ARRAY['Toast the bread and boil or poach the egg.', 'Mash the avocado with a squeeze of lemon.', 'Spread on the toast and top with the egg.'],
   ARRAY['Salt', 'Chili flakes'], 'app'),
  ('cottage-bowl', 'Cottage cheese & fruit bowl', ARRAY['breakfast', 'snack'], 3, 260, 22,
   ARRAY['veggie', 'high protein', 'quick'],
   ARRAY['Spoon the cottage cheese into a bowl.', 'Top with the sliced banana and chopped walnuts.'],
   ARRAY['Cinnamon'], 'app'),
  ('protein-pancakes', 'Banana protein pancakes', ARRAY['breakfast'], 15, 410, 26,
   ARRAY['veggie', 'high protein'],
   ARRAY['Blend the oats, eggs and banana into a thick batter.', 'Cook small pancakes in a non-stick pan, 2 minutes per side.', 'Serve with the yogurt on top.'],
   ARRAY['Cinnamon'], 'app'),
  ('yogurt-berries', 'Greek yogurt with berries', ARRAY['breakfast', 'snack'], 3, 370, 29,
   ARRAY['veggie', 'high protein', 'quick'],
   ARRAY['Thaw the berries for a few minutes (or overnight in the fridge).', 'Layer the yogurt, berries and oats in a bowl.', 'Finish with the honey.'],
   '{}', 'app'),
  ('egg-wrap', 'Turkey & egg breakfast wrap', ARRAY['breakfast', 'lunch'], 10, 400, 31,
   ARRAY['high protein', 'quick'],
   ARRAY['Scramble the eggs with the spinach.', 'Warm the tortilla, add the turkey and the eggs.', 'Roll up tightly and cut in half.'],
   ARRAY['Salt', 'Black pepper'], 'app'),
  ('chicken-quinoa', 'Chicken quinoa bowl', ARRAY['lunch', 'dinner'], 25, 540, 42,
   ARRAY['high protein', 'prep ahead'],
   ARRAY['Cook the quinoa in twice its volume of water, 15 minutes.', 'Pan-fry the seasoned chicken, 6 minutes per side, then slice.', 'Chop the vegetables and combine everything in a bowl.', 'Dress with the olive oil and lemon juice.'],
   ARRAY['Salt', 'Black pepper', 'Paprika'], 'app'),
  ('chickpea-salad', 'Mediterranean chickpea salad', ARRAY['lunch'], 10, 460, 19,
   ARRAY['vegan', 'quick'],
   ARRAY['Rinse and drain the chickpeas.', 'Dice the cucumber, tomatoes and onion; chop the parsley.', 'Mix everything with the olive oil and lemon juice.'],
   ARRAY['Salt', 'Black pepper', 'Oregano'], 'app'),
  ('tuna-wrap', 'Tuna & veggie wrap', ARRAY['lunch'], 8, 450, 34,
   ARRAY['high protein', 'quick'],
   ARRAY['Drain the tuna and mix it with the yogurt.', 'Spread on the tortilla with the leaves and sliced pepper.', 'Roll up and cut in half.'],
   ARRAY['Black pepper'], 'app'),
  ('lentil-soup', 'Red lentil soup', ARRAY['lunch', 'dinner'], 30, 390, 21,
   ARRAY['vegan', 'prep ahead'],
   ARRAY['Soften the chopped onion, carrot and garlic in the oil.', 'Add the rinsed lentils, tomatoes and 500 ml water.', 'Simmer 20 minutes, then blend until smooth.'],
   ARRAY['Salt', 'Cumin', 'Black pepper'], 'app'),
  ('turkey-pasta', 'Turkey bolognese pasta', ARRAY['lunch', 'dinner'], 30, 610, 41,
   ARRAY['high protein'],
   ARRAY['Brown the mince with the onion, garlic and grated carrot.', 'Add the tomatoes and simmer 15 minutes.', 'Cook the pasta, drain and toss with the sauce.'],
   ARRAY['Salt', 'Oregano', 'Basil'], 'app'),
  ('beef-rice-bowl', 'Lean beef & rice bowl', ARRAY['lunch', 'dinner'], 25, 520, 38,
   ARRAY['high protein', 'prep ahead'],
   ARRAY['Cook the rice according to the pack.', 'Brown the beef with the onion and pepper, 8 minutes.', 'Season with the soy sauce and serve over the rice.'],
   ARRAY['Garlic powder', 'Black pepper'], 'app'),
  ('chicken-caesar', 'Light chicken Caesar salad', ARRAY['lunch'], 15, 410, 49,
   ARRAY['high protein'],
   ARRAY['Grill the chicken, 6 minutes per side, then slice.', 'Toast the bread and cut it into croutons.', 'Mix the yogurt, lemon juice and half the parmesan into a dressing.', 'Toss with the lettuce, chicken and croutons; top with the rest.'],
   ARRAY['Black pepper', 'Garlic powder'], 'app'),
  ('salmon-broccoli', 'Baked salmon with broccoli', ARRAY['dinner'], 25, 520, 38,
   ARRAY['high protein', 'omega-3'],
   ARRAY['Heat the oven to 200 °C. Cube the sweet potato and roast 10 minutes.', 'Add the salmon and broccoli, drizzle with the oil.', 'Roast 12–15 minutes more and finish with lemon.'],
   ARRAY['Salt', 'Black pepper', 'Dill'], 'app'),
  ('tofu-stirfry', 'Tofu veggie stir-fry', ARRAY['lunch', 'dinner'], 20, 480, 27,
   ARRAY['vegan', 'high protein'],
   ARRAY['Cook the rice according to the pack.', 'Fry the cubed tofu until golden, then set aside.', 'Stir-fry the vegetables and garlic 5 minutes.', 'Return the tofu, add the soy sauce and serve over the rice.'],
   ARRAY['Ginger', 'Chili flakes'], 'app'),
  ('chicken-veg-tray', 'Sheet-pan chicken & veggies', ARRAY['dinner'], 35, 530, 44,
   ARRAY['high protein', 'one pan'],
   ARRAY['Heat the oven to 210 °C.', 'Cut everything into bite-size pieces and toss with oil and spices.', 'Spread on a tray and roast 25–30 minutes, turning once.'],
   ARRAY['Salt', 'Paprika', 'Black pepper'], 'app'),
  ('bean-chili', 'Three-bean chili', ARRAY['lunch', 'dinner'], 30, 470, 23,
   ARRAY['vegan', 'prep ahead'],
   ARRAY['Soften the onion and pepper in a pot.', 'Add the drained beans, chickpeas and tomatoes.', 'Simmer 20 minutes until thick.'],
   ARRAY['Paprika', 'Cumin', 'Chili flakes', 'Salt'], 'app'),
  ('greek-plate', 'Greek yogurt chicken plate', ARRAY['lunch', 'dinner'], 20, 500, 46,
   ARRAY['high protein'],
   ARRAY['Grill the chicken, then slice.', 'Grate the cucumber and garlic into the yogurt for a quick tzatziki.', 'Serve with the warm tortilla and salad leaves.'],
   ARRAY['Oregano', 'Salt', 'Black pepper'], 'app'),
  ('cod-potatoes', 'Baked cod with potatoes & green beans', ARRAY['dinner'], 30, 470, 41,
   ARRAY['high protein', 'light'],
   ARRAY['Heat the oven to 200 °C. Slice the potatoes and roast 15 minutes.', 'Add the cod and green beans, drizzle with the oil.', 'Bake 12 minutes more and finish with lemon.'],
   ARRAY['Salt', 'Black pepper', 'Dill'], 'app'),
  ('apple-pb', 'Apple with peanut butter', ARRAY['snack'], 2, 250, 7,
   ARRAY['vegan', 'quick'],
   ARRAY['Slice the apple and dip it in the peanut butter.'],
   ARRAY['Cinnamon'], 'app'),
  ('hummus-veg', 'Hummus & veggie sticks', ARRAY['snack'], 5, 210, 8,
   ARRAY['vegan', 'quick'],
   ARRAY['Cut the carrot and cucumber into sticks and dip.'],
   '{}', 'app'),
  ('yogurt-nuts', 'Greek yogurt & walnuts', ARRAY['snack'], 2, 230, 18,
   ARRAY['veggie', 'quick'],
   ARRAY['Top the yogurt with the walnuts and honey.'],
   '{}', 'app'),
  ('boiled-eggs', 'Two boiled eggs & tomato', ARRAY['snack'], 10, 170, 13,
   ARRAY['veggie', 'prep ahead'],
   ARRAY['Boil the eggs for 9 minutes, then cool in cold water.', 'Peel and serve with the sliced tomato.'],
   ARRAY['Salt', 'Black pepper'], 'app'),
  ('protein-shake', 'Banana protein shake', ARRAY['breakfast', 'snack'], 3, 330, 32,
   ARRAY['high protein', 'quick'],
   ARRAY['Blend everything with a few ice cubes until smooth.'],
   ARRAY['Cinnamon'], 'app')
ON CONFLICT (id) DO NOTHING;

INSERT INTO diet_option_ingredients (option_id, position, name, amount, unit, aisle)
VALUES
  ('overnight-oats', 1, 'Oats', 60, 'g', 'grains'),
  ('overnight-oats', 2, 'Greek yogurt', 120, 'g', 'dairy'),
  ('overnight-oats', 3, 'Milk', 100, 'ml', 'dairy'),
  ('overnight-oats', 4, 'Frozen berries', 80, 'g', 'frozen'),
  ('overnight-oats', 5, 'Honey', 10, 'g', 'pantry'),
  ('veggie-omelette', 1, 'Eggs', 3, 'pcs', 'dairy'),
  ('veggie-omelette', 2, 'Spinach', 50, 'g', 'vegetables'),
  ('veggie-omelette', 3, 'Feta', 30, 'g', 'dairy'),
  ('veggie-omelette', 4, 'Tomatoes', 1, 'pcs', 'vegetables'),
  ('veggie-omelette', 5, 'Olive oil', 5, 'ml', 'spices'),
  ('avocado-toast', 1, 'Whole-grain bread', 2, 'pcs', 'grains'),
  ('avocado-toast', 2, 'Avocado', 0.5, 'pcs', 'fruit'),
  ('avocado-toast', 3, 'Eggs', 1, 'pcs', 'dairy'),
  ('avocado-toast', 4, 'Lemon', 0.25, 'pcs', 'fruit'),
  ('cottage-bowl', 1, 'Cottage cheese', 180, 'g', 'dairy'),
  ('cottage-bowl', 2, 'Banana', 1, 'pcs', 'fruit'),
  ('cottage-bowl', 3, 'Walnuts', 15, 'g', 'pantry'),
  ('protein-pancakes', 1, 'Oats', 50, 'g', 'grains'),
  ('protein-pancakes', 2, 'Eggs', 2, 'pcs', 'dairy'),
  ('protein-pancakes', 3, 'Banana', 1, 'pcs', 'fruit'),
  ('protein-pancakes', 4, 'Greek yogurt', 80, 'g', 'dairy'),
  ('yogurt-berries', 1, 'Greek yogurt', 250, 'g', 'dairy'),
  ('yogurt-berries', 2, 'Frozen berries', 100, 'g', 'frozen'),
  ('yogurt-berries', 3, 'Oats', 30, 'g', 'grains'),
  ('yogurt-berries', 4, 'Honey', 10, 'g', 'pantry'),
  ('egg-wrap', 1, 'Whole-wheat tortillas', 1, 'pcs', 'grains'),
  ('egg-wrap', 2, 'Eggs', 2, 'pcs', 'dairy'),
  ('egg-wrap', 3, 'Turkey breast slices', 60, 'g', 'protein'),
  ('egg-wrap', 4, 'Spinach', 30, 'g', 'vegetables'),
  ('chicken-quinoa', 1, 'Chicken breast', 150, 'g', 'protein'),
  ('chicken-quinoa', 2, 'Quinoa', 70, 'g', 'grains'),
  ('chicken-quinoa', 3, 'Cucumber', 0.5, 'pcs', 'vegetables'),
  ('chicken-quinoa', 4, 'Tomatoes', 1, 'pcs', 'vegetables'),
  ('chicken-quinoa', 5, 'Bell pepper', 0.5, 'pcs', 'vegetables'),
  ('chicken-quinoa', 6, 'Olive oil', 10, 'ml', 'spices'),
  ('chicken-quinoa', 7, 'Lemon', 0.5, 'pcs', 'fruit'),
  ('chickpea-salad', 1, 'Chickpeas (canned)', 200, 'g', 'pantry'),
  ('chickpea-salad', 2, 'Cucumber', 0.5, 'pcs', 'vegetables'),
  ('chickpea-salad', 3, 'Tomatoes', 2, 'pcs', 'vegetables'),
  ('chickpea-salad', 4, 'Red onion', 0.25, 'pcs', 'vegetables'),
  ('chickpea-salad', 5, 'Olive oil', 10, 'ml', 'spices'),
  ('chickpea-salad', 6, 'Lemon', 0.5, 'pcs', 'fruit'),
  ('chickpea-salad', 7, 'Parsley', 10, 'g', 'vegetables'),
  ('tuna-wrap', 1, 'Whole-wheat tortillas', 1, 'pcs', 'grains'),
  ('tuna-wrap', 2, 'Tuna (canned)', 120, 'g', 'pantry'),
  ('tuna-wrap', 3, 'Greek yogurt', 40, 'g', 'dairy'),
  ('tuna-wrap', 4, 'Mixed salad leaves', 40, 'g', 'vegetables'),
  ('tuna-wrap', 5, 'Bell pepper', 0.5, 'pcs', 'vegetables'),
  ('lentil-soup', 1, 'Red lentils', 80, 'g', 'pantry'),
  ('lentil-soup', 2, 'Carrots', 1, 'pcs', 'vegetables'),
  ('lentil-soup', 3, 'Onion', 0.5, 'pcs', 'vegetables'),
  ('lentil-soup', 4, 'Garlic', 1, 'pcs', 'vegetables'),
  ('lentil-soup', 5, 'Canned tomatoes', 100, 'g', 'pantry'),
  ('lentil-soup', 6, 'Olive oil', 5, 'ml', 'spices'),
  ('turkey-pasta', 1, 'Whole-wheat pasta', 90, 'g', 'grains'),
  ('turkey-pasta', 2, 'Turkey mince', 130, 'g', 'protein'),
  ('turkey-pasta', 3, 'Canned tomatoes', 150, 'g', 'pantry'),
  ('turkey-pasta', 4, 'Onion', 0.5, 'pcs', 'vegetables'),
  ('turkey-pasta', 5, 'Garlic', 1, 'pcs', 'vegetables'),
  ('turkey-pasta', 6, 'Carrots', 0.5, 'pcs', 'vegetables'),
  ('turkey-pasta', 7, 'Olive oil', 5, 'ml', 'spices'),
  ('beef-rice-bowl', 1, 'Lean beef mince', 150, 'g', 'protein'),
  ('beef-rice-bowl', 2, 'Brown rice', 70, 'g', 'grains'),
  ('beef-rice-bowl', 3, 'Bell pepper', 0.5, 'pcs', 'vegetables'),
  ('beef-rice-bowl', 4, 'Onion', 0.5, 'pcs', 'vegetables'),
  ('beef-rice-bowl', 5, 'Soy sauce', 10, 'ml', 'spices'),
  ('chicken-caesar', 1, 'Chicken breast', 150, 'g', 'protein'),
  ('chicken-caesar', 2, 'Romaine lettuce', 0.5, 'pcs', 'vegetables'),
  ('chicken-caesar', 3, 'Parmesan', 20, 'g', 'dairy'),
  ('chicken-caesar', 4, 'Whole-grain bread', 1, 'pcs', 'grains'),
  ('chicken-caesar', 5, 'Greek yogurt', 50, 'g', 'dairy'),
  ('chicken-caesar', 6, 'Lemon', 0.25, 'pcs', 'fruit'),
  ('salmon-broccoli', 1, 'Salmon fillet', 150, 'g', 'protein'),
  ('salmon-broccoli', 2, 'Broccoli', 200, 'g', 'vegetables'),
  ('salmon-broccoli', 3, 'Sweet potato', 1, 'pcs', 'vegetables'),
  ('salmon-broccoli', 4, 'Olive oil', 10, 'ml', 'spices'),
  ('salmon-broccoli', 5, 'Lemon', 0.5, 'pcs', 'fruit'),
  ('tofu-stirfry', 1, 'Tofu', 180, 'g', 'protein'),
  ('tofu-stirfry', 2, 'Brown rice', 70, 'g', 'grains'),
  ('tofu-stirfry', 3, 'Broccoli', 100, 'g', 'vegetables'),
  ('tofu-stirfry', 4, 'Bell pepper', 0.5, 'pcs', 'vegetables'),
  ('tofu-stirfry', 5, 'Carrots', 0.5, 'pcs', 'vegetables'),
  ('tofu-stirfry', 6, 'Soy sauce', 15, 'ml', 'spices'),
  ('tofu-stirfry', 7, 'Garlic', 1, 'pcs', 'vegetables'),
  ('chicken-veg-tray', 1, 'Chicken breast', 170, 'g', 'protein'),
  ('chicken-veg-tray', 2, 'Zucchini', 0.5, 'pcs', 'vegetables'),
  ('chicken-veg-tray', 3, 'Bell pepper', 0.5, 'pcs', 'vegetables'),
  ('chicken-veg-tray', 4, 'Red onion', 0.5, 'pcs', 'vegetables'),
  ('chicken-veg-tray', 5, 'Sweet potato', 1, 'pcs', 'vegetables'),
  ('chicken-veg-tray', 6, 'Olive oil', 10, 'ml', 'spices'),
  ('bean-chili', 1, 'Kidney beans (canned)', 150, 'g', 'pantry'),
  ('bean-chili', 2, 'Chickpeas (canned)', 80, 'g', 'pantry'),
  ('bean-chili', 3, 'Canned tomatoes', 200, 'g', 'pantry'),
  ('bean-chili', 4, 'Onion', 0.5, 'pcs', 'vegetables'),
  ('bean-chili', 5, 'Bell pepper', 0.5, 'pcs', 'vegetables'),
  ('greek-plate', 1, 'Chicken breast', 160, 'g', 'protein'),
  ('greek-plate', 2, 'Greek yogurt', 80, 'g', 'dairy'),
  ('greek-plate', 3, 'Cucumber', 0.5, 'pcs', 'vegetables'),
  ('greek-plate', 4, 'Whole-wheat tortillas', 1, 'pcs', 'grains'),
  ('greek-plate', 5, 'Garlic', 1, 'pcs', 'vegetables'),
  ('greek-plate', 6, 'Mixed salad leaves', 40, 'g', 'vegetables'),
  ('cod-potatoes', 1, 'Cod fillet', 180, 'g', 'protein'),
  ('cod-potatoes', 2, 'Potatoes', 250, 'g', 'vegetables'),
  ('cod-potatoes', 3, 'Green beans', 150, 'g', 'frozen'),
  ('cod-potatoes', 4, 'Olive oil', 10, 'ml', 'spices'),
  ('cod-potatoes', 5, 'Lemon', 0.5, 'pcs', 'fruit'),
  ('apple-pb', 1, 'Apples', 1, 'pcs', 'fruit'),
  ('apple-pb', 2, 'Peanut butter', 25, 'g', 'pantry'),
  ('hummus-veg', 1, 'Hummus', 70, 'g', 'dairy'),
  ('hummus-veg', 2, 'Carrots', 1, 'pcs', 'vegetables'),
  ('hummus-veg', 3, 'Cucumber', 0.5, 'pcs', 'vegetables'),
  ('yogurt-nuts', 1, 'Greek yogurt', 150, 'g', 'dairy'),
  ('yogurt-nuts', 2, 'Walnuts', 15, 'g', 'pantry'),
  ('yogurt-nuts', 3, 'Honey', 5, 'g', 'pantry'),
  ('boiled-eggs', 1, 'Eggs', 2, 'pcs', 'dairy'),
  ('boiled-eggs', 2, 'Tomatoes', 1, 'pcs', 'vegetables'),
  ('protein-shake', 1, 'Milk', 250, 'ml', 'dairy'),
  ('protein-shake', 2, 'Banana', 1, 'pcs', 'fruit'),
  ('protein-shake', 3, 'Protein powder', 30, 'g', 'pantry')
ON CONFLICT (option_id, position) DO NOTHING;
