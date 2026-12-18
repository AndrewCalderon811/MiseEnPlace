# Testing Process — Mise En Place

> **Status:** Design-phase reference (P1 complete, P2 pending).
> **Purpose:** Defines how automated agents (Developer, Tester, Reviewer) verify correctness throughout the project's lifecycle.
> **Mandate:** All testing is fully autonomous — no human intervention. The Tester can set up MariaDB test data, run all tests, verify behavior, and tear down — end-to-end.

---

## Table of Contents

1. [Go Backend Testing Conventions](#1-go-backend-testing-conventions)
2. [API Endpoint Testing](#2-api-endpoint-testing)
3. [SvelteKit Frontend Testing](#3-sveltekit-frontend-testing)
4. [MariaDB Test Environment Setup](#4-mariadb-test-environment-setup)
5. [CI-like Quality Gates](#5-ci-like-quality-gates)
6. [Verification Checklist](#6-verification-checklist)
7. [Database Verification Procedures](#7-database-verification-procedures)
8. [Test Data Management](#8-test-data-management)
9. [Agent-Specific Responsibilities](#9-agent-specific-responsibilities)
10. [Phase-by-Phase Coverage Targets](#10-phase-by-phase-coverage-targets)

---

## 1. Go Backend Testing Conventions

### 1.1 Test File Structure

Every Go package must have a companion `*_test.go` file in the same package directory that tests exported functions, methods, and interfaces.

Convention:
```
internal/recipes/
  ├── recipe.go       (production code)
  └── recipe_test.go  (unit tests, same package)
```

For HTTP handler integration testing, use `httptest.NewRecorder()` — never spin up a real server on a random port during tests.

### 1.2 Table-Driven Tests

All unit tests follow Go's table-driven pattern. Every test case is a struct entry with input, expected output, and an optional description field.

```go
func TestCoverageRatio(t *testing.T) {
    tests := []struct {
        name       string
        required   float64
        onHand     float64
        expected   float64
        expectDefi bool
    }{
        {
            name:       "fully covered",
            required:   1000.0,
            onHand:     1500.0,
            expected:   1.0,
            expectDefi: false,
        },
        {
            name:       "partial coverage",
            required:   1000.0,
            onHand:     800.0,
            expected:   0.8,
            expectDefi: true,
        },
        // ... more cases
    }
    // ...
}
```

### 1.3 Testing the Domain Layer (Pure Functions)

Domain logic — coverage computation, cut-set solver, unit conversion, portion scaling — must be tested as pure functions against the test database seed data, with no HTTP or DB dependency in each unit test.

```go
// TestCoverageMath exercises the coverage algorithm with
// pre-seeded Ingredient, PantryStock, MealPlanItem, and Recipe data,
// then asserts computed deficits, coverage status, and substitution flags.
func TestCoverageMath(t *testing.T) { ... }
```

### 1.4 Testing the HTTP Handler Layer

Use `httptest.NewRequest()` and `httptest.NewRecorder()` with chi's `NewRouter()` to test every API endpoint. Every handler test must assert:
- HTTP status code
- Response body JSON field presence
- Correct content-type (`application/json`)

### 1.5 Test Naming

Test functions: `TestFunctionName_CaseDescription`.
Example: `TestCoverageMath_PartialDeficit`, `TestCreateRecipe_ValidationFailure`.

### 1.6 Test Execution

```sh
# Run all tests with race detector
go test -race -count=1 ./internal/... -v

# Run a single package
go test -race -count=1 ./internal/recipes/... -v

# Run with coverage profile
go test -race -count=1 -coverprofile=coverage.out ./internal/...
```

---

## 2. API Endpoint Testing

### 2.1 Auth-Protected vs LAN-Trust Endpoints

All `/api/*` endpoints require `Authorization: Bearer <token>` on the `agent` branch. Tests that hit API routes must set this header:

```go
req.Header.Set("Authorization", "Bearer "+test.APIToken)
```

Tests that hit non-`/api/*` routes (static assets, serving `/`) do not include the token — these routes are LAN-trust (no auth).

### 2.2 Endpoint Test Matrix

Every API endpoint must have at least the following test cases:

| Test Category | Description | Expected Result |
|---|---|---|
| **Happy path** | Valid request with valid data | Correct HTTP code, valid response body |
| **Auth required** | Request without Bearer token on `/api/*` | 401 with `{"code":"AUTH_REQUIRED","message":"API token required"}` |
| **Auth invalid** | Request with wrong token | 401 |
| **Validation error** | Request with missing required fields | 422 with field-level errors |
| **Not found** | GET request for non-existent ID | 404 with `{"code":"NOT_FOUND","message":"..."}` |
| **Malformed JSON** | `POST/PUT` with invalid JSON body | 400 |
| **Idempotency** | Repeated same `POST` (if applicable) | Duplicate prevention or explicit duplicate response |

### 2.3 Recipes Endpoints

```go
// TestRecipes_GET_200WithFilters validates that GET /api/recipes
// returns correct pagination, search, region filter, and flavor filter.
func TestRecipes_GET_200WithFilters(t *testing.T) { ... }

// TestRecipes_POST_CreateRecipe validates POST /api/recipes with
// all required fields returns 201, then validates the returned
// recipe matches the request.
func TestRecipes_POST_CreateRecipe(t *testing.T) { ... }

// TestRecipes_PUT_UpdateRecipe validates partial updates.
func TestRecipes_PUT_UpdateRecipe(t *testing.T) { ... }

// TestRecipes_DELETE_Returns200 validates DELETE /api/recipes/:id
// returns 200 with {"code":"DELETED","id":"..."}.
func TestRecipes_DELETE_Returns200(t *testing.T) { ... }
```

**Key assertions for recipe CRUD:**
- `GET /api/recipes?search=chicken&region=Thai&flavor=spicy&limit=5&offset=3` returns total count and items array limited to 5.
- `POST /api/recipes` with missing `title` field returns 422 with field error `{"code":"VALIDATION_ERROR","errors":[{"field":"title","message":"required"}]}`.
- `PUT /api/recipes/:id` omits fields you don't want to change — only updated fields should reflect in response.
- `DELETE /api/recipes/:id` returns 200 + audit log entry must exist for the DELETE.

### 2.4 Stock Endpoints

```go
// TestStock_POST_Merge validates POST /api/stock adds stock and
// merges into existing row when ingredient already has stock on hand.
func TestStock_POST_Merge(t *testing.T) { ... }
```

**Key assertions:**
- Adding stock for a new ingredient → new PantryStock row.
- Adding stock for an ingredient with existing row → row amount increases (D2 merge behavior).
- `DELETE /api/stock/:id` removes the row; subsequent `GET` returns 404 or row is absent.

### 2.5 Plans Endpoints

```go
// TestPlans_POST_CreatesPlan validates POST /api/plans creates a plan
// with items, computes coverage, and returns correct initial status.
func TestPlans_POST_CreatesPlan(t *testing.T) { ... }

// TestCoverage_ComputedCoverage validates that a plan with a known
// set of items produces deterministic coverage data.
func TestCoverage_ComputedCoverage(t *testing.T) { ... }
```

**Key assertions:**
- `GET /api/plans?status=draft&all=1` returns all plans matching the status filter.
- `GET /api/plans/:id` includes the nested `coverage` object with `status`, `ingredients`, and `deficit` arrays.
- `PUT /api/plans/:id` with `addItem` adds a single item; `items` replaces the full list.
- Coverage status transitions: `"empty"` (no items) → `"covered"` (all on-hand) ↔ `"partial"` (deficits exist).

### 2.6 Shopping List Endpoints

```go
// TestShoppingList_COMPLETE triggers POST /api/shoppinglists/:id/complete
// and validates that fridge stock was updated accordingly.
func TestShoppingList_COMPLETE(t *testing.T) { ... }
```

**Key assertions:**
- `GET /api/shoppinglists` returns the single active plan's list.
- `POST /api/shoppinglists/:id/complete` returns 200 with `{"status":"completed","stockAdded":N,"planStatus":"in_progress"}`.
- After mark complete, the associated PantryStock rows reflect the purchased amounts (merged per D2).

### 2.7 Nutrition Endpoints

```go
// TestNutrition_LOG_PostMeal validates POST /api/nutrition/logs
// calculates macrosConsumed from the recipe's macrosPerPortion
// multiplied by requested portions.
func TestNutrition_LOG_PostMeal(t *testing.T) { ... }

// TestNutrition_WeeklySummary validates the aggregated summary math.
func TestNutrition_WeeklySummary(t *testing.T) { ... }
```

**Key assertions:**
- `POST /api/nutrition/logs` body `{"consumptionDate":"2026-01-15","portions":2,"recipeId":"..."}` correctly computes `macrosConsumed` = `macrosPerPortion × portions`.
- `GET /api/nutrition/weekly-summary?startDate=2026-01-01&endDate=2026-01-07` returns correct `averages`, `goalsMetCount`, `totalMeals`, and `weeklyStdDev`.
- `PUT /api/nutrition/goals` updates the stored goals and returns `{"code":"UPDATED","goals":{...}}`.

### 2.8 Audit Log Verification

Every mutation endpoint tested above must result in an audit log entry:

```go
// TestAuditLog_CREATE validates that creating a recipe via /api/recipes
// logs an audit entry with actor="api", action="CREATE".
func TestAuditLog_CREATE(t *testing.T) { ... }

// TestAuditLog_DELETE validates deletion audit trail.
func TestAuditLog_DELETE(t *testing.T) { ... }
```

Audit entry requirements:
- `actor` is `"api"` for API mutations, `"user"` for UI mutations.
- `action` matches the HTTP method's semantic meaning (`"CREATE"`, `"UPDATE"`, `"DELETE"`).
- `resource` matches the entity type (e.g., `"Recipe"`, `"PantryStock"`).
- Audit log is append-only — no test may delete or modify an existing audit entry.

### 2.9 Integration Test Runner

Use a single test function that boots the full server on an in-memory or test DB connection, runs all endpoints sequentially, and tears down:

```sh
go test -race -count=1 ./internal/api/e2e/... -run TestAPI_Integration -v
```

---

## 3. SvelteKit Frontend Testing

### 3.1 Testing Stack

| Layer | Tool | Purpose |
|---|---|---|
| Component/unit tests | Vitest (bundled with SvelteKit) | Unit tests for `+page.svelte`, `+layout.svelte`, stores, and helpers |
| E2E tests | Playwright (bundled with SvelteKit) | Browser-level integration tests — full user workflow |
| Snapshot tests | Vitest `@testing-library/svelte` | Render component and assert DOM/markup matches expected |

### 3.2 Component Tests

```svelte
<!-- RecipeCard.svelte tests -->
<script>
    import { render, fireEvent } from '@testing-library/svelte'
    import RecipeCard from './RecipeCard.svelte'
</script>

// TestRecipeCard_DisplaysTitle validates that a recipe card
// renders the recipe title, shortDescription, and region.
test('displays recipe title and metadata', () => {
    const { getByText } = render(RecipeCard, {
        props: { recipe: { title: 'Chai', shortDescription: 'Spicy Indian curry', region: 'Bengali' } }
    })
    expect(getByText('Chai')).toBeTruthy()
    expect(getByText('Spicy Indian curry')).toBeTruthy()
})
```

Every component with user interaction (inputs, buttons, toggles) must have a test case that:
- Renders the component
- Fires the event (`fireEvent.change`, `fireEvent.click`)
- Asserts the resulting state change

### 3.3 Store Tests

Stores that hold recipe lists, stock items, or plan state must have explicit tests:

```go
// Stores for recipes, stock, plans, nutrition, and shopping lists
// each have a companion .test.svelte or module test file.
```

### 3.4 E2E Tests (Playwright)

E2E tests exercise the full user journey on a running server:

```typescript
import { test, expect } from '@playwright/test'
import { seedDB } from '../e2e/seed-data.ts'

// TestE2E_RecipeCreateAndDelete validates creating a recipe
// through the UI, verifying it appears in the list, then deleting it.
test('recipe CRUD through the UI', async ({ page }) => {
    // ...
})
```

**E2E test matrix** (for core MVP):

| Test | User Journey | Assertions |
|---|---|---|
| `recipe-creation` | Fill add-recipe form → submit → verify list | Recipe appears with title, shortDescription |
| `stock-add` | Add stock item → verify list | Item appears with correct amount |
| `stock-merge` | Add same item twice → verify amount merged | Single row with merged amount (D2) |
| `plan-build` | Select recipes → adjust portions → close plan | Coverage panel shows correct deficits |
| `list-complete` | Mark shopping list complete → stock updated | Pantry amounts increased accordingly (D4) |
| `nutrition-log` | Log a meal → open nutrition tab → view summary | macrosConsumed shows correct totals |
| `api-auth` | Hit `/api/recipes` without token → submit with token | 401 without, 200 with valid token |

### 3.5 Running Frontend Tests

```sh
# Run all frontend tests
npx vitest run

# Run E2E tests against a live server
npx playwright test

# Run a single test file
npx vitest run src/lib/components/RecipeCard.svelte
npx playwright test --grep recipe
```

---

## 4. MariaDB Test Environment Setup

### 4.1 Connection via `DB_CONNECT`

All test code uses the same `DB_CONNECT` environment variable that production uses. The variable contains the full MariaDB DSN:

```
user:password@tcp(host:port)/dbname?timeout=5s&tls=skip_verify
```

The Tester must set this variable before running any test suite that hits the database.

### 4.2 Test Database Isolation

For CI and agent testing, a dedicated test database must exist to prevent polluting the production database.

```sh
# Create test database (requires shell access to MariaDB)
mariadb -e "CREATE DATABASE IF NOT EXISTS mise_en_place_test;"
```

The connection string for tests should point to this database:

```sh
export DB_CONNECT="root:@tcp(localhost:3306)/mise_en_place_test?timeout=5s&tls=skip_verify"
```

### 4.3 Seed Data Loading

Tests must be able to load seed data deterministically. Use SQL seed files:

```bash
# Seed file location (created by Developer as part of each feature branch)
seeds/001_ingredients.sql
seeds/002_recipes.sql
```

The Tester can load seed data via:

```sh
mariadb mise_en_place_test < seeds/001_ingredients.sql
mariadb mise_en_place_test < seeds/002_recipes.sql
```

### 4.4 Test Teardown

After each test:

```sql
-- Clear all mutable tables (in reverse FK order)
TRUNCATE TABLE AuditLog;
TRUNCATE TABLE FoodLog;
TRUNCATE TABLE ShoppingListItem;
TRUNCATE TABLE ShoppingList;
TRUNCATE TABLE MealPlanItem;
TRUNCATE TABLE MealPlan;
TRUNCATE TABLE PantryStock;
TRUNCATE TABLE RecipeIngredient;
TRUNCATE TABLE RecipeStep;
TRUNCATE TABLE RecipeSubstituteOption;  -- if exists
TRUNCATE TABLE Recipe;
TRUNCATE TABLE UserPreferences;
-- Ingredient and IngredientFamily are reference data — do NOT truncate
-- unless the test specifically modifies them.
```

### 4.5 Docker Compose (CI)

For CI pipelines, the test environment spins up a MariaDB container:

```yaml
# tests/docker-compose.test.yml
services:
  database:
    image: mariadb:11
    environment:
      MARIADB_ROOT_PASSWORD: testpass
      MARIADB_DATABASE: mise_en_place_test
    ports:
      - "3307:3306"
    healthcheck:
      test: ["CMD", "mariadb-admin", "ping", "-h", "localhost"]
      interval: 1s
      timeout: 5s
      retries: 10
```

---

## 5. CI-like Quality Gates

### 5.1 Gate Sequence

Every run, the Tester executes gates in strict order. If any gate fails, report failure and stop.

```
Gate 1: go vet          → static analysis
Gate 2: go build         → compiles (catches sqlc mismatches at build time)
Gate 3: golangci-lint    → lints (if installed)
Gate 4: go test -race    → unit tests
Gate 5: npm test         → frontend unit tests
Gate 6: npm run e2e      → E2E tests (optional, per CI matrix)
Gate 7: DB seed + query  → database verification (Section 7)
```

### 5.2 Gate Commands

```sh
# Gate 1: Static analysis
go vet ./internal/...

# Gate 2: Build (sqlc catches schema mismatches here)
go build -o /dev/null ./cmd/...

# Gate 3: Linting (if golangci-lint is available)
golangci-lint run ./...

# Gate 4: Unit tests
go test -race -count=1 -coverprofile=coverage.out ./internal/... -v 2>&1 | tee /tmp/go-test.log

# Gate 5: Frontend tests
npx vitest run 2>&1 | tee /tmp/vitest.log

# Gate 6: E2E tests
npx playwright test

# Gate 7: DB seed + query verification
mariadb mise_en_place_test < seeds/001_ingredients.sql
mariadb mise_en_place_test -e "SELECT COUNT(*) FROM Ingredient;"
```

### 5.3 Coverage Targets

| Phase | Go Coverage | Frontend Coverage |
|---|---|---|
| **P2 (Core MVP)** | ≥ 70% on domain layer | ≥ 50% on store/logic layers |
| **P3–P5 (Extensions)** | ≥ 80% overall | ≥ 70% on store/logic layers |

Coverage is measured with `go test -coverprofile=coverage.out` in Go and `vitest run --coverage` for Svelte.

### 5.4 Go Version Compatibility

All tests must pass on the minimum supported Go version:

```sh
go version   # must report 1.23 or later
go test -race ./...
```

---

## 6. Verification Checklist

Before marking any feature or bug fix as verified, the Tester must work through the following checklist:

### 6.1 Build & Compilation

- [ ] `go build ./...` succeeds (no errors).
- [ ] `go build -o /dev/null ./cmd/...` succeeds (single binary target).
- [ ] SQLC query files match the current schema (sqlc generate succeeds).
- [ ] Frontend `npm run build` succeeds (SvelteKit + Vite).

### 6.2 Unit Tests

- [ ] All `*_test.go` files in the modified package pass.
- [ ] All previously passing tests still pass (regression check).
- [ ] No test relies on shared mutable state between test runs (isolation).

### 6.3 API Endpoint Verification

For every API endpoint modified or added:

- [ ] `GET` endpoint returns correct 200 with expected schema.
- [ ] `POST` endpoint returns correct 201 with created resource.
- [ ] `PUT` endpoint handles partial updates correctly.
- [ ] `DELETE` endpoint returns correct 200 response.
- [ ] All auth checks work (401 for missing/invalid token on `/api/*`).
- [ ] Validation errors return 422 with field-level errors.
- [ ] `NOT_FOUND` responses return 404 with correct error format.

### 6.4 Business Logic Verification

For domain logic (coverage math, cut-set, unit conversion):

- [ ] Coverage computation produces deterministic results for known inputs.
- [ ] Portion scaling formula `requestedPortions / baseServingCount` applied correctly.
- [ ] Unit conversion rounds to appropriate precision (see coding-standards §UnitConversion).
- [ ] Cut-set solver returns minimal set (verified for small cases).

### 6.5 Database Verification

- [ ] All migrations (goose up) apply cleanly to a fresh DB.
- [ ] All migrations roll back cleanly (goose down) — if migration tests exist.
- [ ] Seed data loads without SQL errors.
- [ ] All FK constraints are satisfied after seed load.

### 6.6 Audit Trail Verification

- [ ] Every mutation creates an audit log entry.
- [ ] Audit entries record correct `actor`, `action`, `resource`, `resourceId`.
- [ ] Audit entries are append-only (no test deletes or modifies an entry).

### 6.7 Error Handling

- [ ] All errors are wrapped with context (errors.Wrap style from coding-standards).
- [ ] HTTP error responses follow the canonical JSON format.
- [ ] Panics or stack traces are never returned to clients.

### 6.8 Performance Sanity Check

- [ ] GET endpoints with 1000 items respond in < 500ms (simple load check).
- [ ] CPU profile shows no goroutine leaks after running the test suite.

---

## 7. Database Verification Procedures

### 7.1 Schema Verification

After migrations, verify the schema by querying the table list and column types:

```sql
-- Check that all expected tables exist
SELECT TABLE_NAME FROM information_schema.TABLES
WHERE TABLE_SCHEMA = 'mise_en_place_test' AND TABLE_TYPE = 'BASE TABLE'
ORDER BY TABLE_NAME;

-- Verify column types for key tables
DESCRIBE Recipe;
DESCRIBE PantryStock;
DESCRIBE MealPlan;
DESCRIBE MealPlanItem;
DESCRIBE ShoppingList;
DESCRIBE ShoppingListItem;
DESCRIBE Ingredient;
DESCRIBE IngredientAlias;
DESCRIBE IngredientFamily;
```

### 7.2 FK Integrity Verification

```sql
-- Check for orphaned records
SELECT m.id, m.meal_plan_id FROM MealPlanItem m
LEFT JOIN MealPlan mp ON mp.id = m.meal_plan_id
WHERE mp.id IS NULL;  -- should be empty

SELECT s.id, s.shopping_list_id FROM ShoppingListItem s
LEFT JOIN ShoppingList sl ON sl.id = s.shopping_list_id
WHERE sl.id IS NULL;  -- should be empty
```

### 7.3 Enum Validation Verification

All enum fields must match their documented values. Verify with:

```sql
-- For MariaDB 11, check COLUMN_TYPE for enum definitions
SELECT COLUMN_NAME, COLUMN_TYPE
FROM information_schema.COLUMNS
WHERE TABLE_SCHEMA = 'mise_en_place_test'
  AND TABLE_NAME IN ('MealPlan', 'ShoppingList', 'Recipe', 'PantryStock')
  AND COLUMN_TYPE LIKE 'enum%'
ORDER BY TABLE_NAME, COLUMN_NAME;
```

### 7.4 Index Verification

Verify that expected indexes exist for the documented queries:

```sql
-- Check indexes on key tables
SHOW INDEX FROM Recipe;
SHOW INDEX FROM PantryStock;
SHOW INDEX FROM MealPlan;
```

Expected indexes:
- `Recipe`: indexed on `title` (search), `region` (filter), `flavor_profiles` (filter)
- `PantryStock`: indexed on `ingredient_id` (FK), `location` (fridge/freezer filter)
- `MealPlan`: indexed on `status` (filter)

### 7.5 Data Integrity After Operations

After each business operation (e.g., completing a shopping list, confirming a recipe), verify the database state:

```go
// TestVerifyStockAfterComplete verifies that marking a shopping list
// complete correctly adds purchased amounts to PantryStock.
func TestVerifyStockAfterComplete(t *testing.T) {
    // 1. Record pre-state of PantryStock for relevant ingredients.
    // 2. Execute the complete operation.
    // 3. Query PantryStock again and assert amounts increased by purchased values.
    // 4. Verify the ShoppingList status transitioned to 'complete'.
    // 5. Verify the MealPlan status transitioned to 'in_progress'.
}
```

---

## 8. Test Data Management

### 8.1 Seed Data Files

Seed data lives in `seeds/` directory, loaded in order:

```
seeds/
  000_ingredients.sql    — 20+ common ingredient families
  001_recipes.sql        — 10+ starter recipes
  002_user_prefs.sql     — default daily macro goals
  003_stock.sql          — initial pantry stock (optional)
```

The Tester runs:

```sh
mariadb mise_en_place_test -e "SET FOREIGN_KEY_CHECKS=0; TRUNCATE TABLE AuditLog, FoodLog, ShoppingListItem, ShoppingList, MealPlanItem, MealPlan, PantryStock, RecipeIngredient, RecipeStep; SET FOREIGN_KEY_CHECKS=1;"
mariadb mise_en_place_test < seeds/000_ingredients.sql
mariadb mise_en_place_test < seeds/001_recipes.sql
mariadb mise_en_place_test < seeds/002_user_prefs.sql
```

### 8.2 Test Fixture Generation

For complex tests (coverage math, cut-set solver), test fixture data can be loaded programmatically:

```go
func loadTestFixture(t *testing.T, db *sql.DB) string {
    seed := seeds.LoadFixture(t, "coverage_math_complete")
    db.Exec("TRUNCATE TABLE PantryStock;")  // clear stale data
    seed.Apply(db)  // apply seed data
    return seed.PlanID
}
```

### 8.3 Test-Only Helper Functions

The `testing` package's `t.Helper()` marks helper functions so they appear one stack frame higher in test output:

```go
func expectStatusCode(t *testing.T, resp *http.Response, expected int) {
    t.Helper()
    if resp.StatusCode != expected {
        t.Errorf("expected %d, got %d", expected, resp.StatusCode)
    }
}
```

---

## 9. Agent-Specific Responsibilities

### 9.1 Developer

- Creates application source code (backend Go, frontend SvelteKit, migrations, sqlc queries).
- **Never** creates or modifies test files.
- On each feature commit, the Developer appends a summary to `.agent-log/`.

### 9.2 Tester

- Creates test files (`*_test.go`, `*.spec.ts`, Playwright tests) **only**.
- Never modifies production source code, migrations, configs, or design docs.
- Responsible for:
  - Setting up the MariaDB test database (creating DB, loading migrations, loading seed data).
  - Running all test gates (Section 5.2 commands).
  - Verifying every acceptance criterion from the Planner's plan.
  - Reporting exact pass/fail per criterion with actual command output.
  - Tearing down test data after verification.
- Reports: what was tested, what files were created, exact commands and output, pass/fail per criterion.

### 9.3 Reviewer

- Inspects the actual `git diff` to verify correctness.
- Checks for logic errors, regressions, security issues, and maintainability.
- Reports findings textually — never modifies files.
- Validates that the Tester actually ran the tests (checks for claim-only reports).

### 9.4 Planner

- Writes the implementation plan with specific acceptance criteria.
- Defines what test coverage should exist.
- May create boilerplate scaffolding (e.g., Go struct stubs, Svelte component shells) that the Developer implements into.
- **Never** creates test files or production test code.

---

## 10. Phase-by-Phase Coverage Targets

### 10.1 P2 — Core MVP

The following features must have at minimum:

| Feature | Go Tests | API Tests | E2E Tests | DB Verification |
|---|---|---|---|---|
| **Recipes CRUD** | ✔ Unit logic (validation, search) | ✔ All 5 endpoints | ✔ Create + delete UI | ✔ FK constraints |
| **Stock (Fridge)** | ✔ Unit merge logic (D2) | ✔ GET + POST + DELETE | ✔ Add + merge UI | ✔ Amounts accumulate |
| **Unit Conversion** | ✔ Weight/volume/count conversions (≥4 cases each) | N/A | N/A | N/A |
| **MealPlan** | ✔ Coverage math (≥8 cases) | ✔ GET list + GET detail + POST + PUT | ✔ Build plan UI | ✔ Coverage computed correctly |
| **Shopping List** | ✔ Unit item aggregation | ✔ GET + POST complete | ✔ Mark complete UI | ✔ Stock updated on complete (D4) |
| **API Auth** | ✔ Middleware tests (401 for missing/invalid) | ✔ All /api/* endpoints reject without token | N/A | N/A |
| **Audit Log** | ✔ CREATE/UPDATE/DELETE logging | ✔ Verify entries created on mutations | N/A | ✔ append-only invariant |
| **FoodLog (nutrition)** | ✔ Macro calculation | ✔ POST log + GET summary | N/A | N/A |
| **MacroGoals** | ✔ PUT updates, GET returns | ✔ PUT + GET endpoints | N/A | N/A |

### 10.2 P3 — Cut-Set Solver

| Feature | Tests Required |
|---|---|
| **Cut-set solver** | ≥12 unit tests covering: single ingredient deficit, multi-ingredient deficit, no-deficit (empty plan), substitution overrides, tie-breaking (D6), user override acceptance/rejection |
| **D3 validation** | Tests that user-chosen overrides still leave the plan coverable within ingredient caps |

### 10.3 P4+ — AI Surface

| Feature | Tests Required |
|---|---|
| **Stable API surface** | Contracts tests verify response schemas don't change between calls |
| **Token auth** | Integration tests verify all `/api/*` endpoints require valid token |
| **Audit log via API** | Tests verify auditor actor names match expected AI service identifiers |

---

## Appendix A: Quick Reference — All Commands

The Tester's canonical command sequence for a full quality-gate run:

```sh
# 0. Switch to agent branch (required)
git checkout agent

# 1. Ensure DB_CONNECT env var
export DB_CONNECT="root:@tcp(localhost:3306)/mise_en_place_test?timeout=5s&tls=skip_verify"

# 2. Verify MariaDB is reachable
mariadb mise_en_place_test -e "SELECT 1" || echo "DB not reachable"

# 3. Gate: go vet
go vet ./internal/...

# 4. Gate: go build
go build -o /dev/null ./cmd/...

# 5. Gate: golangci-lint (if available)
golangci-lint run ./... || echo "lint skipped"

# 6. Gate: go test
go test -race -count=1 -coverprofile=coverage.out ./internal/... -v 2>&1 | tee /tmp/go-test.log

# 7. Gate: frontend tests
npx vitest run 2>&1 | tee /tmp/vitest.log

# 8. DB seed
mariadb mise_en_place_test < seeds/000_ingredients.sql
mariadb mise_en_place_test < seeds/001_recipes.sql
mariadb mise_en_place_test < seeds/002_user_prefs.sql

# 9. Schema integrity check
mariadb mise_en_place_test -e "SELECT TABLE_NAME FROM information_schema.TABLES WHERE TABLE_SCHEMA = 'mise_en_place_test' AND TABLE_TYPE = 'BASE TABLE' ORDER BY TABLE_NAME;"

# 10. FK integrity check
mariadb mise_en_place_test -e "SELECT COUNT(*) as orphan_count FROM MealPlanItem m LEFT JOIN MealPlan mp ON mp.id = m.meal_plan_id WHERE mp.id IS NULL;"
```

## Appendix B: Cross-References

- **API endpoint specs:** [`design_docs/api.md`](design_docs/api.md)
- **Coding conventions:** [`docs/coding-standards.md`](docs/coding-standards.md)
- **Architecture & data model:** [`design_docs/architecture.md`](design_docs/architecture.md)
- **Recipes entity spec:** [`design_docs/recipes.md`](design_docs/recipes.md)
- **Fridge/Stock entity spec:** [`design_docs/fridge.md`](design_docs/fridge.md)
- **MealPlan/Coverage spec:** [`design_docs/planning.md`](design_docs/planning.md)
- **Shopping List spec:** [`design_docs/shopping-list.md`](design_docs/shopping-list.md)
- **Nutrition spec:** [`design_docs/nutrition.md`](design_docs/nutrition.md)

---

*This document is updated whenever the CI toolchain, database version, or testing framework changes.*
