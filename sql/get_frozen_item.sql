-- create_frozen_item inserts a frozen item.
-- name: CreateFrozenItem :exec
INSERT INTO frozen_item (recipe_id, portions, location, location_detail)
VALUES (?, ?, ?, ?);

-- list_frozen_items returns all frozen items.
-- name: ListFrozenItems :many
SELECT id, recipe_id, portions, location, location_detail, created_at
FROM frozen_item
ORDER BY id;

-- get_frozen_item returns a frozen item by ID.
-- name: GetFrozenItem :one
SELECT id, recipe_id, portions, location, location_detail, created_at
FROM frozen_item
WHERE id = ?
LIMIT 1;

-- delete_frozen_item removes a frozen item.
-- name: DeleteFrozenItem :exec
DELETE FROM frozen_item
WHERE id = ?;
