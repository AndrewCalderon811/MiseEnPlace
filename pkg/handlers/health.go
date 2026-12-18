package handlers

import (
	"encoding/json"
	"net/http"
)

// HealthCheck returns a health status response.
// GET /api/health
func HealthCheck(w http.ResponseWriter, r *http.Request) {
	w.Header().Set("Content-Type", "application/json")
	resp := map[string]string{
		"status":    "ok",
		"service":   "mise-en-place",
		"version":   "0.0.1",
	}
	if err := json.NewEncoder(w).Encode(resp); err != nil {
		http.Error(w, err.Error(), http.StatusInternalServerError)
		return
	}
}
