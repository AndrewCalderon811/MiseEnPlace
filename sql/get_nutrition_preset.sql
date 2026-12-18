-- create_nutrition_preset inserts a nutrition preset.
-- name: CreateNutritionPreset :exec
INSERT INTO nutrition_preset (preferred_type, daily_macro_goal)
VALUES (?, ?);

-- list_nutrition_presets returns all nutrition presets.
-- name: ListNutritionPresets :many
SELECT id, preferred_type, daily_macro_goal, created_at, updated_at
FROM nutrition_preset
ORDER BY id;

-- get_nutrition_preset returns a nutrition preset by ID.
-- name: GetNutritionPreset :one
SELECT id, preferred_type, daily_macro_goal, created_at, updated_at
FROM nutrition_preset
WHERE id = ?
LIMIT 1;

-- nutrition_preset_after_update returns the preset after update.
-- name: GetNutritionPresetAfterUpdate :one
SELECT id, preferred_type, daily_macro_goal, created_at, updated_at
FROM nutrition_preset
WHERE id = ?
LIMIT 1;

-- update_nutrition_preset updates an existing preset.
-- name: UpdateNutritionPreset :exec
UPDATE nutrition_preset
SET preferred_type = ?,
    daily_macro_goal = ?
WHERE id = ?;

-- delete_nutrition_preset removes a preset by ID.
-- name: DeleteNutritionPreset :exec
DELETE FROM nutrition_preset
WHERE id = ?;

-- created_nutrition_preset returns the preset just inserted.
-- name: GetCreatedNutritionPreset :one
SELECT id, preferred_type, daily_macro_goal, created_at, updated_at
FROM nutrition_preset
WHERE id = ?;
