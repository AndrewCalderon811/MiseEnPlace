package models

import "time"

// MealPlan represents a weekly or multi-day meal-prep plan.
type MealPlan struct {
	ID        string    `json:"id"`
	Name      string    `json:"name"`
	Status    string    `json:"status"` // enum: draft, list_built, shopping, in_progress, complete, abandoned
	CreatedAt time.Time `json:"created_at"`
	UpdatedAt time.Time `json:"updated_at"`
}

// MealPlanItem links a recipe to a meal plan with requested servings.
type MealPlanItem struct {
	ID                string    `json:"id"`
	MealPlanID        string    `json:"meal_plan_id"`
	RecipeID          string    `json:"recipe_id"`
	RequestedPortions int       `json:"requested_portions"`
	CreatedAt         time.Time `json:"created_at"`
	UpdatedAt         time.Time `json:"updated_at"`
}
