-- create_food_log inserts a food log entry.
-- name: CreateFoodLog :exec
INSERT INTO food_log (meal_plan_item_id, recipe_id, consumption_date,
                      portions, macros_consumed, notes)
VALUES (?, ?, ?, ?, ?, ?);

-- list_food_logs returns food log entries.
-- name: ListFoodLogs :many
SELECT id, meal_plan_item_id, recipe_id, consumption_date,
       portions, macros_consumed, notes, created_at, updated_at
FROM food_log
ORDER BY consumption_date DESC, id DESC;

-- get_food_log returns a food log entry by ID.
-- name: GetFoodLog :one
SELECT id, meal_plan_item_id, recipe_id, consumption_date,
       portions, macros_consumed, notes, created_at, updated_at
FROM food_log
WHERE id = ?
LIMIT 1;

-- food_log_after_update returns the food log after update.
-- name: GetFoodLogAfterUpdate :one
SELECT id, meal_plan_item_id, recipe_id, consumption_date,
       portions, macros_consumed, notes, created_at, updated_at
FROM food_log
WHERE id = ?
LIMIT 1;

-- update_food_log updates a food log entry.
-- name: UpdateFoodLog :exec
UPDATE food_log
SET portions = ?,
    macros_consumed = ?,
    notes = ?
WHERE id = ?;

-- delete_food_log removes a food log entry.
-- name: DeleteFoodLog :exec
DELETE FROM food_log
WHERE id = ?;

-- created_food_log returns the food log entry just inserted.
-- name: GetCreatedFoodLog :one
SELECT id, meal_plan_item_id, recipe_id, consumption_date,
       portions, macros_consumed, notes, created_at, updated_at
FROM food_log
WHERE id = ?;
