package handlers

import (
	"encoding/json"
	"net/http"

	"github.com/go-chi/chi/v5"
)

// NutritionGoalsHandler handles macro goal API endpoints.
// NOTE: No nutrition_goals table exists in the current schema.
// These endpoints are placeholders until the schema is added.
type NutritionGoalsHandler struct{}

// Get returns the current daily macro goal.
// GET /api/nutrition/goals
func (h *NutritionGoalsHandler) Get(w http.ResponseWriter, r *http.Request) {
	w.Header().Set("Content-Type", "application/json")
	w.WriteHeader(http.StatusNotImplemented)
	if err := json.NewEncoder(w).Encode(map[string]string{"message": "not yet implemented"}); err != nil {
		http.Error(w, err.Error(), http.StatusInternalServerError)
		return
	}
}

// Update or creates the daily macro goal.
// PUT /api/nutrition/goals
func (h *NutritionGoalsHandler) Update(w http.ResponseWriter, r *http.Request) {
	w.Header().Set("Content-Type", "application/json")
	w.WriteHeader(http.StatusNotImplemented)
	if err := json.NewEncoder(w).Encode(map[string]string{"message": "not yet implemented"}); err != nil {
		http.Error(w, err.Error(), http.StatusInternalServerError)
		return
	}
}

// GetByID returns a goal by its row ID.
// GET /api/nutrition/goals/:id
func (h *NutritionGoalsHandler) GetByID(w http.ResponseWriter, r *http.Request) {
	_ = chi.URLParam(r, "id")
	w.Header().Set("Content-Type", "application/json")
	w.WriteHeader(http.StatusNotImplemented)
	if err := json.NewEncoder(w).Encode(map[string]string{"message": "not yet implemented"}); err != nil {
		http.Error(w, err.Error(), http.StatusInternalServerError)
		return
	}
}

// Delete removes a goal entry.
// DELETE /api/nutrition/goals/:id
func (h *NutritionGoalsHandler) Delete(w http.ResponseWriter, r *http.Request) {
	w.WriteHeader(http.StatusNoContent)
}
