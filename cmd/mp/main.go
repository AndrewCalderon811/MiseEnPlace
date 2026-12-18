package main

import (
	"context"
	"database/sql"
	"embed"
	"log"
	"net/http"
	"os"
	"os/signal"
	"syscall"
	"time"

	"github.com/pressly/goose/v3"

	"github.com/mise-en-make/internal/config"
	"github.com/mise-en-make/pkg/router"
)

//go:embed build
var embeddedFS embed.FS

func main() {
	cfg, err := config.LoadConfig()
	if err != nil {
		log.Fatalf("config: %v", err)
	}

	log.Printf("config: server address %s", cfg.ServerAddr)

	// TODO: Connect to database and enable real queries — P3+
	// db, err := sql.Open("mysql", cfg.DSN)
	// if err != nil {
	// 	log.Fatalf("db: %v", err)
	// }
	// defer db.Close()
	//
	// if err := runMigrations(db); err != nil {
	// 	log.Fatalf("migrations: %v", err)
	// }

	log.Println("migrations: skipped (scaffold mode — see TODO)")

	// Build the router with all API groups and embedded frontend.
	r := router.Setup(http.FS(embeddedFS))

	srv := &http.Server{
		Addr:         cfg.ServerAddr,
		Handler:      r,
		ReadTimeout:  10 * time.Second,
		WriteTimeout: 10 * time.Second,
	}

	go func() {
		log.Printf("server: listening on %s", srv.Addr)
		if err := srv.ListenAndServe(); err != nil && err != http.ErrServerClosed {
			log.Fatalf("listen: %v", err)
		}
	}()

	// Graceful shutdown on signal.
	quit := make(chan os.Signal, 1)
	signal.Notify(quit, syscall.SIGINT, syscall.SIGTERM)
	<-quit

	log.Println("shutdown: signal received")

	ctx, cancel := context.WithTimeout(context.Background(), 5*time.Second)
	defer cancel()

	if err := srv.Shutdown(ctx); err != nil {
		log.Fatalf("shutdown: %v", err)
	}

	log.Println("server: exited cleanly")
}

// runMigrations applies all pending Goose migrations.
func runMigrations(db *sql.DB) error {
	return goose.Run("up", db, "./migrations")
}
