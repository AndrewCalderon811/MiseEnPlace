package models

import "time"

// ShoppingList represents a shopping list derived from a meal plan.
type ShoppingList struct {
	ID             string    `json:"id"`
	MealPlanID     string    `json:"meal_plan_id"`
	Status         string    `json:"status"` // enum: open, shopping, complete
	CreatedAt      time.Time `json:"created_at"`
	CompletedAt    *time.Time `json:"completed_at,omitempty"`
	UpdatedAt      time.Time `json:"updated_at"`
}

// ShoppingListItem represents a single line item on a shopping list.
type ShoppingListItem struct {
	ID               string          `json:"id"`
	ShoppingListID   string          `json:"shopping_list_id"`
	IngredientID     string          `json:"ingredient_id"`
	RequiredAmount   float64         `json:"required_amount"`
	Unit             string          `json:"unit"`
	SourceRecipeIDs  []string        `json:"source_recipe_ids,omitempty"`
	Checked          bool            `json:"checked"`
	Notes            string          `json:"notes"`
	CutReason        string          `json:"cut_reason"`
	CreatedAt        time.Time       `json:"created_at"`
	UpdatedAt        time.Time       `json:"updated_at"`
}
