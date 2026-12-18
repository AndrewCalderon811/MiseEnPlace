package handlers

import (
	"database/sql"
	"encoding/json"
	"net/http"
	"strconv"

	"github.com/go-chi/chi/v5"
	"github.com/mise-en-make/internal/query"
)

// NutritionLogsHandler handles food log API endpoints.
type NutritionLogsHandler struct {
	Q    *query.Queries
	Conn *sql.DB
}

// List returns a JSON array of food logs.
// GET /api/nutrition/logs
func (h *NutritionLogsHandler) List(w http.ResponseWriter, r *http.Request) {
	logs, err := h.Q.ListFoodLogs(r.Context())
	if err != nil {
		http.Error(w, err.Error(), http.StatusInternalServerError)
		return
	}
	w.Header().Set("Content-Type", "application/json")
	if err := json.NewEncoder(w).Encode(logs); err != nil {
		http.Error(w, err.Error(), http.StatusInternalServerError)
		return
	}
}

// GetByID returns a single food log by ID.
// GET /api/nutrition/logs/:id
func (h *NutritionLogsHandler) GetByID(w http.ResponseWriter, r *http.Request) {
	id, err := strconv.ParseUint(chi.URLParam(r, "id"), 10, 32)
	if err != nil {
		http.Error(w, "invalid id", http.StatusBadRequest)
		return
	}
	log, err := h.Q.GetFoodLog(r.Context(), uint32(id))
	if err != nil {
		http.Error(w, err.Error(), http.StatusNotFound)
		return
	}
	w.Header().Set("Content-Type", "application/json")
	if err := json.NewEncoder(w).Encode(log); err != nil {
		http.Error(w, err.Error(), http.StatusInternalServerError)
		return
	}
}

// Create creates a new food log entry.
// POST /api/nutrition/logs
func (h *NutritionLogsHandler) Create(w http.ResponseWriter, r *http.Request) {
	var params query.CreateFoodLogParams
	if err := json.NewDecoder(r.Body).Decode(&params); err != nil {
		http.Error(w, "invalid request body", http.StatusBadRequest)
		return
	}
	result, err := h.Conn.ExecContext(r.Context(),
		"INSERT INTO food_log (meal_plan_item_id, recipe_id, consumption_date, portions, macros_consumed, notes) VALUES (?, ?, ?, ?, ?, ?)",
		params.MealPlanItemID,
		params.RecipeID,
		params.ConsumptionDate,
		params.Portions,
		params.MacrosConsumed,
		params.Notes,
	)
	if err != nil {
		http.Error(w, err.Error(), http.StatusInternalServerError)
		return
	}
	id, err := result.LastInsertId()
	if err != nil {
		http.Error(w, err.Error(), http.StatusInternalServerError)
		return
	}
	created, err := h.Q.GetCreatedFoodLog(r.Context(), uint32(id))
	if err != nil {
		http.Error(w, err.Error(), http.StatusInternalServerError)
		return
	}
	w.Header().Set("Content-Type", "application/json")
	w.WriteHeader(http.StatusCreated)
	if err := json.NewEncoder(w).Encode(created); err != nil {
		http.Error(w, err.Error(), http.StatusInternalServerError)
		return
	}
}

// Update updates an existing food log.
// PUT /api/nutrition/logs/:id
func (h *NutritionLogsHandler) Update(w http.ResponseWriter, r *http.Request) {
	id, err := strconv.ParseUint(chi.URLParam(r, "id"), 10, 32)
	if err != nil {
		http.Error(w, "invalid id", http.StatusBadRequest)
		return
	}
	var params query.UpdateFoodLogParams
	if err := json.NewDecoder(r.Body).Decode(&params); err != nil {
		http.Error(w, "invalid request body", http.StatusBadRequest)
		return
	}
	params.ID = uint32(id)
	if err := h.Q.UpdateFoodLog(r.Context(), params); err != nil {
		http.Error(w, err.Error(), http.StatusInternalServerError)
		return
	}
	updated, err := h.Q.GetFoodLogAfterUpdate(r.Context(), uint32(id))
	if err != nil {
		http.Error(w, err.Error(), http.StatusInternalServerError)
		return
	}
	w.Header().Set("Content-Type", "application/json")
	if err := json.NewEncoder(w).Encode(updated); err != nil {
		http.Error(w, err.Error(), http.StatusInternalServerError)
		return
	}
}

// Delete removes a food log by ID.
// DELETE /api/nutrition/logs/:id
func (h *NutritionLogsHandler) Delete(w http.ResponseWriter, r *http.Request) {
	id, err := strconv.ParseUint(chi.URLParam(r, "id"), 10, 32)
	if err != nil {
		http.Error(w, "invalid id", http.StatusBadRequest)
		return
	}
	if err := h.Q.DeleteFoodLog(r.Context(), uint32(id)); err != nil {
		http.Error(w, err.Error(), http.StatusInternalServerError)
		return
	}
	w.WriteHeader(http.StatusNoContent)
}
