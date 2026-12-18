-- get_ingredient returns an ingredient by ID.
-- name: GetIngredientByID :one
SELECT id, canonical_name, category, aliases, substitutions,
       unit_class, created_at, updated_at
FROM ingredient
WHERE id = @id
LIMIT 1;
