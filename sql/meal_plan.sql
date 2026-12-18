-- get_meal_plan returns a meal plan by ID.
-- name: GetMealPlan :one
SELECT id, name, status, created_at, updated_at
FROM meal_plan
WHERE id = @id
LIMIT 1;

-- get_meal_plan_items returns all items for a meal plan.
-- name: GetMealPlanItems :one
SELECT id, meal_plan_id, recipe_id, requested_portions,
       created_at, updated_at
FROM meal_plan_item
WHERE meal_plan_id = @meal_plan_id
LIMIT 1;
