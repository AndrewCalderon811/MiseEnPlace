package config

import (
	"fmt"
	"os"
)

// Config holds all runtime configuration loaded from environment variables.
type Config struct {
	DBHost     string
	DBPort     string
	DBUser     string
	DBPassword string
	DBName     string
	DBConnect  string
	Token      string
	ServerAddr string
	LogLevel   string
}

// LoadConfig reads configuration from environment variables with defaults.
func LoadConfig() (Config, error) {
	cfg := Config{
		DBHost:     "127.0.0.1",
		DBPort:     "3306",
		DBUser:     "backend",
		DBPassword: "changeme",
		DBName:     "mise_en_place",
		ServerAddr: ":8080",
		LogLevel:   "info",
	}

	cfg.DBHost = getEnvDefault("MISE_DB_HOST", cfg.DBHost)
	cfg.DBPort = getEnvDefault("MISE_DB_PORT", cfg.DBPort)
	cfg.DBUser = getEnvDefault("MISE_DB_USER", cfg.DBUser)
	cfg.DBPassword = getEnvDefault("MISE_DB_PASSWORD", cfg.DBPassword)
	cfg.DBName = getEnvDefault("MISE_DB_NAME", cfg.DBName)
	cfg.ServerAddr = getEnvDefault("MISE_SERVER_ADDR", cfg.ServerAddr)
	cfg.LogLevel = getEnvDefault("MISE_LOG_LEVEL", cfg.LogLevel)
	cfg.Token = os.Getenv("MISE_API_TOKEN")

	connStr := os.Getenv("DB_CONNECT")
	if connStr != "" {
		cfg.DBConnect = connStr
	} else {
		cfg.DBConnect = fmt.Sprintf("%s:%s@tcp(%s:%s)/%s?timeout=5s&tls=skip_verify",
			cfg.DBUser, cfg.DBPassword, cfg.DBHost, cfg.DBPort, cfg.DBName)
	}

	return cfg, nil
}

// getEnvDefault returns the environment variable value or the fallback.
func getEnvDefault(key, fallback string) string {
	if v := os.Getenv(key); v != "" {
		return v
	}
	return fallback
}
