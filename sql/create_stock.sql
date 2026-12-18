-- add_stock inserts a new pantry stock entry.
-- name: AddStock :exec
INSERT INTO pantry_stock (ingredient_id, amount, unit, location, location_detail)
VALUES (?, ?, ?, ?, ?);

-- list_stock returns all pantry stock items.
-- name: ListStock :many
SELECT id, ingredient_id, amount, unit, location,
       location_detail, created_at, updated_at
FROM pantry_stock
ORDER BY id;

-- get_stock returns a stock entry by ID.
-- name: GetStock :one
SELECT id, ingredient_id, amount, unit, location,
       location_detail, created_at, updated_at
FROM pantry_stock
WHERE id = ?
LIMIT 1;

-- stock_after_update returns the pantry stock after update.
-- name: GetStockAfterUpdate :one
SELECT id, ingredient_id, amount, unit, location,
       location_detail, created_at, updated_at
FROM pantry_stock
WHERE id = ?
LIMIT 1;

-- update_stock updates a pantry stock entry.
-- name: UpdateStock :exec
UPDATE pantry_stock
SET ingredient_id = ?,
    amount = ?,
    unit = ?,
    location = ?,
    location_detail = ?
WHERE id = ?;

-- delete_stock removes a pantry stock entry.
-- name: DeleteStock :exec
DELETE FROM pantry_stock
WHERE id = ?;

-- created_stock returns the pantry stock entry just inserted.
-- name: GetCreatedStock :one
SELECT id, ingredient_id, amount, unit, location,
       location_detail, created_at, updated_at
FROM pantry_stock
WHERE id = ?;
