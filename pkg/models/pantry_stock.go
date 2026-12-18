package models

import "time"

// PantryStock tracks raw ingredient amounts stored in the kitchen.
type PantryStock struct {
	ID             string    `json:"id"`
	IngredientID   string    `json:"ingredient_id"`
	Amount         float64   `json:"amount"`
	Unit           string    `json:"unit"`     // enum: g, oz, lb, kg, ml, cup, tsp, tbsp, l, each
	Location       string    `json:"location"` // enum: fridge, freezer
	LocationDetail string    `json:"location_detail"`
	CreatedAt      time.Time `json:"created_at"`
	UpdatedAt      time.Time `json:"updated_at"`
}
