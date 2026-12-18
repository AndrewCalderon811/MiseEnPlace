package router

import (
	"database/sql"
	"mime"
	"net/http"
	"path/filepath"
	"strings"

	"github.com/go-chi/chi/v5"

	"github.com/mise-en-make/internal/query"
	"github.com/mise-en-make/pkg/handlers"
)

// Setup creates and configures the chi router with all API groups
// and the frontend static file serve handler.
func Setup(q *query.Queries, db *sql.DB, assetFS http.FileSystem) http.Handler {
	r := chi.NewRouter()

	recipes := &handlers.RecipesHandler{Q: q, Conn: db}
	stock := &handlers.StockHandler{Q: q, Conn: db}
	plans := &handlers.PlansHandler{Q: q, Conn: db}
	shopping := &handlers.ShoppingHandler{Q: q, Conn: db}
	nutritionLogs := &handlers.NutritionLogsHandler{Q: q, Conn: db}
	nutritionGoals := &handlers.NutritionGoalsHandler{}
	nutritionPresets := &handlers.NutritionPresetsHandler{Q: q, Conn: db}

	r.Group(func(r chi.Router) {
		r.Get("/health", handlers.HealthCheck)

		r.Group(func(r chi.Router) {
			r.Get("/recipes", recipes.List)
			r.Get("/recipes/{id}", recipes.GetByID)
			r.Post("/recipes", recipes.Create)
			r.Put("/recipes/{id}", recipes.Update)
			r.Delete("/recipes/{id}", recipes.Delete)
		})

		r.Group(func(r chi.Router) {
			r.Get("/stock", stock.List)
			r.Get("/stock/{id}", stock.GetByID)
			r.Post("/stock", stock.Add)
			r.Put("/stock/{id}", stock.Update)
			r.Delete("/stock/{id}", stock.Delete)
		})

		r.Group(func(r chi.Router) {
			r.Get("/plans", plans.List)
			r.Get("/plans/{id}", plans.GetByID)
			r.Post("/plans", plans.Create)
			r.Put("/plans/{id}", plans.Update)
			r.Delete("/plans/{id}", plans.Delete)
		})

		r.Group(func(r chi.Router) {
			r.Get("/shopping", shopping.List)
			r.Get("/shopping/{id}", shopping.GetByID)
			r.Post("/shopping", shopping.Create)
			r.Put("/shopping/{id}", shopping.Update)
			r.Delete("/shopping/{id}", shopping.Delete)
			r.Post("/shopping/{id}/complete", shopping.Complete)
		})

		r.Group(func(r chi.Router) {
			r.Get("/nutrition/logs", nutritionLogs.List)
			r.Get("/nutrition/logs/{id}", nutritionLogs.GetByID)
			r.Post("/nutrition/logs", nutritionLogs.Create)
			r.Put("/nutrition/logs/{id}", nutritionLogs.Update)
			r.Delete("/nutrition/logs/{id}", nutritionLogs.Delete)
		})

		r.Group(func(r chi.Router) {
			r.Get("/nutrition/goals", nutritionGoals.Get)
			r.Get("/nutrition/goals/{id}", nutritionGoals.GetByID)
			r.Put("/nutrition/goals", nutritionGoals.Update)
			r.Delete("/nutrition/goals/{id}", nutritionGoals.Delete)
		})

		r.Group(func(r chi.Router) {
			r.Get("/nutrition/presets", nutritionPresets.List)
			r.Get("/nutrition/presets/{id}", nutritionPresets.GetByID)
			r.Post("/nutrition/presets", nutritionPresets.Create)
			r.Put("/nutrition/presets/{id}", nutritionPresets.Update)
			r.Delete("/nutrition/presets/{id}", nutritionPresets.Delete)
		})
	})

	r.Get("/*", func(w http.ResponseWriter, r *http.Request) {
		SPAHandler(assetFS).ServeHTTP(w, r)
	})

	return r
}

// SPAHandler serves static files from an embedded filesystem.
// For client-side routes that don't map to a real file, it serves fallbackHTML.
const fallbackHTML string = "/index.html"

// SPAHandler serves static files from an http.FileSystem, with SPA fallback.
func SPAHandler(assetFS http.FileSystem) http.Handler {
	return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		path := r.URL.Path
		if path == "/" {
			path = fallbackHTML
		}

		f, err := assetFS.Open(path)
		if err != nil {
			var err2 error
			f, err2 = assetFS.Open(fallbackHTML)
			if err2 != nil {
				http.NotFound(w, r)
				return
			}
			w.Header().Set("Content-Type", "text/html; charset=utf-8")
		}
		defer f.Close()

		info, err := f.Stat()
		if err != nil {
			http.NotFound(w, r)
			return
		}

		setContentType(w, info.Name())

		http.ServeContent(w, r, info.Name(), info.ModTime(), f)
	})
}

// setContentType sets the correct Content-Type header based on file extension.
func setContentType(w http.ResponseWriter, name string) {
	ext := strings.ToLower(filepath.Ext(name))
	switch ext {
	case ".css":
		w.Header().Set("Content-Type", "text/css; charset=utf-8")
	case ".js":
		w.Header().Set("Content-Type", "text/javascript; charset=utf-8")
	case ".svg":
		w.Header().Set("Content-Type", "image/svg+xml")
	case ".png":
		w.Header().Set("Content-Type", "image/png")
	case ".jpg", ".jpeg":
		w.Header().Set("Content-Type", "image/jpeg")
	case ".ico":
		w.Header().Set("Content-Type", "image/x-icon")
	case ".woff":
		w.Header().Set("Content-Type", "font/woff")
	case ".woff2":
		w.Header().Set("Content-Type", "font/woff2")
	default:
		w.Header().Set("Content-Type", mime.TypeByExtension(ext))
	}
}
