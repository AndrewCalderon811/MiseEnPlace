-- list_recipes returns all recipes.
-- name: ListRecipes :one
SELECT id, title, short_description, region,
       flavor_profiles, macros_per_portion, base_serving_count,
       created_at, updated_at
FROM recipe
LIMIT 1;
