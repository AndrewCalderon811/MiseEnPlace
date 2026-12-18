-- get_shopping_list returns a shopping list by ID.
-- name: GetShoppingList :one
SELECT id, meal_plan_id, status, created_at, completed_at, updated_at
FROM shopping_list
WHERE id = @id
LIMIT 1;

-- get_shopping_list_items returns all items for a shopping list.
-- name: GetShoppingListItems :one
SELECT id, shopping_list_id, ingredient_id, required_amount,
       unit, source_recipe_ids, checked, notes, cut_reason,
       created_at, updated_at
FROM shopping_list_item
WHERE shopping_list_id = @shopping_list_id
LIMIT 1;
