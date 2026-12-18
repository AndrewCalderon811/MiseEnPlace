-- create_ingredient inserts a new ingredient.
-- name: CreateIngredient :exec
INSERT INTO ingredient (canonical_name, category, aliases,
                        substitutions, unit_class)
VALUES (?, ?, ?, ?, ?);

-- list_ingredients returns all ingredients.
-- name: ListIngredients :many
SELECT id, canonical_name, category, aliases, substitutions,
       unit_class, created_at, updated_at
FROM ingredient
ORDER BY id;

-- get_ingredient returns an ingredient by ID.
-- name: GetIngredient :one
SELECT id, canonical_name, category, aliases, substitutions,
       unit_class, created_at, updated_at
FROM ingredient
WHERE id = ?
LIMIT 1;

-- ingredient_after_update returns the ingredient after update.
-- name: GetIngredientAfterUpdate :one
SELECT id, canonical_name, category, aliases, substitutions,
       unit_class, created_at, updated_at
FROM ingredient
WHERE id = ?
LIMIT 1;

-- update_ingredient updates an ingredient's properties.
-- name: UpdateIngredient :exec
UPDATE ingredient
SET canonical_name = ?,
    category = ?,
    aliases = ?,
    substitutions = ?,
    unit_class = ?
WHERE id = ?;

-- delete_ingredient removes an ingredient.
-- name: DeleteIngredient :exec
DELETE FROM ingredient
WHERE id = ?;

-- created_ingredient returns the ingredient just inserted.
-- name: GetCreatedIngredient :one
SELECT id, canonical_name, category, aliases, substitutions,
       unit_class, created_at, updated_at
FROM ingredient
WHERE id = ?;
