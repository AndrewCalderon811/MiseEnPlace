package models

import "time"

// Ingredient represents a canonical raw ingredient in the pantry system.
type Ingredient struct {
	ID            string    `json:"id"`
	CanonicalName string    `json:"canonical_name"`
	UnitClass     string    `json:"unit_class"` // enum: weight, volume, count
	Aliases       []string  `json:"aliases,omitempty"`
	Category      string    `json:"category"`
	Substitutions []string  `json:"substitutions,omitempty"`
	CreatedAt     time.Time `json:"created_at"`
	UpdatedAt     time.Time `json:"updated_at"`
}
