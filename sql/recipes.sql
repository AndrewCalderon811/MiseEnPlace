-- get_recipe_by_id returns a recipe by its primary key.
-- name: GetRecipeByID :one
SELECT id, title, short_description, region,
       flavor_profiles, macros_per_portion, base_serving_count,
       created_at, updated_at
FROM recipe
WHERE id = @id
LIMIT 1;

-- create_recipe inserts a new recipe and returns its ID.
-- name: CreateRecipe :one
INSERT INTO recipe (title, short_description, region,
                    base_serving_count, macros_per_portion)
VALUES (@title, @short_description, @region, @base_serving_count, @macros_per_portion)
RETURNING id, title, short_description, region,
          flavor_profiles, macros_per_portion, base_serving_count,
          created_at, updated_at;

-- update_recipe updates an existing recipe.
-- name: UpdateRecipe :one
UPDATE recipe
SET title = COALESCE(@title, title),
    short_description = COALESCE(@short_description, short_description),
    region = COALESCE(@region, region),
    flavor_profiles = COALESCE(@flavor_profiles, flavor_profiles),
    macros_per_portion = COALESCE(@macros_per_portion, macros_per_portion),
    base_serving_count = COALESCE(@base_serving_count, base_serving_count)
WHERE id = @id
RETURNING id, title, short_description, region,
          flavor_profiles, macros_per_portion, base_serving_count,
          created_at, updated_at;
