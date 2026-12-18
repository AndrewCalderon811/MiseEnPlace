-- sqlc schema (MariaDB-compatible types)

CREATE TABLE audit_log (
    id            INT UNSIGNED NOT NULL AUTO_INCREMENT,
    action        VARCHAR(64)   NOT NULL,
    entity_type   VARCHAR(64)   NOT NULL,
    entity_id     INT UNSIGNED NOT NULL,
    payload       JSON          NULL,
    performed_by  VARCHAR(64)   NOT NULL DEFAULT 'ui',
    occurred_at   DATETIME(3)   NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
    PRIMARY KEY (id),
    INDEX idx_entity (entity_type, entity_id)
);

CREATE TABLE food_log (
    id                 INT UNSIGNED NOT NULL AUTO_INCREMENT,
    meal_plan_item_id  INT UNSIGNED NULL,
    recipe_id          INT UNSIGNED NULL,
    consumption_date   DATE         NOT NULL,
    portions           DECIMAL(10,2) NOT NULL DEFAULT 1.00,
    macros_consumed    JSON          NULL,
    notes              TEXT          NULL,
    created_at         DATETIME(3)   NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
    updated_at         DATETIME(3)   NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
    PRIMARY KEY (id),
    INDEX idx_date (consumption_date),
    INDEX idx_meal_plan (meal_plan_item_id),
    INDEX idx_recipe (recipe_id)
);

CREATE TABLE frozen_item (
    id                INT UNSIGNED NOT NULL AUTO_INCREMENT,
    recipe_id         INT UNSIGNED NOT NULL,
    portions          INT          NOT NULL DEFAULT 1,
    location          ENUM('freezer','fridge') NOT NULL DEFAULT 'freezer',
    location_detail   VARCHAR(255) NOT NULL DEFAULT '',
    created_at        DATETIME(3)  NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
    PRIMARY KEY (id),
    INDEX idx_recipe (recipe_id)
);

CREATE TABLE ingredient (
    id              INT UNSIGNED NOT NULL AUTO_INCREMENT,
    canonical_name  VARCHAR(128) NOT NULL,
    category        VARCHAR(64)  NOT NULL DEFAULT 'other',
    aliases         JSON         NULL,
    substitutions   JSON         NULL,
    unit_class      ENUM('weight','volume','count') NOT NULL DEFAULT 'weight',
    created_at      DATETIME(3)  NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
    updated_at      DATETIME(3)  NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
    PRIMARY KEY (id),
    UNIQUE INDEX uk_canonical (canonical_name)
);

CREATE TABLE meal_plan (
    id         INT UNSIGNED NOT NULL AUTO_INCREMENT,
    name       VARCHAR(128)  NOT NULL DEFAULT '',
    status     ENUM('draft','list_built','shopping','in_progress','complete','abandoned') NOT NULL DEFAULT 'draft',
    created_at DATETIME(3)   NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
    updated_at DATETIME(3)   NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
    PRIMARY KEY (id)
);

CREATE TABLE meal_plan_item (
    id                    INT UNSIGNED NOT NULL AUTO_INCREMENT,
    meal_plan_id          INT UNSIGNED NOT NULL,
    recipe_id             INT UNSIGNED NOT NULL,
    requested_portions    INT          NOT NULL DEFAULT 1,
    created_at            DATETIME(3)  NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
    updated_at            DATETIME(3)  NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
    PRIMARY KEY (id),
    INDEX idx_plan (meal_plan_id),
    INDEX idx_recipe (recipe_id)
);

CREATE TABLE nutrition_preset (
    id                 INT UNSIGNED NOT NULL AUTO_INCREMENT,
    preferred_type     JSON         NULL,
    daily_macro_goal   JSON         NULL,
    created_at         DATETIME(3)  NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
    updated_at         DATETIME(3)  NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
    PRIMARY KEY (id)
);

CREATE TABLE pantry_stock (
    id               INT UNSIGNED NOT NULL AUTO_INCREMENT,
    ingredient_id    INT UNSIGNED NOT NULL,
    amount           DECIMAL(10,2) NOT NULL DEFAULT 0.00,
    unit             VARCHAR(8)    NOT NULL DEFAULT 'g',
    location         ENUM('fridge','freezer') NOT NULL DEFAULT 'fridge',
    location_detail  VARCHAR(255)  NOT NULL DEFAULT '',
    created_at       DATETIME(3)   NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
    updated_at       DATETIME(3)   NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
    PRIMARY KEY (id),
    INDEX idx_ing (ingredient_id)
);

CREATE TABLE recipe (
    id                    INT UNSIGNED NOT NULL AUTO_INCREMENT,
    title                 VARCHAR(255)  NOT NULL,
    short_description     TEXT          NULL,
    region                VARCHAR(64)   DEFAULT NULL,
    flavor_profiles       JSON          NULL,
    macros_per_portion    JSON          NULL,
    base_serving_count    INT           NOT NULL DEFAULT 4,
    created_at            DATETIME(3)   NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
    updated_at            DATETIME(3)   NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
    PRIMARY KEY (id),
    INDEX idx_region (region)
);

CREATE TABLE recipe_ingredient (
    id                  INT UNSIGNED NOT NULL AUTO_INCREMENT,
    recipe_id           INT UNSIGNED NOT NULL,
    ingredient_id       INT UNSIGNED NOT NULL,
    amount              DECIMAL(10,2) NOT NULL DEFAULT 0.00,
    unit                VARCHAR(8)    NOT NULL DEFAULT 'g',
    substitute_options  JSON          NULL,
    created_at          DATETIME(3)   NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
    updated_at          DATETIME(3)   NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
    PRIMARY KEY (id),
    INDEX idx_recipe (recipe_id),
    INDEX idx_ingredient (ingredient_id)
);

CREATE TABLE recipe_step (
    id              INT UNSIGNED NOT NULL AUTO_INCREMENT,
    recipe_id       INT UNSIGNED NOT NULL,
    step_number     INT          NOT NULL DEFAULT 1,
    instruction     TEXT          NOT NULL,
    created_at      DATETIME(3)   NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
    updated_at      DATETIME(3)   NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
    PRIMARY KEY (id),
    INDEX idx_recipe (recipe_id)
);

CREATE TABLE shopping_list (
    id            INT UNSIGNED NOT NULL AUTO_INCREMENT,
    meal_plan_id  INT UNSIGNED NOT NULL,
    status        ENUM('open','shopping','complete') NOT NULL DEFAULT 'open',
    created_at    DATETIME(3)  NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
    completed_at  DATETIME(3)  NULL,
    updated_at    DATETIME(3)  NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
    PRIMARY KEY (id),
    INDEX idx_plan (meal_plan_id)
);

CREATE TABLE shopping_list_item (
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
    INDEX idx_ing (ingredient_id)
);
