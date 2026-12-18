# ─── Mise En Place — Build Targets ───

APP ?= mp
BUILD_DIR ?= cmd/$(APP)/build

.PHONY: build run clean generate vet test help

# Build the Go backend (embeds frontend SPA output).
build:
	go build -o $(APP) ./cmd/$(APP)

# Run the backend (requires frontend already built — see `dev`).
run:
	go run ./cmd/$(APP)

# Full dev cycle: SvelteKit build → copy → Go build → run.
dev: frontend-build backend-dev

# Build the SvelteKit frontend bundle.
frontend-build:
	$(MAKE) -C frontend build

# Copy frontend build output into cmd/$(APP)/build for Go embed.
copy-frontend: frontend-build
	mkdir -p $(BUILD_DIR)
	cp -r frontend/build/* $(BUILD_DIR)/

# Run only Go backend (no rebuild).
backend-run:
	go run ./cmd/$(APP)

# Run Go test suite (no parallel — each package is small).
test:
	go test -v -count=1 ./...

# Run Go vet for static analysis.
vet:
	go vet ./...

# Run sqlc generate (requires `go run github.com/sqlc-dev/sqlc/cmd/sqlc` installed).
generate:
	go run github.com/sqlc-dev/sqlc/cmd/sqlc generate

# Remove generated binary and build output.
clean:
	rm -f $(APP)
	rm -rf $(BUILD_DIR)

# Show available targets.
help:
	@echo "Available targets:"
	@make -s --no-print-directory help 2>&1 || \
	grep -E '^\S+' $(MAKEFILE_LIST) | cut -d':' -f1 | sort | uniq | \
	while read t; do echo "  $$t"; done
