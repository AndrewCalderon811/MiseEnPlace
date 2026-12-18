package models

import "time"

// FrozenItem tracks food portions that have been frozen for later use.
type FrozenItem struct {
	ID               string    `json:"id"`
	SourceRecipeID   string    `json:"source_recipe_id"`
	Portions         int       `json:"portions"`
	CreatedAt        time.Time `json:"created_at"`
	LocationDetail   string    `json:"location_detail"`
}
