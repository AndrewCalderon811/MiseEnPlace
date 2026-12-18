-- get_recipe_by_id returns a recipe by its primary key.
-- name: GetRecipeByID :one
SELECT id, title, short_description, region,
       flavor_profiles, macros_per_portion, base_serving_count,
       created_at, updated_at
FROM recipe
WHERE id = ?
LIMIT 1;

-- list_recipes returns all recipes.
-- name: ListRecipes :many
SELECT id, title, short_description, region,
       flavor_profiles, macros_per_portion, base_serving_count,
       created_at, updated_at
FROM recipe
ORDER BY id;

-- create_recipe inserts a new recipe.
-- name: CreateRecipe :exec
INSERT INTO recipe (title, short_description, region,
                     base_serving_count, macros_per_portion)
VALUES (?, ?, ?, ?, ?);

-- get_recipe_after_update returns the recipe after update.
-- name: GetRecipeAfterUpdate :one
SELECT id, title, short_description, region,
       flavor_profiles, macros_per_portion, base_serving_count,
       created_at, updated_at
FROM recipe
WHERE id = ?
LIMIT 1;

-- update_recipe updates an existing recipe.
-- name: UpdateRecipe :exec
UPDATE recipe
SET title = ?,
    short_description = ?,
    region = ?,
    flavor_profiles = ?,
    macros_per_portion = ?,
    base_serving_count = ?
WHERE id = ?;

-- delete_recipe deletes a recipe by ID.
-- name: DeleteRecipe :exec
DELETE FROM recipe
WHERE id = ?;

-- created_recipe returns the recipe just inserted.
-- name: GetCreatedRecipe :one
SELECT id, title, short_description, region,
       flavor_profiles, macros_per_portion, base_serving_count,
       created_at, updated_at
FROM recipe
WHERE id = ?;
