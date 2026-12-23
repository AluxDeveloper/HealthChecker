-- Tabelele aplicației Vita (HealthChecker): doar structura, fără date.
-- Bază de date: PostgreSQL, pe Supabase.
--
-- În baza Supabase a aplicației tabelele există deja: acolo fișierul e doar
-- documentație. „tasks” folosește auth.users și auth.uid(), care există doar
-- în Supabase.
--
-- Fișierul NU conține regulile de acces (RLS). Dacă tabelele se creează
-- într-un proiect Supabase nou, rulați schema.sql și diet_options.sql,
-- altfel datele pot fi citite de oricine are cheia publică.

-- 1. Programările utilizatorilor (din schema.sql)
CREATE TABLE IF NOT EXISTS tasks (
  user_id      uuid        NOT NULL DEFAULT auth.uid()
               REFERENCES auth.users (id) ON DELETE CASCADE,
  id           bigint      NOT NULL,
  title        text        NOT NULL,
  notes        text        NOT NULL DEFAULT '',
  category     text        NOT NULL DEFAULT 'general'
               CHECK (category IN ('medication', 'hydration', 'activity',
                                   'sleep', 'appointment', 'general')),
  due_at       timestamptz NOT NULL,              -- data și ora programării
  remind       boolean     NOT NULL DEFAULT true, -- notificare activă
  done         boolean     NOT NULL DEFAULT false,
  completed_at timestamptz,                       -- când a fost bifată
  created_at   timestamptz NOT NULL DEFAULT now(),
  updated_at   timestamptz NOT NULL DEFAULT now(),
  deleted_at   timestamptz,                       -- NULL = nu e ștearsă
  PRIMARY KEY (user_id, id)
);

-- 2. Rețetele, cu valori pentru o porție (din diet_options.sql)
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

-- 3. Ingredientele fiecărei rețete (din diet_options.sql)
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
