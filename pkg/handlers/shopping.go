package handlers

import (
	"encoding/json"
	"net/http"

	"github.com/go-chi/chi/v5"
)

// ShoppingHandler handles shopping list API endpoints.
type ShoppingHandler struct{}

// List returns a JSON array of shopping lists.
// GET /api/shopping
func (h *ShoppingHandler) List(w http.ResponseWriter, r *http.Request) {
	w.Header().Set("Content-Type", "application/json")
	// TODO: Implement domain logic — P3+
	if err := json.NewEncoder(w).Encode([]map[string]string{}); err != nil {
		http.Error(w, err.Error(), http.StatusInternalServerError)
		return
	}
}

// GetByID returns a single shopping list by ID.
// GET /api/shopping/:id
func (h *ShoppingHandler) GetByID(w http.ResponseWriter, r *http.Request) {
	_ = chi.URLParam(r, "id")
	w.Header().Set("Content-Type", "application/json")
	// TODO: Implement domain logic — P3+
	if err := json.NewEncoder(w).Encode(map[string]string{}); err != nil {
		http.Error(w, err.Error(), http.StatusInternalServerError)
		return
	}
}

// Create creates a new shopping list.
// POST /api/shopping
func (h *ShoppingHandler) Create(w http.ResponseWriter, r *http.Request) {
	w.Header().Set("Content-Type", "application/json")
	w.WriteHeader(http.StatusCreated)
	// TODO: Implement domain logic — P3+
	if err := json.NewEncoder(w).Encode(map[string]string{}); err != nil {
		http.Error(w, err.Error(), http.StatusInternalServerError)
		return
	}
}

// Update updates an existing shopping list.
// PUT /api/shopping/:id
func (h *ShoppingHandler) Update(w http.ResponseWriter, r *http.Request) {
	w.Header().Set("Content-Type", "application/json")
	// TODO: Implement domain logic — P3+
	if err := json.NewEncoder(w).Encode(map[string]string{}); err != nil {
		http.Error(w, err.Error(), http.StatusInternalServerError)
		return
	}
}

// Delete removes a shopping list by ID.
// DELETE /api/shopping/:id
func (h *ShoppingHandler) Delete(w http.ResponseWriter, r *http.Request) {
	w.Header().Set("Content-Type", "application/json")
	w.WriteHeader(http.StatusNoContent)
	// TODO: Implement domain logic — P3+
}

// Complete marks a shopping list item as done.
// POST /api/shopping/:id/complete
func (h *ShoppingHandler) Complete(w http.ResponseWriter, r *http.Request) {
	w.Header().Set("Content-Type", "application/json")
	w.WriteHeader(http.StatusOK)
	// TODO: Implement domain logic — P3+
	if err := json.NewEncoder(w).Encode(map[string]string{}); err != nil {
		http.Error(w, err.Error(), http.StatusInternalServerError)
		return
	}
}
