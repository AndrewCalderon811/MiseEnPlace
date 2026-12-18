-- create_shopping_list inserts a new shopping list.
-- name: CreateShoppingList :exec
INSERT INTO shopping_list (meal_plan_id, status)
VALUES (?, ?);

-- update_shopping_list updates a shopping list.
-- name: UpdateShoppingList :exec
UPDATE shopping_list
SET status = ?,
    completed_at = ?
WHERE id = ?;

-- complete_shopping_list marks a shopping list as complete.
-- name: CompleteShoppingList :exec
UPDATE shopping_list
SET status = 'complete',
    completed_at = CURRENT_TIMESTAMP(3)
WHERE id = ?;

-- list_shopping_lists returns all shopping lists.
-- name: ListShoppingLists :many
SELECT id, meal_plan_id, status, created_at, completed_at, updated_at
FROM shopping_list
ORDER BY id;

-- get_shopping_list returns a shopping list by ID.
-- name: GetShoppingList :one
SELECT id, meal_plan_id, status, created_at, completed_at, updated_at
FROM shopping_list
WHERE id = ?
LIMIT 1;

-- shopping_list_after_update returns the shopping list after update.
-- name: GetShoppingListAfterUpdate :one
SELECT id, meal_plan_id, status, created_at, completed_at, updated_at
FROM shopping_list
WHERE id = ?
LIMIT 1;

-- created_shopping_list returns the shopping list just inserted.
-- name: GetCreatedShoppingList :one
SELECT id, meal_plan_id, status, created_at, completed_at, updated_at
FROM shopping_list
WHERE id = ?;

-- get_shopping_list_items returns all items for a shopping list.
-- name: GetShoppingListItems :many
SELECT id, shopping_list_id, ingredient_id, required_amount,
       unit, source_recipe_ids, checked, notes, cut_reason,
       created_at, updated_at
FROM shopping_list_item
WHERE shopping_list_id = ?
ORDER BY id;

-- delete_shopping_list_items removes all items from a shopping list.
-- name: DeleteShoppingListItems :exec
DELETE FROM shopping_list_item
WHERE shopping_list_id = ?;

-- delete_shopping_list removes a shopping list by ID.
-- name: DeleteShoppingList :exec
DELETE FROM shopping_list
WHERE id = ?;
