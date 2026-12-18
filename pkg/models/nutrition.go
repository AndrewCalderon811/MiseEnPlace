package models

import (
	"encoding/json"
	"time"
)

// FoodLog records a meal or snack consumption event.
type FoodLog struct {
	ID                string          `json:"id"`
	MealPlanItemID    *string         `json:"meal_plan_item_id"`
	RecipeID          *string         `json:"recipe_id"`
	ConsumptionDate   string          `json:"consumption_date"` // date string YYYY-MM-DD
	Portions          float64         `json:"portions"`
	MacrosConsumed    json.RawMessage `json:"macros_consumed"`
	Notes             string          `json:"notes"`
	CreatedAt         time.Time       `json:"created_at"`
	UpdatedAt         time.Time       `json:"updated_at"`
}

// MacroGoal stores daily macro targets for a user.
type MacroGoal struct {
	// Note: Only one row is expected (INT PK DEFAULT 1).
	ID               int           `json:"id"`
	PreferredType    json.RawMessage `json:"preferred_type,omitempty"`
	DailyMacroGoal   json.RawMessage `json:"daily_macro_goal,omitempty"`
	CreatedAt        time.Time     `json:"created_at"`
	UpdatedAt        time.Time     `json:"updated_at"`
}

// NutritionPreset stores pre-defined macro presets for quick selection.
type NutritionPreset struct {
	ID               int           `json:"id"`
	PreferredType    json.RawMessage `json:"preferred_type,omitempty"`
	DailyMacroGoal   json.RawMessage `json:"daily_macro_goal,omitempty"`
	CreatedAt        time.Time     `json:"created_at"`
	UpdatedAt        time.Time     `json:"updated_at"`
}
