-- +goose Up
-- +goose NO TRANSACTION

-- +goose StatementBegin
SET FOREIGN_KEY_CHECKS=0;
-- +goose StatementEnd

-- 1. audit_log — append-only log of all user and AI-initiated changes.
-- +goose StatementBegin
CREATE TABLE IF NOT EXISTS audit_log (
    id            BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    action        VARCHAR(64)   NOT NULL COMMENT 'CREATE, UPDATE, DELETE, CONSUMED, FROZEN',
    entity_type   VARCHAR(64)   NOT NULL COMMENT 'recipe, ingredient, stock, etc.',
    entity_id     BIGINT UNSIGNED NOT NULL,
    payload       JSON          NULL COMMENT 'snapshot of the changed record (JSON)',
    performed_by  VARCHAR(64)   NOT NULL DEFAULT 'ui' COMMENT 'ui or ai_server',
    occurred_at   DATETIME(3)   NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
    PRIMARY KEY (id),
    INDEX idx_entity (entity_type, entity_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
-- +goose StatementEnd

-- 2. food_log — records of consumed meals/snacks.
-- +goose StatementBegin
CREATE TABLE IF NOT EXISTS food_log (
    id                 BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    meal_plan_item_id  BIGINT UNSIGNED NULL,
    recipe_id          BIGINT UNSIGNED NULL,
    consumption_date   DATE            NOT NULL,
    portions           DECIMAL(10,2)   NOT NULL DEFAULT 1.00,
    macros_consumed    JSON            NULL COMMENT 'nested {macro: {grams, percent}}',
    notes              TEXT            NULL,
    created_at         DATETIME(3)     NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
    updated_at         DATETIME(3)     NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
    PRIMARY KEY (id),
    INDEX idx_date (consumption_date),
    INDEX idx_meal_plan (meal_plan_item_id),
    INDEX idx_recipe (recipe_id),
    CONSTRAINT fk_food_log_mpi FOREIGN KEY (meal_plan_item_id) REFERENCES meal_plan_item(id),
    CONSTRAINT fk_food_log_recipe FOREIGN KEY (recipe_id) REFERENCES recipe(id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
-- +goose StatementEnd

-- 3. frozen_item — freezer inventory for prepped meals.
-- +goose StatementBegin
CREATE TABLE IF NOT EXISTS frozen_item (
    id                BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    recipe_id         BIGINT UNSIGNED NOT NULL,
    portions          INT             NOT NULL DEFAULT 1,
    location          ENUM('freezer','fridge') NOT NULL DEFAULT 'freezer',
    location_detail   VARCHAR(255)    NOT NULL DEFAULT '',
    created_at        DATETIME(3)     NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
    PRIMARY KEY (id),
    INDEX idx_recipe (recipe_id),
    CONSTRAINT fk_freeze_recipe FOREIGN KEY (recipe_id) REFERENCES recipe(id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
-- +goose StatementEnd

-- 4. ingredient — canonical ingredient registry (single source of truth).
-- +goose StatementBegin
CREATE TABLE IF NOT EXISTS ingredient (
    id              INT UNSIGNED NOT NULL AUTO_INCREMENT,
    canonical_name  VARCHAR(128)  NOT NULL,
    category        VARCHAR(64)   NOT NULL DEFAULT 'other',
    aliases         JSON          NULL COMMENT '["flour white bread", "white flour"]',
    substitutions   JSON          NULL COMMENT '["sugar"→"honey", "butter"→"margarine"]',
    unit_class      ENUM('weight','volume','count') NOT NULL DEFAULT 'weight',
    created_at      DATETIME(3)   NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
    updated_at      DATETIME(3)   NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
    PRIMARY KEY (id),
    UNIQUE INDEX uk_canonical (canonical_name)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
-- +goose StatementEnd

-- 5. meal_plan — a prep cycle / weekly plan.
-- +goose StatementBegin
CREATE TABLE IF NOT EXISTS meal_plan (
    id         INT UNSIGNED NOT NULL AUTO_INCREMENT,
    name       VARCHAR(128)  NOT NULL DEFAULT '',
    status     ENUM('draft','list_built','shopping','in_progress','complete','abandoned') NOT NULL DEFAULT 'draft',
    created_at DATETIME(3)   NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
    updated_at DATETIME(3)   NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
    PRIMARY KEY (id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
-- +goose StatementEnd

-- 6. meal_plan_item — per-plan recipe selections with portions.
-- +goose StatementBegin
CREATE TABLE IF NOT EXISTS meal_plan_item (
    id                    INT UNSIGNED NOT NULL AUTO_INCREMENT,
    meal_plan_id          INT UNSIGNED NOT NULL,
    recipe_id             INT UNSIGNED NOT NULL,
    requested_portions    INT          NOT NULL DEFAULT 1,
    created_at            DATETIME(3)  NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
    updated_at            DATETIME(3)  NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
    PRIMARY KEY (id),
    INDEX idx_plan (meal_plan_id),
    INDEX idx_recipe (recipe_id),
    CONSTRAINT fk_mpi_plan FOREIGN KEY (meal_plan_id) REFERENCES meal_plan(id),
    CONSTRAINT fk_mpi_recipe FOREIGN KEY (recipe_id) REFERENCES recipe(id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
-- +goose StatementEnd

-- 7. nutrition_preset — predefined macro presets for quick selection.
-- +goose StatementBegin
CREATE TABLE IF NOT EXISTS nutrition_preset (
    id                 INT UNSIGNED NOT NULL AUTO_INCREMENT,
    preferred_type     JSON         NULL COMMENT '{"food":true,"recipe":true}',
    daily_macro_goal   JSON         NULL, -- per-macro gram targets
    created_at         DATETIME(3)  NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
    updated_at         DATETIME(3)  NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
    PRIMARY KEY (id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
-- +goose StatementEnd

-- 8. pantry_stock — raw ingredient quantities in fridge/freezer.
-- +goose StatementBegin
CREATE TABLE IF NOT EXISTS pantry_stock (
    id               INT UNSIGNED NOT NULL AUTO_INCREMENT,
    ingredient_id    INT UNSIGNED NOT NULL,
    amount           DECIMAL(10,2) NOT NULL DEFAULT 0.00,
    unit             VARCHAR(8)    NOT NULL DEFAULT 'g',
    location         ENUM('fridge','freezer') NOT NULL DEFAULT 'fridge',
    location_detail  VARCHAR(255)  NOT NULL DEFAULT '',
    created_at       DATETIME(3)   NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
    updated_at       DATETIME(3)   NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
    PRIMARY KEY (id),
    INDEX idx_ing (ingredient_id),
    CONSTRAINT fk_stock_ingredient FOREIGN KEY (ingredient_id) REFERENCES ingredient(id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
-- +goose StatementEnd

-- 9. recipe — cooking recipe catalog entry.
-- +goose StatementBegin
CREATE TABLE IF NOT EXISTS recipe (
    id                    INT UNSIGNED NOT NULL AUTO_INCREMENT,
    title                 VARCHAR(255)  NOT NULL,
    short_description     TEXT          NULL,
    region                VARCHAR(64)   DEFAULT NULL,
    flavor_profiles       JSON          NULL COMMENT '["umami","spicy","herb-forward"]',
    macros_per_portion    JSON          NULL COMMENT 'per-macro grams: {protein,gfat,carb,calories}',
    base_serving_count    INT           NOT NULL DEFAULT 4,
    created_at            DATETIME(3)   NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
    updated_at            DATETIME(3)   NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
    PRIMARY KEY (id),
    INDEX idx_region (region)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
-- +goose StatementEnd

-- 10. recipe_ingredient — line items within a recipe.
-- +goose StatementBegin
CREATE TABLE IF NOT EXISTS recipe_ingredient (
    id                  INT UNSIGNED NOT NULL AUTO_INCREMENT,
    recipe_id           INT UNSIGNED NOT NULL,
    ingredient_id       INT UNSIGNED NOT NULL,
    amount              DECIMAL(10,2) NOT NULL DEFAULT 0.00,
    unit                VARCHAR(8)    NOT NULL DEFAULT 'g',
    substitute_options  JSON          NULL COMMENT '["salt", "to taste"]',
    created_at          DATETIME(3)   NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
    updated_at          DATETIME(3)   NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
    PRIMARY KEY (id),
    INDEX idx_recipe (recipe_id),
    INDEX idx_ingredient (ingredient_id),
    CONSTRAINT fk_ri_recipe FOREIGN KEY (recipe_id) REFERENCES recipe(id),
    CONSTRAINT fk_ri_ingredient FOREIGN KEY (ingredient_id) REFERENCES ingredient(id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
-- +goose StatementEnd

-- 11. recipe_step — ordered instruction steps in a recipe.
-- +goose StatementBegin
CREATE TABLE IF NOT EXISTS recipe_step (
    id              INT UNSIGNED NOT NULL AUTO_INCREMENT,
    recipe_id       INT UNSIGNED NOT NULL,
    step_number     INT NOT NULL DEFAULT 1,
    instruction     TEXT NOT NULL,
    created_at      DATETIME(3)  NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
    updated_at      DATETIME(3)  NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
    PRIMARY KEY (id),
    INDEX idx_recipe (recipe_id),
    CONSTRAINT fk_step_recipe FOREIGN KEY (recipe_id) REFERENCES recipe(id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
-- +goose StatementEnd

-- 12. shopping_list — per-plan shopping list.
-- +goose StatementBegin
CREATE TABLE IF NOT EXISTS shopping_list (
    id            INT UNSIGNED NOT NULL AUTO_INCREMENT,
    meal_plan_id  INT UNSIGNED NOT NULL,
    status        ENUM('open','shopping','complete') NOT NULL DEFAULT 'open',
    created_at    DATETIME(3)  NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
    completed_at  DATETIME(3)  NULL,
    updated_at    DATETIME(3)  NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
    PRIMARY KEY (id),
    INDEX idx_plan (meal_plan_id),
    CONSTRAINT fk_sl_plan FOREIGN KEY (meal_plan_id) REFERENCES meal_plan(id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
-- +goose StatementEnd

-- 13. shopping_list_item — individual line items on a shopping list.
-- +goose StatementBegin
CREATE TABLE IF NOT EXISTS shopping_list_item (
    id                   INT UNSIGNED NOT NULL AUTO_INCREMENT,
    shopping_list_id     INT UNSIGNED NOT NULL,
    ingredient_id        INT UNSIGNED NOT NULL,
    required_amount      DECIMAL(10,2) NOT NULL DEFAULT 0.00,
    unit                 VARCHAR(8)    NOT NULL DEFAULT 'g',
    source_recipe_ids    JSON          NULL,
    checked              TINYINT(1)    NOT NULL DEFAULT 0,
    notes                TEXT          NULL,
    cut_reason           VARCHAR(128)  NULL,
    created_at           DATETIME(3)   NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
    updated_at           DATETIME(3)   NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
    PRIMARY KEY (id),
    INDEX idx_sl (shopping_list_id),
    INDEX idx_ing (ingredient_id),
    CONSTRAINT fk_sli_sl FOREIGN KEY (shopping_list_id) REFERENCES shopping_list(id),
    CONSTRAINT fk_sli_ingredient FOREIGN KEY (ingredient_id) REFERENCES ingredient(id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
-- +goose StatementEnd

-- +goose StatementBegin
SET FOREIGN_KEY_CHECKS=1;
-- +goose StatementEnd
