-- get_nutrition_preset returns a preset by ID.
-- name: GetNutritionPreset :one
SELECT id, preferred_type, daily_macro_goal, created_at, updated_at
FROM nutrition_preset
WHERE id = @id
LIMIT 1;
