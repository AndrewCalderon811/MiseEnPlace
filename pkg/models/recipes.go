package models

import (
	"encoding/json"
	"time"
)

// Recipe represents a cooking recipe in the catalog.
type Recipe struct {
	ID                string          `json:"id"`
	Title             string          `json:"title"`
	ShortDescription  string          `json:"short_description"`
	Region            string          `json:"region"`
	FlavorProfiles    []string        `json:"flavor_profiles,omitempty"`
	BaseServingCount  int             `json:"base_serving_count"`
	MacrosPerPortion  json.RawMessage `json:"macros_per_portion"`
	CreatedAt         time.Time       `json:"created_at"`
	UpdatedAt         time.Time       `json:"updated_at"`
}

// RecipeIngredient is a line item linking a recipe to an ingredient with quantities.
type RecipeIngredient struct {
	ID                string          `json:"id"`
	RecipeID          string          `json:"recipe_id"`
	IngredientID      string          `json:"ingredient_id"`
	Amount            float64         `json:"amount"`
	Unit              string          `json:"unit"`
	SubstituteOptions []string        `json:"substitute_options,omitempty"`
	CreatedAt         time.Time       `json:"created_at"`
	UpdatedAt         time.Time       `json:"updated_at"`
}

// RecipeStep represents a single instruction step in a recipe.
type RecipeStep struct {
	ID            string    `json:"id"`
	RecipeID      string    `json:"recipe_id"`
	StepNumber    int       `json:"step_number"`
	Instruction   string    `json:"instruction"`
	CreatedAt     time.Time `json:"created_at"`
	UpdatedAt     time.Time `json:"updated_at"`
}
