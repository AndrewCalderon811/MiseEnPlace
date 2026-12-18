-- get_frozen_item returns a frozen item by ID.
-- name: GetFrozenItem :one
SELECT id, recipe_id, portions, location, location_detail, created_at
FROM frozen_item
WHERE id = @id
LIMIT 1;
