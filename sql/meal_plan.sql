-- create_meal_plan inserts a new meal plan.
-- name: CreateMealPlan :exec
INSERT INTO meal_plan (name, status)
VALUES (?, ?);

-- create_meal_plan_item inserts a new meal plan item.
-- name: CreateMealPlanItem :exec
INSERT INTO meal_plan_item (meal_plan_id, recipe_id, requested_portions)
VALUES (?, ?, ?);

-- meal_plan_items returns all items for a meal plan.
-- name: GetMealPlanItems :many
SELECT id, meal_plan_id, recipe_id, requested_portions, created_at, updated_at
FROM meal_plan_item
WHERE meal_plan_id = ?
ORDER BY id;

-- get_meal_plan returns a meal plan by ID.
-- name: GetMealPlan :one
SELECT id, name, status, created_at, updated_at
FROM meal_plan
WHERE id = ?
LIMIT 1;

-- meal_plan_after_update returns the meal plan after update.
-- name: GetMealPlanAfterUpdate :one
SELECT id, name, status, created_at, updated_at
FROM meal_plan
WHERE id = ?
LIMIT 1;

-- update_meal_plan updates an existing meal plan.
-- name: UpdateMealPlan :exec
UPDATE meal_plan
SET name = ?,
    status = ?
WHERE id = ?;

-- delete_meal_plan removes all meal plan items for a given plan ID.
-- name: DeleteMealPlan :exec
DELETE FROM meal_plan_item
WHERE meal_plan_id = ?;

-- delete_meal_plan_main deletes a meal plan by ID.
-- name: DeleteMealPlanMain :exec
DELETE FROM meal_plan
WHERE id = ?;

-- created_meal_plan returns the meal plan just inserted.
-- name: GetCreatedMealPlan :one
SELECT id, name, status, created_at, updated_at
FROM meal_plan
WHERE id = ?;
