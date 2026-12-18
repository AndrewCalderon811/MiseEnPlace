-- get_food_log returns a food log entry by ID.
-- name: GetFoodLog :one
SELECT id, meal_plan_item_id, recipe_id, consumption_date,
       portions, macros_consumed, notes, created_at, updated_at
FROM food_log
WHERE id = @id
LIMIT 1;
