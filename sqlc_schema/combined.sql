-- sqlc schema (postgres-compatible types for RETURNING support)

CREATE TABLE audit_log (
    id SERIAL PRIMARY KEY,
    action TEXT NOT NULL,
    entity_type TEXT NOT NULL,
    entity_id BIGINT NOT NULL,
    payload JSONB,
    performed_by TEXT NOT NULL DEFAULT 'ui',
    occurred_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE food_log (
    id SERIAL PRIMARY KEY,
    meal_plan_item_id INT,
    recipe_id INT,
    consumption_date DATE NOT NULL,
    portions DECIMAL(10,2) NOT NULL DEFAULT 1,
    macros_consumed JSONB,
    notes TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE frozen_item (
    id SERIAL PRIMARY KEY,
    recipe_id INT NOT NULL,
    portions INT NOT NULL DEFAULT 1,
    location TEXT NOT NULL DEFAULT 'freezer',
    location_detail TEXT NOT NULL DEFAULT '',
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE ingredient (
    id SERIAL PRIMARY KEY,
    canonical_name TEXT NOT NULL,
    category TEXT NOT NULL DEFAULT 'other',
    aliases JSONB,
    substitutions JSONB,
    unit_class TEXT NOT NULL DEFAULT 'weight',
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE meal_plan (
    id SERIAL PRIMARY KEY,
    name TEXT NOT NULL DEFAULT '',
    status TEXT NOT NULL DEFAULT 'draft',
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE meal_plan_item (
    id SERIAL PRIMARY KEY,
    meal_plan_id INT NOT NULL,
    recipe_id INT NOT NULL,
    requested_portions INT NOT NULL DEFAULT 1,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE nutrition_preset (
    id SERIAL PRIMARY KEY,
    preferred_type JSONB,
    daily_macro_goal JSONB,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE pantry_stock (
    id SERIAL PRIMARY KEY,
    ingredient_id INT NOT NULL,
    amount DECIMAL(10,2) NOT NULL DEFAULT 0,
    unit TEXT NOT NULL,
    location TEXT NOT NULL DEFAULT '',
    location_detail TEXT NOT NULL DEFAULT '',
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE recipe (
    id BIGSERIAL PRIMARY KEY,
    title TEXT NOT NULL,
    short_description TEXT NOT NULL,
    region TEXT NOT NULL DEFAULT '',
    flavor_profiles JSONB NOT NULL DEFAULT '[]'::jsonb,
    macros_per_portion JSONB NOT NULL DEFAULT '{}'::jsonb,
    base_serving_count INT NOT NULL DEFAULT 1,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE recipe_ingredient (
    id SERIAL PRIMARY KEY,
    recipe_id INT NOT NULL,
    ingredient_id INT NOT NULL,
    amount DECIMAL(10,2) NOT NULL,
    unit TEXT NOT NULL,
    notes TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE recipe_step (
    id SERIAL PRIMARY KEY,
    recipe_id INT NOT NULL,
    step_number INT NOT NULL,
    instruction TEXT NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE shopping_list (
    id SERIAL PRIMARY KEY,
    meal_plan_id INT NOT NULL,
    status TEXT NOT NULL DEFAULT 'open',
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    completed_at TIMESTAMPTZ
);

CREATE TABLE shopping_list_item (
    id SERIAL PRIMARY KEY,
    shopping_list_id INT NOT NULL,
    ingredient_id INT NOT NULL,
    required_amount DECIMAL(10,2) NOT NULL,
    unit TEXT NOT NULL,
    source_recipe_ids TEXT[],
    checked BOOLEAN NOT NULL DEFAULT false,
    notes TEXT NOT NULL DEFAULT '',
    cut_reason TEXT NOT NULL DEFAULT '',
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
