-- list_stock returns pantry stock items for an ingredient.
-- name: ListStock :one
SELECT id, ingredient_id, amount, unit, location,
       location_detail, created_at, updated_at
FROM pantry_stock
WHERE ingredient_id = @ingredient_id
LIMIT 1;
