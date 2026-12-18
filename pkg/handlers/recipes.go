package handlers

import (
	"encoding/json"
	"net/http"

	"github.com/go-chi/chi/v5"
)

// RecipesHandler handles recipe API endpoints.
type RecipesHandler struct{}

// List returns a JSON array of recipes.
// GET /api/recipes
func (h *RecipesHandler) List(w http.ResponseWriter, r *http.Request) {
	w.Header().Set("Content-Type", "application/json")
	// TODO: Implement domain logic — P3+
	if err := json.NewEncoder(w).Encode([]map[string]string{}); err != nil {
		http.Error(w, err.Error(), http.StatusInternalServerError)
		return
	}
}

// GetByID returns a single recipe by ID.
// GET /api/recipes/:id
func (h *RecipesHandler) GetByID(w http.ResponseWriter, r *http.Request) {
	id := chi.URLParam(r, "id")
	_ = id
	w.Header().Set("Content-Type", "application/json")
	// TODO: Implement domain logic — P3+
	if err := json.NewEncoder(w).Encode(map[string]string{}); err != nil {
		http.Error(w, err.Error(), http.StatusInternalServerError)
		return
	}
}

// Create creates a new recipe.
// POST /api/recipes
func (h *RecipesHandler) Create(w http.ResponseWriter, r *http.Request) {
	w.Header().Set("Content-Type", "application/json")
	w.WriteHeader(http.StatusCreated)
	// TODO: Implement domain logic — P3+
	if err := json.NewEncoder(w).Encode(map[string]string{}); err != nil {
		http.Error(w, err.Error(), http.StatusInternalServerError)
		return
	}
}

// Update updates an existing recipe.
// PUT /api/recipes/:id
func (h *RecipesHandler) Update(w http.ResponseWriter, r *http.Request) {
	w.Header().Set("Content-Type", "application/json")
	// TODO: Implement domain logic — P3+
	if err := json.NewEncoder(w).Encode(map[string]string{}); err != nil {
		http.Error(w, err.Error(), http.StatusInternalServerError)
		return
	}
}

// Delete removes a recipe by ID.
// DELETE /api/recipes/:id
func (h *RecipesHandler) Delete(w http.ResponseWriter, r *http.Request) {
	w.Header().Set("Content-Type", "application/json")
	w.WriteHeader(http.StatusNoContent)
	// TODO: Implement domain logic — P3+
}
