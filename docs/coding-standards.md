# Coding Standards — Mise En Place

> **Scope:** Language-specific conventions, project-wide rules, and tooling standards.
> **Status:** Design-phase reference (P1 complete, P2 pending). These conventions apply once the Developer begins Phase P2.
> **Mandate:** Every code change is evaluated against **human readability** and **efficiency**. See AGENTS.md §Coding Standards & Review Policy for the dual-criteria enforcement policy.

---

## Table of Contents

1. [Go Backend Standards](#1-go-backend-standards)
2. [SvelteKit Frontend Standards](#2-sveltekit-frontend-standards)
3. [SQL / MariaDB Standards](#3-sql-mariadb-standards)
4. [Project-Wide Standards](#4-project-wide-standards)
5. [Review Checklist](#5-review-checklist)

---

# 1. Go Backend Standards

## 1.1 Naming Conventions

### 1.1.1 General Rules

- **Exported names** use PascalCase (Go standard).
- **Unexported names** use camelCase.
- **Package names** are lowercase, single word, no underscores.
- **Acronyms/initialisms** use the idiomatic Go form: `URL`, `HTTP`, `ID`, `SHA256` — placed mid-word as `userID`, `httpServer`, `sha256Hash` (NOT `UserID`, `HTTPServer`).
- **Abbreviations** that are universally understood (e.g., `ID`, `URL`, `UUID`) follow the acronym rule above; non-standard abbreviations (`json`, `sql`, `yaml`) use lowercase as unexported (`jsonMarshal`, `sqlConn`).

```go
// GOOD — idiomatic exports
type UserPreferences struct { ... }
func GetRecipeByID(id string) (Recipe, error)
var DefaultTimeout = 30 * time.Second

// BAD — non-standard acronym casing
type UserID struct { ... }          // ← prefer UserID only if the package convention already
                                  // avoids confusion, but ID alone is better
func GetRecipeById(req Request) {...} // ← should be GetRecipeByID

// GOOD — acronym mid-word
type HTTPHandler struct{ ... }
func ParseHTTPResponse(resp) { ... }
var cache = make(map[string]interface{}) // 'cache' is unexported, lowercase is fine
```

### 1.1.2 File Naming

- Go source files are snake_case: `shopping_list_repo.go`, `coverage_engine.go`.
- Test files mirror source files: `shopping_list_repo_test.go`.
- Generated files carry a `_gen.go` suffix (e.g., `stock_gen.go` from sqlc).
- Avoid single-letter or vague names: never use `util.go`, `main.go` in non-root packages.

```go
// GOOD — descriptive, snake_case
// files: audit_trail_handler.go, recipe_domain.go, unit_converter.go

// BAD — vague names
// files: helpers.go, misc.go, utils.go
```

### 1.1.3 Interface Naming

- Single-method interfaces use the `-er` suffix convention: `Reader`, `Writer`, `Closer`, `Formatter`.
- Composite interfaces name the role: `StockReader`, `PlanRepository`.
- Keep interfaces small — typically 1–3 methods. Define them at the **caller site** (interface segregation).

```go
// GOOD — small, caller-defined interface
type RecipeStore interface {
    GetByID(ctx context.Context, id string) (Recipe, error)
    List(ctx context.Context, opts ListRecipeOptions) ([]Recipe, error)
}

// BAD — over-generalized interface with 20 methods that every caller uses 2 of
type EverythingStore interface {
    GetRecipe(...); CreateRecipe(...); DeleteRecipe(...);
    GetStock(...); AddStock(...); RemoveStock(...);
    GetPlan(...); CreatePlan(...); UpdatePlan(...);
    GetShoppingList(...); ... // 17 more methods
}
```

---

## 1.2 Package Organization & File Naming

### 1.2.1 Standard Layout

```
internal/
├── api/           # HTTP handlers, middleware, router setup (Chi)
│   ├── recipes/   # handler for /api/recipes endpoints
│   ├── stock/
│   ├── plans/
│   ├── shopping/
│   └── nutrition/
├── domain/        # Pure business logic, no framework dependencies
│   ├── coverage.go     # Coverage math engine
│   ├── unit_convert.go # Unit conversion
│   └── cut_set.go      # Minimum cut-set solver
├── db/            # Database layer
│   ├── migrations/   # goose migrations (symlinked or copied)
│   ├── sqlc/         # sqlc queries + generated code
│   ├── models_gen.go # sqlc generated types
│   └── queries_gen.go# sqlc generated query functions
├── config/        # Configuration loading, validation
└── audit/         # Audit trail logic
```

### 1.2.2 Package Rules

- **No circular dependencies.** Direction: `api → domain ← db`. The API package imports domain and db; domain imports db only for data access abstractions (interfaces). The db package never imports domain or api.
- **Each package has at most one `main.go`** (at `cmd/mise-en-place/main.go`).
- **Package-level variables** are `var` (not `var` exported from unexported packages to confuse readers).
- **Exports should be meaningful** — if every function in a package is exported, consider whether it's really the right package boundary.

---

## 1.3 Struct Field Ordering (Layout / Alignment Efficiency)

### 1.3.1 Rules

1. **Group fields by type** — all booleans together, all strings, all numeric (int → float64), all slices/maps, then all embedded or complex types.
2. **Align for efficient memory layout** — place `bool` and `string` fields last in the struct to avoid padding waste (Go pads to the size of the largest field; strings contain a pointer+length = 16 bytes, bools are 1 byte).
3. **Document any alignment-sensitive ordering** with a comment if the reasoning is non-obvious.

```go
// GOOD — fields ordered for layout efficiency
// bools, then strings, then ints, then pointers/maps at the end
type Recipe struct {
    id        string      // string group
    title     string
    shortDesc string
    region    string
    createdAt time.Time   // time.Time is 12 bytes (two ints)

    baseServingCount int       // int group
    flavorCount    int

    ingredients []RecipeIngredient  // slice pointers at end
    steps       []string
}

type StockRow struct {
    ingredientID   string
    amount         float64
    unit           string
    location       string
    createdAt      time.Time

    quantity int         // int group
    checked  bool        // bool group — placed last for alignment
}

// BAD — fields interleaved, causes padding waste
type RecipeBad struct {
    ID      string
    BaseServingCount int   // 8 bytes after string, padding needed
    Title       string
    CreatedAt time.Time   // 12 bytes, more padding
    Ingredients []RecipeIngredient  // slice pointer
    // bools mixed in — wastes 7 bytes of padding per bool
    Checked bool
    FlavorCount int
    // ...
}
```

---

## 1.4 Error Handling

### 1.4.1 Never Ignore Errors

```go
// BAD — silent error
db.Exec(ctx, query, args...)

// GOOD — return or log
_, err := db.Exec(ctx, query, args...)
if err != nil {
    return fmt.Errorf("add stock: %w", err)
}
```

### 1.4.2 Sentinel Errors for API Consumers

Define sentinel errors at the package level for business-level errors that callers can check with `errors.Is`:

```go
// GOOD — in internal/domain/recipe.go
var (
    ErrNotFound    = errors.New("not found")
    ErrConflict    = errors.New("conflict: resource already exists")
    ErrValidation  = errors.New("validation error")
)

// BAD — no sentinels, caller must compare message strings
// "not found" returned as raw fmt.Errorf("not found") — can't use errors.Is
```

### 1.4.3 Wrapping Pattern

Always wrap context with `%w` (not `%v`):

```go
// GOOD — wraps so caller can errors.Is against sentinel
return fmt.Errorf("get recipe by ID %q: %w", id, err)

// BAD — loses the error chain
return fmt.Errorf("could not fetch recipe: %v", err)
```

### 1.4.4 Error Types vs Sentinel Errors

Use `fmt.Errorf` + sentinel errors for simple domain errors. Use a custom `error` type only when you need to expose structured detail:

```go
// GOOD — simple case: sentinel + wrap
var ErrNotFound = errors.New("not found")
return nil, fmt.Errorf("stock lookup: %w", ErrNotFound)

// GOOD — structured error when caller needs field details
type ValidationErrors []ValidationError

type ValidationError struct {
    Field   string
    Message string
}

func (v ValidationErrors) Error() string {
    msgs := make([]string, len(v))
    for i, e := range v {
        msgs[i] = e.Field + ": " + e.Message
    }
    return strings.Join(msgs, "; ")
}

// BAD — creating a whole NewErrorType enum for something that fits
// in a simple sentinel. Over-engineering increases cognitive load.
```

### 1.4.5 Database Error Wrapping

```go
// GOOD — unwrap database-specific errors for sentinel mapping
if errors.Is(err, sql.ErrNoRows) {
    return nil, fmt.Errorf("get stock by ID %q: %w", id, ErrNotFound)
}
if errors.Is(err, sql.ErrTxClosed) {
    return nil, fmt.Errorf("transaction already closed: %w", err)
}
```

---

## 1.5 Context Usage

### 1.5.1 Always Accept `context.Context` First

```go
// GOOD — context is always first parameter
func GetRecipe(ctx context.Context, id string) (Recipe, error)
func HandleAddStock(w http.ResponseWriter, r *http.Request)

// BAD — context after other params
func GetRecipe(id string, ctx context.Context) (Recipe, error)
```

### 1.5.2 Never Store Context in Structs

```go
// BAD — context is not a field
type RecipeService struct {
    ctx context.Context   // MUST NOT do this
    db  *sql.DB
}

// GOOD — pass context per-call
type RecipeService struct {
    db *sql.DB
}

func (s *RecipeService) GetRecipe(ctx context.Context, id string) (Recipe, error) {
    ...
}
```

### 1.5.3 Timeout / Cancellation

- **HTTP handlers**: derive with a timeout if there is no request context already.
- **Long-running domain operations**: derive with timeout in the handler layer before passing to domain.
- **Never create unbounded goroutines** without context cancellation.

```go
// GOOD — derive timeout in handler
func (h *RecipeHandler) GetByID(w http.ResponseWriter, r *http.Request) {
    ctx, cancel := context.WithTimeout(r.Context(), 5*time.Second)
    defer cancel()

    recipe, err := h.service.GetRecipe(ctx, id)
    // ...
}

// GOOD — no timeout needed if caller already passed a context with deadline
func (s *RecipeService) GetRecipe(ctx context.Context, id string) (Recipe, error) {
    // ctx may already have a deadline from the caller (e.g., API middleware)
    rows, err := s.db.QueryContext(ctx, "SELECT * FROM recipes WHERE id = ?", id)
    // ...
}
```

### 1.5.4 Context as Return Value

Never return a context. Contexts are request-scoped values, not data.

```go
func doWork() (context.Context, Result) {  // BAD — don't return context
    ctx, cancel := context.WithTimeout(context.Background(), 10*time.Second)
    return ctx, result
}
```

---

## 1.6 Function Signatures

### 1.6.1 Parameter Ordering

Order parameters from **most general** to **most specific**:

```go
// GOOD — context, then target identifier, then optional filters
func ListRecipes(ctx context.Context, opts ListRecipesOptions) ([]Recipe, error)

// GOOD for mutations — context first, then target, then payload
func CreateRecipe(ctx context.Context, r NewRecipe) (Recipe, error)
func UpdateRecipe(ctx context.Context, id string, delta RecipeDelta) (Recipe, error)

// BAD — specific before general
func ListRecipes(opts ListRecipesOptions, ctx context.Context) ([]Recipe, error)
```

### 1.6.2 Named Returns — Policy

**Default: do not use named returns.** Use `return` without specifying the name. Named returns make debugging harder (stack traces show the named variable as zero).

**Exception:** When the function returns multiple values and the names improve readability (e.g., `items, total, err := listItems(...)` in the function body already use those names).

```go
// GOOD — plain return
func getRecipe(ctx context.Context, id string) (Recipe, error) {
    ...
    if err != nil {
        return nil, fmt.Errorf("get recipe: %w", err)
    }
    return recipe, nil
}

// BAD — named return hides the actual value until the end
func getRecipe(ctx context.Context, id string) (recipe Recipe, err error) {
    // Err: if you forget "err = ..." and just "err = something", 
    // you return (nil, nil) which silently hides the error
    recipe, err = doWork()
    return // BAD — implicit return loses context
}
```

### 1.6.3 Return Value Patterns

- **Single result:** always return `error` last.
- **Error-only functions:** return `() error` or `error`.
- **Pointer vs. Value receivers:** methods that mutate state use `*Receiver`; read-only methods may use value receiver if cheaply copyable (`struct` ≤ 2 words).

```go
// GOOD — value receiver for read-only
func (r Recipe) Title() string {
    return r.title
}

// GOOD — pointer receiver for mutation
func (r *Recipe) SetTitle(title string) {
    r.title = title
}
```

---

## 1.7 Loop Idioms

### 1.7.1 `range` vs. Index Loops

```go
// GOOD — range over values when you need both index and value (iter 1.4+)
for i, item := range items {
    fmt.Println(i, item.Name)
}

// GOOD — ignore index when not needed (use blank identifier)
for _, item := range items {
    _ = item // or just use item directly
    process(item)
}

// GOOD — range over map
for id, recipe := range recipes {
    _ = id
    _ = recipe
}

// BAD — manual index loop when range is clearer
i := 0
for i < len(items) {
    process(items[i])
    i++
}
// Only use manual loops for:
// 1. Modifying slice during iteration (adding/removing items in-place).
// 2. Overlapping ranges.
// 3. Processing multiple slices in parallel indices.

// EDGE CASE — filtering a slice in-place
// Use the "append trick": keep only items that pass the filter
func filterStock(stock []Stock, filter Filter) []Stock {
    result := stock[:0]
    for _, s := range stock {
        if filter.Matches(s) {
            result = append(result, s)
        }
    }
    return result
}
```

### 1.7.2 Iterating Over Slices Efficiently

```go
// GOOD — pre-allocate capacity when size is known
items := make([]Recipe, 0, expectedCount)
for _, row := range rows {
    items = append(items, row.ToRecipe())
}

// BAD — grows slice with each append (doubling allocations)
items := []Recipe{}
for _, row := range rows {
    items = append(items, row.ToRecipe())
}
```

---

## 1.8 Slice/Map/Struct Initialization Defaults

```go
// GOOD — explicit zero-value structs
var recipe Recipe // zero-value recipe; fine for builders
recipe.Title = "Pasta"

// GOOD — initialize maps and slices with known capacity
items := make(map[string]Recipe, 4)    // expect ~4 recipes
stock := make([]StockRow, 0, 10)       // pre-allocate 10 slots

// BAD — unbounded growth
stock := []StockRow{}   // capacity starts at 0, doubles each time

// GOOD — literal initialization for small, known structs
cfg := config.Config{
    Port:      8080,
    Token:     os.Getenv("API_TOKEN"),
    DBHost:    "localhost",
    DBName:    "mise_en_place",
    ReadOnly:  false,
}

// GOOD — use struct literals, avoid mutable global state
type Server struct {
    port    int
    db      *sql.DB
    router  *chi.Mux
    stopped chan struct{}
}

// BAD — global mutable state
var currentPort int
var dbConn *sql.DB
var serverRunning bool
```

---

## 1.9 Interface Design

### 1.9.1 Small Interfaces

```go
// GOOD — focused interface
type StockReader interface {
    GetByIngredient(ctx context.Context, ingredientID string) (StockRow, error)
    List(ctx context.Context, location StockLocation) ([]StockRow, error)
}

// GOOD — receiver on value type when method doesn't mutate
func (r StockReaderImpl) List(ctx context.Context, loc StockLocation) ([]StockRow, error) {
    // r is a value receiver — cheap to copy (just a *sql.DB pointer)
    ...
}
```

### 1.9.2 Accept Interfaces, Return Structs

```go
// GOOD — accept interface for flexibility, return concrete struct
func ProcessRecipe(ctx context.Context, store RecipeStore) error {
    // Store interface allows mocking in tests
    ...
    return nil
}

func GetRecipe(...) (Recipe, error) {
    // Recipe is a concrete struct; caller doesn't need to know the interface
    return recipe, nil
}
```

### 1.9.3 Pointer vs. Value Receivers on Interfaces

```go
// GOOD — use pointer receiver when method writes to the receiver,
// or when the struct is large (>2 pointers)
type LargeRepository struct {
    db       *sql.DB
    cache    *sync.Map
    logger   *zap.Logger
    pool     *gorm.DB
    ...     // many fields
}

func (r *LargeRepository) GetRecipe(ctx context.Context, id string) ... {
    // LargeRepository needs pointer receiver to avoid copying 64+ bytes
}

// GOOD — value receiver for small structs or immutable data readers
type Recipe struct { ... }

func (r Recipe) Summary() RecipeSummary {
    // Recipe is small enough to copy by value (1 string = 16 bytes + small fields)
    return RecipeSummary{Title: r.title, Region: r.region}
}
```

---

## 1.10 String / Int Conversion Best Practices

```go
// GOOD — strconv for simple conversions, fast + no allocation
idStr := strconv.FormatInt(int64(id), 10)
n, err := strconv.ParseInt(idStr, 10, 64) // 64-bit int

// GOOD — strconv.ParseFloat for decimal amounts
amount, _ := strconv.ParseFloat("1.5", 64)

// BAD — fmt.Sprintf for simple conversions (allocates, slower)
idStr := fmt.Sprintf("%d", id)
amount := fmt.Sprintf("%.2f", 1.5)

// GOOD — strconv.FormatFloat for formatted floats (avoids fmt allocation)
formatted := strconv.FormatFloat(amount, 'f', 2, 64) // "1.50"

// GOOD — build strings in a buffer to avoid N string allocations
func formatRecipeCard(r Recipe) string {
    var b strings.Builder
    b.WriteString(r.Title)
    b.WriteString("\n")
    b.WriteString(r.Region)
    if len(r.FlavorProfiles) > 0 {
        b.WriteString(" [")
        b.WriteString(strings.Join(r.FlavorProfiles, ", "))
        b.WriteString("]")
    }
    return b.String()
}

// BAD — N+1 string concatenation in a loop
var result string
for _, item := range items {
    result += item.Name + ", "  // allocates new string each iteration
}

// GOOD — fmt vs. strconv rule of thumb:
//   strconv: single-value conversions (int→string, float→string, bool→string)
//   fmt: multi-value formatting, string interpolation, complex layouts
```

---

## 1.11 Time Handling

### 1.11.1 time.Now() and Testing

```go
// GOOD — inject time for testability; in production, time.Now() is fine
// In domain/service code, accept time func as option:
type Config struct {
    Now func() time.Time // nil = time.Now (production); override in tests
}

func (c *Config) Now() time.Time {
    if c.Now == nil {
        return time.Now()
    }
    return c.Now()
}

// GOOD — fixed time for determinism in domain logic
type Plan struct {
    CreatedAt   time.Time
    EffectiveOn time.Time // the start of the planning window
}

// BAD — implicit time.Now() buried deep in a function with no test hook
func BuildPlan() {
    plan := &Plan{CreatedAt: time.Now()}
    // Caller can't control this for testing
}
```

### 1.11.2 Time Formatting

```go
// GOOD — consistent RFC3339 for JSON serialization
const isoFormat = time.RFC3339

// GOOD — date-only format for display
const dateFormat = "2006-01-02" // Go's reference time: Mon Jan 2 15:04:05 MST 2006

// GOOD — always use Go's reference time for format strings
formatted := t.Format("2006-01-02T15:04:05Z") // ← NOT "YYYY-MM-DD"
short := t.Format(dateFormat) // "2026-12-17"

// BAD — magic strings that look like other language conventions
t.Format("yyyy-MM-dd")     // INVALID in Go — does nothing useful
t.Format("MM/dd/yyyy")     // INVALID in Go
t.Format("DD-MM-YY HH:mm") // INVALID in Go
```

---

## 1.12 Channel Patterns

### 1.12.1 Buffered vs. Unbuffered

```go
// GOOD — unbuffered for synchronization (request-response, done signals)
done := make(chan struct{})
go func() {
    // ... do work
    close(done) // signal completion
}()
<-done        // wait

// GOOD — buffered for batching/dropped messages (throttling)
metrics := make(chan Metric, 100) // max 100 pending; drops oldest if full

// BAD — unbuffered channel where a buffer is needed (blocks the sender)
done := make(chan struct{}, 10) // confused — unbuffered pattern with buffer
```

### 1.12.2 Closing Channels

```go
// GOOD — close channel from sender only, using defer to catch panics
func worker(ctx context.Context, results chan<- Result) {
    defer close(results)
    for item := range items(ctx) {
        result := process(item)
        select {
        case results <- result:
        case <-ctx.Done():
            return
        }
    }
}

// BAD — close a channel that the receiver might also write to
ch := make(chan string, 1)
go func() {
    ch <- "hello"
}()
close(ch)           // RACE — goroutine might not have sent yet
<-ch                // PANIC: send on closed channel
```

### 1.12.3 Select with Default

```go
// GOOD — non-blocking select on channel
select {
case msg := <-notifications:
    handle(msg)
default:
    // no pending notifications, continue
}

// GOOD — select for cancellation + work
select {
case <-ctx.Done():
    return ctx.Err()
case result := <-workResult:
    return result, nil
}
```

---

## 1.13 Logging Conventions

### 1.13.1 What to Log

Use a structured logger (e.g., `zap`, `slog`). Log at minimum:

| Level | When to log |
|-------|-------------|
| `INFO` | Request start/finish, domain operations (create/update/delete), config loaded |
| `WARN` | Recoverable errors (retrying, fallback, deprecated field used) |
| `ERROR` | Unrecoverable errors (DB connection failed, unhandled panic) |
| `DEBUG` | Detailed intermediate state (only enabled in dev mode) |

```go
// GOOD — structured key-value logging
logger.Info("request completed",
    zap.String("method", r.Method),
    zap.String("path", r.URL.Path),
    zap.Int("status", w.Status),
    zap.Duration("duration", duration),
)

// BAD — unstructured strings with secrets embedded
logger.Info("user authenticated: username=" + username + " token=" + token)

// GOOD — never log secrets, tokens, or PII
logger.Info("user authenticated",
    zap.String("user_id", userID),
    zap.String("ip", clientIP),
)
```

### 1.13.2 Never Log Secrets

```go
// BAD — token, password, or API key in logs
fmt.Printf("Auth header: %s\n", r.Header.Get("Authorization"))
logger.Info("config", zap.String("api_token", cfg.Token))

// GOOD — redact or omit
logger.Info("config loaded",
    zap.String("api_token", maskString(cfg.Token)), // "••••••••••••abc1"
)
func maskString(s string) string {
    if len(s) <= 4 {
        return "••••"
    }
    return "••••" + s[len(s)-4:]
}
```

---

## 1.14 Configuration Loading

### 1.14.1 Environment Variables + Defaults

```go
// GOOD — config struct with defaults + env override + validation
type Config struct {
    Port    int
    DBHost  string
    DBName  string
    DBUser  string
    DBPass  string
    APIToken string
    LogLevel string
}

func LoadConfig() (Config, error) {
    cfg := Config{
        Port:     8080,
        DBHost:   "localhost",
        DBName:   "mise_en_place",
        DBUser:   "mise",
        LogLevel: "info",
    }

    if v := os.Getenv("MISE_PORT"); v != "" {
        n, err := strconv.Atoi(v)
        if err != nil {
            return cfg, fmt.Errorf("config MISE_PORT: %w", err)
        }
        cfg.Port = n
    }
    cfg.DBHost = getEnvDefault("MISE_DB_HOST", cfg.DBHost)
    cfg.DBUser = getEnvDefault("MISE_DB_USER", cfg.DBUser)
    cfg.DBPass = getEnvDefault("MISE_DB_PASS", cfg.DBPass)
    cfg.DBName = getEnvDefault("MISE_DB_NAME", cfg.DBName)
    cfg.APIToken = getRequiredEnv("MISE_API_TOKEN")
    cfg.LogLevel = getEnvDefault("MISE_LOG_LEVEL", cfg.LogLevel)

    // Validation
    if cfg.Port < 1 || cfg.Port > 65535 {
        return cfg, fmt.Errorf("config: invalid port %d", cfg.Port)
    }
    if cfg.APIToken == "" {
        return cfg, fmt.Errorf("config: MISE_API_TOKEN is required")
    }

    return cfg, nil
}

func getEnvDefault(key, fallback string) string {
    if v := os.Getenv(key); v != "" {
        return v
    }
    return fallback
}

func getRequiredEnv(key string) string {
    return os.Getenv(key)
}
```

### 1.14.2 Never Hardcode Secrets in Source

```go
// BAD — default password embedded in code
DBPass: "default_password_123"

// GOOD — env var or config file, never in source
// cfg.DBPass = os.Getenv("MISE_DB_PASS")
```

---

## 1.15 API Handler Patterns

### 1.15.1 Chi Handler Signature

```go
// GOOD — standard Chi handler
func (h *RecipeHandler) GetByID(w http.ResponseWriter, r *http.Request) {
    ctx := r.Context()
    id := chi.URLParam(r, "id")

    recipe, err := h.repo.GetRecipe(ctx, id)
    if err != nil {
        if errors.Is(err, ErrNotFound) {
            writeJSONError(w, http.StatusNotFound, ErrNotFound.Error())
            return
        }
        writeJSONError(w, http.StatusInternalServerError, err.Error())
        return
    }

    writeJSON(w, http.StatusOK, recipe)
}
```

### 1.15.2 JSON Response Formatting

```go
// GOOD — consistent response helpers
func writeJSON(w http.ResponseWriter, status int, v any) {
    w.Header().Set("Content-Type", "application/json")
    w.WriteHeader(status)
    json.NewEncoder(w).Encode(v)
}

func writeJSONError(w http.ResponseWriter, status int, message string) {
    writeJSON(w, status, map[string]any{
        "error":    map[string]string{"code": http.StatusText(status), "message": message},
    })
}

// GOOD — for validation errors, return field-level details
func writeValidationErrors(w http.ResponseWriter, errs ValidationErrors) {
    writeJSON(w, http.StatusUnprocessableEntity, map[string]any{
        "error": map[string]any{
            "code":    "VALIDATION_ERROR",
            "errors":  errs,
        },
    })
}
```

### 1.15.3 JSON Body Parsing with Strict Decoding

```go
// GOOD — decUnmarshal with strict JSON decoding (catches unknown fields)
func readJSON(w http.ResponseWriter, r *http.Request, v any) error {
    decoder := json.NewDecoder(r.Body)
    decoder.DisallowUnknownFields() // catch malformed requests
    if err := decoder.Decode(&v); err != nil {
        return fmt.Errorf("invalid request body: %w", err)
    }
    return nil
}

// BAD — ignores unknown fields silently
json.NewDecoder(r.Body).Decode(&v) // allows typos in JSON to slip through
```

---

## 1.16 Middleware Ordering

```go
// GOOD — middleware stack order (top to bottom, outermost first)
// 1. Recovery — catch panics before anything else
// 2. Request logging — record request before processing
// 3. CORS — applied early for preflight handling
// 4. Auth — authenticate incoming requests (token check for /api/*)
// 5. Tracing/Metrics — optional, after auth so auth failures aren't traced
// 6. Timeout — wrap the handler, innermost

func SetupRouter(cfg Config) *chi.Mux {
    r := chi.NewRouter()

    // 1. Recovery middleware (outermost — catches all panics)
    r.Use(recoveryMiddleware)

    // 2. Request logging
    r.Use(requestLogger)

    // 3. CORS (must be before auth for preflight OPTIONS)
    r.Use(corsMiddleware)

    // 4. Auth for API routes
    r.Group(func(r chi.Router) {
        r.Use(apiAuthMiddleware)
        r.Mount("/api", apiRouter())
    })

    // 5. Serve static UI
    r.Get("/*", uiHandler)

    return r
}
```

---

## 1.17 Database Interaction Patterns (sqlc)

### 1.17.1 sqlc Query Naming

```sql
-- GOOD — action-first, singular table reference
-- Queries in internal/db/sqlc/queries/

-- internal/db/sqlc/queries/recipe.sql
-- get_recipe_by_id — returns single Recipe
-- $1 is recipe id

-- $schema{
--     id: BIGINT UNSIGNED,
--     title: VARCHAR(255),
--     short_description: TEXT,
--     region: VARCHAR(100),
--     flavor_profiles: JSON,
--     base_serving_count: INT,
--     macros_per_portion: JSON,
--     created_at: DATETIME,
-- }

SELECT * FROM recipes WHERE id = $1

-- list_recipes — returns multiple Recipes
-- Optional query params: search, region, flavor, limit, offset
-- (use sqlc's :search, :region, etc. optional parameter syntax)

-- create_recipe — inserts and returns the new Recipe
-- returns: inserted recipe row (with generated id)

-- update_recipe — partial update
-- delete_recipe_by_id — deletes by primary key
```

### 1.17.2 Transaction Scopes

```go
// GOOD — transaction scoped to the function that needs atomicity
func (s *StockService) AddStockWithAudit(ctx context.Context, req AddStockRequest, logger *zap.Logger) error {
    tx, err := s.db.BeginTx(ctx, nil)
    if err != nil {
        return fmt.Errorf("begin transaction: %w", err)
    }

    // Defer rollback; commit only on explicit success path
    defer tx.Rollback()

    // Perform all database operations within this tx
    stmt, err := tx.StmtContext(ctx, s.queries.InsertStock)
    if err != nil {
        return fmt.Errorf("prepare insert: %w", err)
    }

    result, err := stmt.ExecContext(ctx, req.IngresientID, req.Amount, ...)
    if err != nil {
        return fmt.Errorf("insert stock: %w", err)
    }

    // Audit log within same transaction
    _, err = tx.ExecContext(ctx, "INSERT INTO audit_log ...", ...)
    if err != nil {
        return fmt.Errorf("audit log: %w", err)
    }

    // Only commit after ALL operations succeed
    if err := tx.Commit(); err != nil {
        return fmt.Errorf("commit transaction: %w", err)
    }

    return nil
}
```

### 1.17.3 sqlc Generated Code Usage

```go
// GOOD — use sqlc-generated query functions directly
recipe, err := q.GetRecipeByID(ctx, dbID) // types are generated, compile-checked

// BAD — raw SQL string, no compile-time safety
var recipe Recipe
err := db.QueryRowContext(ctx, "SELECT * FROM recipes WHERE id = ?", id).Scan(
    &recipe.ID, &recipe.Title, &recipe.Region, ... // easy to mis-align
)
```

---

## 1.18 Error Response JSON Shape

All API errors follow this single consistent shape (per api.md specification):

```go
// Good — this is the canonical error response shape.
// Error responses: 400, 401, 403, 404, 422, 500

// 4xx — resource errors
{"error": {"code": "...", "message": "..."}}

// 422 — validation errors
{"error": {"code": "VALIDATION_ERROR", "errors": [{"field": "...", "message": "..."}]}}
```

```go
// BAD — inconsistent error formats across handlers
{"message": "not found"}
{"error": "not found"}
{"status": "error", "detail": "validation failed"}
```

---

## 1.19 Documentation Standards (Comments)

Every exported item **must** have a godoc-style comment. Comments explain *what*, not *how*.

```go
// GOOD — godoc comment for exported function
// GetRecipeByID returns the recipe with the given ID.
// Returns ErrNotFound if no recipe exists.
func (r *RecipeService) GetRecipeByID(ctx context.Context, id string) (Recipe, error) {
    // ...
}

// GOOD — godoc comment for struct
// Recipe represents a cooking recipe in the catalog.
type Recipe struct { ... }

// BAD — comment that restates the function signature
// GetRecipeByID gets recipe by ID
func GetRecipeByID(id string) (Recipe, error) {
    // Comment says nothing over and above the name
}
```

---

# 2. SvelteKit Frontend Standards

---

## 2.1 Svelte 5 Runes Usage

### 2.1.1 $state — When to Use

```svelte
<!-- GOOD — local reactive state for component-local data -->
<script lang="ts">
  let quantity = $state(1);
  let unit = $state('g');
  let name = $state('');
</script>

<!-- GOOD — reactive objects (Svelte 5 tracks deep reactivity) -->
<script lang="ts">
  let recipe = $state({
    id: '',
    title: '',
    ingredients: [] as Array<{name: string; amount: number}>,
  });
  // Updating a nested property IS reactive in Svelte 5
  recipe.title = 'New Title'; // ✅ reactive
  recipe.ingredients.push({name: 'flour', amount: 200}); // ✅ reactive
</script>

<!-- BAD — using let (non-reactive) where reactivity is needed -->
<script lang="ts">
  let count = 0;
  function increment() {
    count++;        // ❌ NOT reactive — component won't re-render
  }
</script>
```

### 2.1.2 $derived — When to Use

```svelte
<!-- GOOD — derived values that depend on state -->
<script lang="ts">
  let quantity = $state(1);
  let pricePerUnit = $state(3.50);

  // Derived: computed from other state, doesn't need manual update
  let total = $derived(quantity * pricePerUnit);
</script>

<!-- GOOD — expensive derivation (memoized via $derived) -->
<script lang="ts">
  let searchQuery = $state('');
  let recipes = $state([] as Recipe[]);

  // $derived caches the result; re-runs only when searchQuery changes
  let filteredRecipes = $derived(
    searchQuery.trim() === ''
      ? recipes
      : recipes.filter(r => r.title.toLowerCase().includes(searchQuery.toLowerCase()))
  );
</script>

<!-- BAD — manually computing in event handler (duplication of logic) -->
<script lang="ts">
  let quantity = $state(1);
  let pricePerUnit = $state(3.50);
  let total = $state(0);
  function updateTotal() { total = quantity * pricePerUnit; }
  // ❌ must remember to call updateTotal EVERY time quantity/price changes
</script>
```

### 2.1.3 $effect — When to Use

```svelte
<!-- GOOD — side effects: fetch data, sync to localStorage, analytics -->
<script lang="ts">
  let recipeId = $state('');
  let recipe = $state(null as Recipe | null);

  // $effect runs when recipeId changes; fetches data
  $effect(() => {
    if (!recipeId) {
      recipe = null;
      return;
    }
    fetch(`/api/recipes/${recipeId}`).then(r => r.json()).then(data => {
      recipe = data;
    });
  });
</script>

<!-- BAD — put side effects inside action handlers (mixes concerns) -->
<script lang="ts">
  function saveRecipe() {
    // ❌ side effect mixed with UI logic
    localStorage.setItem('recipe', JSON.stringify(data));
  }
</script>

<!-- Good side-effect separation -->
<script lang="ts">
  let savedRecipe = $state(null as Recipe | null);

  $effect(() => {
    if (savedRecipe) {
      localStorage.setItem('recipe', JSON.stringify(savedRecipe));
    }
  });
</script>

<!-- GOOD — cleanup function to prevent memory leaks -->
<script lang="ts">
  let intervalId: ReturnType<typeof setInterval> | undefined;

  $effect(() => {
    intervalId = setInterval(() => {
        // periodic sync
    }, 30_000);
    return () => clearInterval(intervalId); // cleanup on teardown
  });
</script>
```

### 2.1.4 $state vs. Module-Level Variables

```svelte
<!-- GOOD — module-level $state for global app state (shared across components) -->
<!-- src/stores/app.ts -->
<script lang="ts">
  export let currentUser = $state<{id: string; name: string} | null>(null);
</script>

<!-- GOOD — component-local state for UI-only data -->
<script lang="ts">
  let showDetail = $state(false);
  let modalOpen = $state(false);
</script>

<!-- BAD — hiding global state in a module without $state -->
<!-- src/stores/app.ts -->
let currentUser = null; // ❌ NOT reactive — components won't update when it changes
export function setUser(user) { currentUser = user; }
```

---

## 2.2 Reactivity Boundaries

```svelte
<!-- GOOD — clear reactivity boundary: component-local $state, shared $state in stores -->
<script lang="ts">
  // Component-local (not shared)
  let search = $state('');

  // Shared (from a module-level store)
  import { settings } from '$stores/settings';
  // settings is reactive; changing settings.theme in one component updates all
</script>

<!-- GOOD — avoid mutating shared store from component-local logic -->
<script lang="ts">
  let quantity = $state(1);

  // ❌ DON'T do this — mixing local and shared state in one mutation
  settings.defaultQuantity = quantity;

  // ✅ DO this — separate concerns
  function save() { settings.defaultQuantity = quantity; }
</script>
```

---

## 2.3 Component Structure

```svelte
<!-- GOOD — recipe-card.svelte: clear sections, readable structure -->
<!-- 1. Imports first -->
<script lang="ts">
  import { flip } from 'flush-flips';
  import type { Recipe } from '$types/recipe';

  let { recipe, onSelect }: { recipe: Recipe; onSelect: (r: Recipe) => void } = $props();

  let formattedDate = $derived(formatDate(recipe.createdAt, 'MMM dd, yyyy'));
</script>

<!-- 2. Markup second -->
<div class="recipe-card" use:flip role="button" tabindex={0} on:click={() => onSelect(recipe)} on:keydown={(e) => if (e.key === 'Enter') onSelect(recipe)}>
  <h3>{recipe.title}</h3>
  <p class="region">{recipe.region}</p>
  <p class="short-description">{recipe.shortDescription}</p>
</div>

<!-- BAD — no separation, props, and markup mixed -->
<div onclick={() => handleClick()} class="card">
  <script>
    let { recipe, onSelect } = $props();
    // ... 200 lines of JS mixed together
  </script>
</div>
```

### 2.3.1 Slot Usage for Composition

```svelte
<!-- GOOD — reusable wrapper with named slots -->
<!-- src/components/panel.svelte -->
<script lang="ts">
  let { title, children, variant = 'default' }: { title: string; variant?: string } = $props();
</script>

<div class="panel panel-{variant}">
  <div class="panel-header">
    <h2 class="panel-title"><slot name="title">{title}</slot></h2>
    <slot name="actions" />
  </div>
  <div class="panel-body">
    <slot />
  </div>
</div>

<!-- Usage -->
<Panel title="Coverage">
  <span slot="actions">
    <button on:click={reset}>Reset</button>
  </span>
  <p class="coverage-item">Flour: 500g / 200g needed</p>
  <p class="coverage-item">Eggs: {missingEggs} short</p>
</Panel>
```

### 2.3.2 Component Size Limits

- **Maximum 150 lines per `.svelte` file.**
- Extract logic into separate `.ts` utility files or smaller components when exceeded.
- Keep the `<script>` section under 80 lines; markup under 100 lines.

---

## 2.4 SvelteKit Routing Conventions

### 2.4.1 File-Based Routing

```
src/
├── routes/
│   ├── +layout.svelte      # Root layout (nav bar, footer)
│   ├── +layout.ts          # Root layout load function (shared data)
│   ├── +page.svelte        # Home page (/)
│   ├── +page.ts              # Home load function (optional)
│   ├── recipes/
│   │   ├── +page.svelte        # /recipes — list all recipes
│   │   └── [id]/
│   │       └── +page.svelte    # /recipes/:id — detail view
│   ├── fridge/
│   │   └── +page.svelte        # /fridge
│   ├── freezer/
│   │   └── +page.svelte        # /freezer
│   ├── planning/
│   │   └── +page.svelte        # /planning
│   ├── shopping/
│   │   └── +page.svelte        # /shopping
│   └── nutrition/
│       └── +page.svelte        # /nutrition
```

### 2.4.2 Route Naming

- All route directories are lowercase, singular nouns: `/recipes`, `/fridge`, `/planning`.
- URL parameters use `[paramName]` convention: `[id]`, `[recipeId]`.
- Load functions in `+page.ts` or `+layout.ts` fetch data server-side; component reads via `data` prop.

```svelte
<!-- GOOD — using +page.ts load function -->
<!-- routes/recipes/[id]/+page.ts -->
<script lang="ts" context="module">
  import type { PageLoad } from './$types';

  export const load: PageLoad = async ({ params }) => {
    const res = await fetch(`/api/recipes/${params.id}`);
    if (!res.ok) throw error(res.status, 'Recipe not found');
    return res.json();
  };
</script>

<!-- GOOD — component reads data via props -->
<script lang="ts">
  import type { PageData } from './$types';

  export let data: PageData;
  // data is the return value from load() — already typed
</script>
```

### 2.4.3 Layout Hierarchy

Use nested layouts where a visual grouping is shared across routes:

```
src/routes/
├── +layout.svelte          # Shell: nav bar, header, page wrapper
├── nutrition/
│   ├── +layout.svelte      # Nutrition-specific sub-nav (daily/weekly views)
│   ├── +page.svelte        # /nutrition — default view
│   └── week/
│       └── +page.svelte    # /nutrition/week — week detail
```

---

## 2.5 TypeScript Integration

### 2.5.1 Type Definitions

```ts
// GOOD — explicit types in src/types/ for all API shapes
// src/types/recipe.ts
export interface Recipe {
  id: string;
  title: string;
  shortDescription: string;
  region: string;
  flavorProfiles: string[];
  baseServingCount: number;
  macrosPerPortion: { calories: number; protein: number; carbs: number; fat: number } | null;
  ingredients: RecipeIngredient[];
  steps: string[];
  createdAt: string; // ISO 8601
}

export interface RecipeIngredient {
  ingredientId: string;
  amount: number;
  unit: string;
  substituteOptions?: string[]; // list of ingredient IDs
}

export type RecipeCreateInput = Omit<Recipe, 'id' | 'createdAt'>;
```

### 2.5.2 Validation with Zod/superforms

```ts
// GOOD — Zod schema for API request validation
import { z } from 'zod';

const RecipeCreateSchema = z.object({
  title: z.string().min(1).max(200),
  shortDescription: z.string().max(500).optional().default(''),
  region: z.string().max(100).optional().default(''),
  flavorProfiles: z.array(z.string().max(50)).optional().default([]),
  baseServingCount: z.number().int().min(1).max(100),
  macrosPerPortion: z.object({
    calories: z.number().int().min(0),
    protein: z.number().int().min(0),
    carbs: z.number().int().min(0),
    fat: z.number().int().min(0),
  }).optional(),
  ingredients: z.array(
    z.object({
      ingredientId: z.string().min(1),
      amount: z.number().positive(),
      unit: z.string().min(1),
    })
  ).min(1),
  steps: z.array(z.string()).optional().default([]),
});

type RecipeCreateValidated = z.infer<typeof RecipeCreateSchema>;

// GOOD — superforms for Server-Side Form Handling
import { superForm } from 'sveltekit-superforms';
import { zod } from 'sveltekit-superforms/adapters';

export const load = async ({ request }) => {
  const formed = await superForm(request, zod(RecipeCreateSchema));
  return formed;
};
```

---

## 2.6 API Calls to Backend

### 2.6.1 Fetch Pattern

```ts
// GOOD — centralized API client in src/lib/api/client.ts
const API_BASE = '/api/';

async function apiRequest<T>(endpoint: string, options?: RequestInit): Promise<T> {
  const headers: Record<string, string> = {
    'Content-Type': 'application/json',
  };

  // Token auth for /api/* calls (for AI server integration)
  const token = localStorage.getItem('apiToken');
  if (token) {
    headers['Authorization'] = `Bearer ${token}`;
  }

  const res = await fetch(API_BASE + endpoint, {
    ...options,
    headers: { ...headers, ...(options?.headers as Record<string, string>) },
  });

  if (!res.ok) {
    const body = await res.json().catch(() => ({}));
    throw new APIClientError(res.status, body.message || body.error?.message || res.statusText);
  }

  return res.json();
}

// Method wrappers
export async function getRecipes(params?: Record<string, string>): Promise<RecipeListResponse> {
  const qs = new URLSearchParams(params).toString();
  return apiRequest('/recipes' + (qs ? '?' + qs : ''));
}

export async function createRecipe(data: RecipeCreateInput): Promise<Recipe> {
  return apiRequest('/recipes', { method: 'POST', body: JSON.stringify(data) });
}

// GOOD — typed error class
export class APIClientError extends Error {
  constructor(
    public readonly status: number,
    public readonly body: { code?: string; message?: string; errors?: Array<{field: string; message: string}> }
  ) {
    super(body.message || `API error ${status}`);
  }
}
```

### 2.6.2 Error Handling on the UI Side

```svelte
<!-- GOOD — try/catch with user-friendly error display -->
<script lang="ts">
  import { createRecipe } from '$lib/api/client';
  import { showToast } from '$lib/ui/toast';

  let submitting = $state(false);
  let errorMessage = $state('');

  async function handleSubmit(formData: FormData) {
    submitting = true;
    errorMessage = '';
    try {
      const data = Object.fromEntries(formData);
      await createRecipe(data as RecipeCreateInput);
      showToast('success', 'Recipe saved successfully');
    } catch (err) {
      if (err instanceof APIClientError) {
        errorMessage = err.body.message || 'Failed to save recipe';
        showToast('error', errorMessage);
      }
    } finally {
      submitting = false;
    }
  }
</script>
```

---

## 2.7 Store Patterns

### 2.7.1 Module-Level $state Stores

```ts
// GOOD — module-level $state for app-wide shared state
// src/stores/auth.ts
export const auth = {
  // In Svelte 5, module-level state must be accessed via a getter pattern
  // to enable reactivity. The recommended approach:
  _user: $state<{id: string; name: string} | null>(null),

  get user() { return this._user; },

  login(user: {id: string; name: string}) {
    this._user = user;
  },
  logout() {
    this._user = null;
  },
};
```

### 2.7.2 When to Use Stores vs. Local $state

```text
Rule of thumb:
- Component-local UI state (toggle, modal open, form fields) → local $state
- State shared across multiple unrelated components → module store
- State that survives navigation (e.g., auth token) → module store + localStorage
- Derived state from existing state → $derived (no store needed)
```

---

## 2.8 Styling Conventions (Tailwind CSS)

### 2.8.1 Class Ordering

```svelte
<!-- GOOD — logical groupings: layout → sizing → position → spacing → visual -->
<div class="
  <!-- Layout -->
  flex items-center justify-between
  <!-- Sizing -->
  w-full max-w-2xl
  <!-- Positioning -->
  relative top-0 left-0
  <!-- Spacing -->
  p-4 m-2 mx-auto
  <!-- Visual -->
  rounded-lg bg-white shadow-md border border-gray-200
  <!-- Interactive states -->
  hover:shadow-lg hover:border-blue-300
  <!-- Responsive -->
  sm:p-6 md:w-3/4 lg:px-8
  <!-- State -->
  disabled:opacity-50 disabled:cursor-not-allowed
">
  Content
</div>
```

### 2.8.2 Responsive Breakpoints

```svelte
<!-- GOOD — mobile-first breakpoint usage -->
<!-- Base styles (mobile) → sm (640px) → md (768px) → lg (1024px) -->
<div class="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 gap-4">
  <!-- 1 column on mobile, 2 at sm, 3 at lg -->
</div>

<!-- BAD — desktop-first (start with lg styles, then scale down) -->
<div class="lg:grid lg:grid-cols-3 sm:grid-cols-2 grid-cols-1">
  <!-- ❌ breaks mobile-first approach; harder to reason about -->
</div>
```

---

## 2.9 Form Patterns

### 2.9.1 Validation + Submission

```svelte
<!-- GOOD — client-side validation + server-side confirmation -->
<script lang="ts">
  import { z } from 'zod';

  const StockSchema = z.object({
    ingredientId: z.string().min(1),
    amount: z.number().positive(),
    unit: z.enum(['g', 'kg', 'ml', 'l', 'oz', 'lb', 'each', 'cup', 'tbsp', 'tsp']),
    location: z.enum(['fridge', 'freezer']),
  });

  let amount = $state('');
  let unit = $state('g');
  let location = $state<'fridge' | 'freezer'>('fridge');
  let errors = $state<string[]>([]);

  async function handleSubmit() {
    const parsed = StockSchema.safeParse({
      ingredientId: selectedIngredientId,
      amount: parseFloat(amount),
      unit,
      location,
    });

    if (!parsed.success) {
      errors = parsed.error.errors.map(e => e.message);
      return;
    }

    // Submit to backend
    try {
      await addStock(parsed.data);
      /* success — shown via toast */
    } catch (err) {
      errors = [err.message || 'Failed to add stock'];
    }
  }
</script>

{#if errors.length > 0}
  <div class="errors" role="alert">
    {#each errors as error (error)}
      <p>{error}</p>
    {/each}
  </div>
{/if}
```

### 2.9.2 Client vs. Server Validation

```text
Rule: Client-side validation is a convenience (better UX); server-side validation is mandatory.
Backend always re-validates all inputs — never trust the frontend.
```

---

## 2.10 Page Transitions and Loading States

```svelte
<!-- GOOD — loading indicator during data fetch -->
<script lang="ts">
  let loading = $state(true);
  let data = $state(null as Recipe | null);

  $effect(() => {
    loading = true;
    fetch('/api/recipes/current')
      .then(r => r.json())
      .then(d => { data = d; })
      .finally(() => { loading = false; });
  });
</script>

{#if loading}
  <div role="status" aria-live="polite">
    <p>Loading...</p>
    <ProgressSpinner />
  </div>
{:else if error}
  <ErrorDisplay message={error} />
{:else}
  <RecipeDetail data={data} />
{/if}
```

---

## 2.11 Error / Success UI Patterns

```svelte
<!-- GOOD — toast notifications for transient feedback -->
<!-- Toast component: auto-dismiss after 4 seconds, manual close available -->
<Toast message="Recipe added successfully" type="success" duration={4000} />
<Toast message="Network error" type="error" duration={6000} />

<!-- GOOD — inline errors for form validation -->
<label>Amount</label>
<input bind:value={amount} aria-invalid={!!errors.amount} />
{#if errors.amount}
  <p class="text-red-600 text-sm mt-1" role="alert">{errors.amount}</p>
{/if}

<!-- Good — inline success confirmation for actions -->
{#if showConfirmation}
  <div class="bg-green-100 border border-green-400 text-green-700 px-4 py-3 rounded" role="status">
    Stock updated successfully
  </div>
{/if}
```

---

## 2.12 Accessibility Basics

```svelte
<!-- GOOD — semantic HTML + ARIA for complex components -->
<div role="tablist" aria-label="Plan items" class="flex gap-4">
  <button role="tab" aria-selected={active === 'overview'}>Overview</button>
  <button role="tab" aria-selected={active === 'details'}>Details</button>
</div>

<!-- Good — keyboard navigation for interactive items -->
<div role="button" tabindex={0} on:keydown={(e) => if (e.key === 'Enter' || e.key === ' ') onSelect()} on:click={onSelect}>
  Select Recipe
</div>

<!-- GOOD — form labels linked to inputs -->
<label for="recipe-search">Search recipes:</label>
<input id="recipe-search" bind:value={search} type="search" placeholder="Find recipes..." />

<!-- BAD — unlabelled interactive elements -->
<input type="search" placeholder="Search..." /> {/* ❌ no label */}
<div onclick={handleClick}>Delete</div> {/* ❌ no role/tabindex/keyboard handler */}
```

---

## 2.13 Performance Optimizations

### 2.13.1 Avoiding Unnecessary Re-renders

```svelte
<!-- GOOD — use $state for truly reactive data, avoid re-deriving in markup -->
<script lang="ts">
  let recipes = $state<Recipe[]>([]);

  // ❌ DON'T: recompute on every render
  // function getFilteredRecipes(query: string) {
  //   return recipes.filter(r => r.title.includes(query.toLowerCase()));
  // }

  // ✅ DO: $derived caches the result
  let filteredRecipes = $derived(
    searchQuery.trim() === ''
      ? recipes
      : recipes.filter(r => r.title.toLowerCase().includes(searchQuery.toLowerCase()))
  );

  // ✅ DO: use $derived for expensive formatting
  let formattedDate = $derived(new Date(recipe.createdAt).toLocaleDateString());
</script>

<!-- GOOD — avoid passing large objects as props when only a few fields are needed -->
<!-- ❌ Bad: Pass entire recipe object when only title is needed -->
<RecipeCard recipe={recipe} />  // re-renders on ANY recipe field change

<!-- ✅ Good: Pass only what's needed -->
<RecipeListitem title={recipe.title} region={recipe.region} />
// Or use slot for children that don't need re-rendering
<RecipeCard>{recipe.title}</RecipeCard>
```

### 2.13.2 Memoizing Expensive Operations

```svelte
<!-- GOOD — $derived for memoization, $effect for side effects with cleanup -->
<script lang="ts">
  let stockItems = $state<StockRow[]>([]);

  // $derived: only recomputes when stockItems actually changes
  let totalStockItems = $derived(stockItems.length);

  // $derived for expensive grouping operation
  let groupedByCategory = $derived(
    stockItems.reduce((groups, item) => {
      groups[item.category] = (groups[item.category] || 0) + 1;
      return groups;
    }, {} as Record<string, number>)
  );
</script>
```

---

## 2.14 File Naming Conventions

```
src/
├── lib/
│   ├── api/            # API client code
│   │   ├── client.ts       # Fetch wrappers
│   │   └── endpoints.ts    # Typed function wrappers
│   ├── stores/         # Module-level $state stores
│   │   ├── auth.ts
│   │   └── settings.ts
│   ├── ui/             # Shared UI components
│   │   ├── toast.ts        # Toast system
│   │   ├── modal.ts        # Modal system
│   │   └── error-display.svelte
│   └── util/           # Utility functions
│       ├── date.ts
│       └── format.ts
├── types/              # TypeScript type definitions
│   ├── recipe.ts
│   ├── stock.ts
│   └── index.ts
├── routes/             # SvelteKit routes (see §2.4)
└── app.html            # Root HTML template
```

- **Components:** `PascalCase.svelte` (e.g., `RecipeCard.svelte`, `CoveragePanel.svelte`).
- **Pages:** `+page.svelte` (always exactly this name, per SvelteKit convention).
- **Layouts:** `+layout.svelte` (always exactly this name).
- **Store files:** `camelCase.ts` (e.g., `auth.ts`, `settings.ts`).
- **Utility files:** `camelCase.ts` (e.g., `date.ts`, `format.ts`).
- **Type files:** `PascalCase.ts` (e.g., `recipe.ts`, `stock.ts`).

---

## 2.15 Code Organization

```text
Rules for code organization:
1. Component markup must be readable — if a file exceeds ~150 lines, split it.
2. Utility functions go in src/lib/util/ — never duplicate logic across components.
3. API client code goes in src/lib/api/ — single source of truth for all backend calls.
4. Type definitions go in src/types/ — one file per domain entity.
5. Module-level stores go in src/stores/ — one store per concern (auth, settings, UI state).
6. Shared UI components (buttons, toasts, modals) go in src/lib/ui/ — not in the component's own directory.
7. No circular dependencies between directories.
```

---

# 3. SQL / MariaDB Standards

---

## 3.1 DDL Conventions

### 3.1.1 Table and Column Naming

- **Table names:** lowercase, plural, snake_case. Use the entity name from the design: `recipes`, `pantry_stock`, `meal_plans`, `shopping_list_items`.
- **Column names:** lowercase, snake_case. Use short, descriptive names: `user_id`, `recipe_id`, `base_serving_count`.
- **Primary Key:** Always `id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY`.
- **Foreign Keys:** Plural foreign keys reference singular tables: `recipe_id REFERENCES recipes(id)`.
- **Audit columns:** Every table gets `created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3)` and `updated_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3)`.

```sql
-- GOOD — complete table definition with conventions
CREATE TABLE IF NOT EXISTS recipes (
    id            BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
    title         VARCHAR(255)    NOT NULL COMMENT 'Recipe display title',
    short_desc    TEXT            NOT NULL DEFAULT '' COMMENT 'Brief one-line description',
    region        VARCHAR(100)    NOT NULL DEFAULT '' COMMENT 'Culinary region',
    flavor_profiles JSON          NOT NULL DEFAULT '[]' COMMENT 'Array of flavor tags (JSON)',
    base_serving_count INT         NOT NULL DEFAULT 4 COMMENT 'Yield in portions',
    macros_per_portion JSON                   COMMENT 'Per-serving macros (nullable)',
    created_at    DATETIME(3)     NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
    updated_at    DATETIME(3)     NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),

    CONSTRAINT fk_recipes_owner
        FOREIGN KEY (owner_id) REFERENCES users(id)
        ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
  COMMENT='Cooking recipe catalog';
```

### 3.1.2 Column Naming Conventions

```sql
-- GOOD — clear convention for common patterns
created_at DATETIME(3)           -- creation timestamp
updated_at DATETIME(3)           -- last modified timestamp
deleted_at DATETIME(3) NULL      -- soft delete (nullable; NULL means not deleted)
is_active TINYINT(1) DEFAULT 1   -- boolean flag (TINYINT(1), NOT VARCHAR)

-- Foreign key columns are singular:
recipe_id BIGINT UNSIGNED NOT NULL   -- reference to recipes table

-- Plural join tables:
recipe_ingredient_map (maps Recipe ↔ Ingredient)
```

---

## 3.2 Index Strategies

### 3.2.1 When to Add Indexes

```sql
-- GOOD — always index foreign keys
ALTER TABLE recipe_ingredients ADD INDEX fk_recipe (recipe_id);

-- Good — index query filters
ALTER TABLE recipes ADD INDEX idx_region (region);
ALTER TABLE recipes ADD FULLTEXT INDEX ft_title_desc (title, short_desc);

-- Good — index composite columns for common queries
ALTER TABLE pantry_stock ADD INDEX idx_location_ingredient (location, ingredient_id);

-- BAD — indexing every column (wastes storage, slows writes)
-- Don't add indexes on:
-- 1. Columns rarely used in WHERE/JOIN
-- 2. Already-unique columns (PRIMARY KEY covers uniqueness, but NOT the lookup path)
-- 3. Cardinality-1 columns (e.g., a boolean "is_active" — useless index)
```

### 3.2.2 Index Naming

```sql
-- GOOD — descriptive index names
ALTER TABLE recipes ADD INDEX idx_region (region);
ALTER TABLE pantry_stock ADD INDEX idx_location_ingredient (location, ingredient_id);
ALTER TABLE shopping_list_items ADD INDEX idx_plan_fk (plan_id);

-- BAD — auto-generated names (idx_1, idx_2, fk_1)
```

---

## 3.3 Query Patterns

### 3.3.1 SELECT * Prohibition

```sql
-- GOOD — explicitly list columns
SELECT id, title, short_desc, region, base_serving_count
FROM recipes
WHERE id = ?;

SELECT r.id, r.title, ri.amount, ri.unit
FROM recipes r
JOIN recipe_ingredients ri ON ri.recipe_id = r.id
WHERE r.id = ?;

-- BAD — SELECT * — fragile to schema changes, wastes bandwidth
SELECT * FROM recipes WHERE id = ?;
SELECT * FROM recipes r JOIN recipe_ingredients ri ON ri.recipe_id = r.id;
```

### 3.3.2 Join Patterns

```sql
-- GOOD — explicit JOIN syntax with table aliases
SELECT r.title, r.region, ri.amount, ri.unit
FROM recipes r
INNER JOIN recipe_ingredients ri ON ri.recipe_id = r.id
WHERE r.id = ?;

-- GOOD — LEFT JOIN for optional relations
SELECT r.title, COALESCE(rp.preferred_type_id, i.id) AS effective_ingredient_id
FROM recipes r
LEFT JOIN recipe_preferences rp ON rp.ingredient_id = r.id
LEFT JOIN ingredients i ON i.id = rp.preferred_type_id
WHERE r.title = ?;
```

### 3.3.3 CTEs for Complex Queries

```sql
-- GOOD — CTEs for readable complex queries (MariaDB 10.2+)
WITH recipe_demand AS (
    SELECT
        rmi.ingredient_id,
        SUM(
            ri.amount * (rmi.requested_portions / r.base_serving_count)
        ) AS total_required
    FROM meal_plan_items rmi
    JOIN recipes r ON r.id = rmi.recipe_id
    JOIN recipe_ingredients ri ON ri.recipe_id = r.id
    WHERE rmi.plan_id = ?
    GROUP BY rmi.ingredient_id
),
stock_available AS (
    SELECT ingredient_id, SUM(amount) AS available
    FROM pantry_stock
    WHERE location = 'fridge'
    GROUP BY ingredient_id
)
SELECT
    d.ingredient_id,
    d.total_required,
    COALESCE(s.available, 0) AS available,
    d.total_required - COALESCE(s.available, 0) AS deficit
FROM recipe_demand d
LEFT JOIN stock_available s ON s.ingredient_id = d.ingredient_id
WHERE d.total_required > COALESCE(s.available, 0);
```

---

## 3.4 sqlc Query Naming Convention

All SQL query files in `internal/db/sqlc/queries/` use **action-first, singular table** naming:

```
get_recipe_by_id.sql         -- SELECT single recipe by ID
list_recipes.sql             -- SELECT many recipes (paginated, filterable)
create_recipe.sql            -- INSERT recipe, return generated ID
update_recipe.sql            -- UPDATE recipe (partial)
delete_recipe_by_id.sql      -- DELETE recipe by PK

get_stock_by_ingredient.sql
list_stock.sql
add_stock.sql                -- INSERT or MERGE stock
consume_stock.sql            -- Deduct stock on recipe completion

get_plan_by_id.sql
create_plan.sql
list_plans.sql

get_shopping_list.sql
list_shopping_list_items.sql
```

---

## 3.5 Migrations Naming

Use the `goose` convention with incrementing numeric prefixes:

```
migrations/
├── 001_create_recipes_table.sql
├── 002_create_ingredients_table.sql
├── 003_create_pantry_stock_table.sql
├── 004_create_meal_plans.sql
├── 005_add_macros_to_recipes.sql
├── 006_create_shopping_lists.sql
└── README.md                       # Description of migration strategy
```

- **001–099:** Table creation and column additions.
- **100+:** Schema modifications for existing tables.
- **Always additive:** Never drop a column and add it back. Never modify a column type without a migration plan.
- **Never overwrite:** Each migration is immutable once applied.

---

## 3.6 NULL vs. NOT NULL Defaults

```sql
-- GOOD — prefer NOT NULL with sensible defaults
title         VARCHAR(255) NOT NULL DEFAULT '',  -- never null; empty string if not set
region        VARCHAR(100) NOT NULL DEFAULT '',  -- '' means "unspecified"
macros        JSON                   NULL,       -- NULL means "not set yet"
deleted_at    DATETIME(3)  NULL,                -- NULL means "active"

-- BAD — NULL for fields that should always have a value
title         VARCHAR(255) NULL,                 -- Why nullable? Default exists.
quantity      INT NULL,                          -- Should default to 0 for additive types.
```

---

## 3.7 Transaction Scope Rules

```sql
-- GOOD — short, clear transaction scopes
START TRANSACTION;
    UPDATE pantry_stock SET amount = amount - 200 WHERE ingredient_id = ? AND location = 'fridge' AND amount >= 200;
    INSERT INTO audit_log (action, resource, resource_id, actor) VALUES ('UPDATE', 'pantry_stock', ?, 'user');
COMMIT;

-- BAD — long transactions holding locks for many operations
START TRANSACTION;
    -- 20 database operations spanning multiple tables...
    -- Some operations depend on API calls to external services
    -- Some operations involve user interaction via network
    -- Locks held for 30+ seconds
COMMIT;
```

---

## 3.8 MariaDB-Specific Notes

```sql
-- GOOD — use DATETIME(3) for sub-second precision (matches Go time.Time)
created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),

-- GOOD — use utf8mb4 for emoji/unicode support
DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci

-- GOOD — use JSON type for arrays/objects (flavor_profiles, macros)
-- MariaDB 10.2+ supports JSON functions: JSON_EXTRACT, JSON_SET, etc.
flavor_profiles JSON NOT NULL DEFAULT '[]',

-- GOOD — avoid ENUM type for values that may change
-- ❌ flavor ENUM('spicy', 'savory', 'sweet')  -- adding "umami" requires ALTER TABLE
-- ✅ Use a lookup table instead:
CREATE TABLE flavor_profiles (
    id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    name VARCHAR(50) NOT NULL UNIQUE
);
```

---

# 4. Project-Wide Standards

---

## 4.1 File & Directory Structure

This is the **expected default project tree** once code exists. All paths are relative to repo root:

```
mise-en-place/
├── AGENTS.md                      # Project workflow & agent instructions
├── README.md                      # Design doc, source of truth for requirements
├── .gitignore                     # Git ignore patterns
├── .agent-log/                    # Agent activity log (rollup, never overwrite)
│   └── README.md                  # Log entry format specification
├── docs/                          # Project documentation
│   ├── coding-standards.md        # ← This file
│   └── ...                        # Other docs
├── design_docs/                   # Design specifications (design-phase reference)
│   ├── architecture.md
│   ├── api.md
│   ├── tech-stack.md
│   ├── recipes.md
│   ├── fridge.md
│   ├── planning.md
│   ├── shopping-list.md
│   ├── nutrition.md
│   ├── food-freezer.md
│   └── ai-integration.md
├── cmd/
│   └── mise-en-place/
│       └── main.go                # Single entry point
├── internal/
│   ├── api/                       # HTTP layer handlers
│   │   ├── recipes/
│   │   │   └── handler.go
│   │   ├── stock/
│   │   │   └── handler.go
│   │   ├── plans/
│   │   │   └── handler.go
│   │   ├── shopping/
│   │   │   └── handler.go
│   │   ├── nutrition/
│   │   │   └── handler.go
│   │   ├── middleware/
│   │   │   ├── auth.go
│   │   │   ├── cors.go
│   │   │   ├── recovery.go
│   │   │   └── logger.go
│   │   └── router.go              # Chi router setup + route registration
│   ├── domain/                    # Pure business logic
│   │   ├── coverage.go            # Coverage math engine
│   │   ├── cut_set.go             # Minimum cut-set solver
│   │   ├── unit_convert.go        # Unit converter
│   │   └── macros.go              # Macro calculator
│   ├── db/
│   │   ├── migrations/            # Goose migration files
│   │   │   ├── 001_create_recipes_table.sql
│   │   │   └── ...
│   │   ├── sqlc/
│   │   │   ├── queries/           # sqlc query .sql files
│   │   │   │   ├── recipe.sql
│   │   │   │   ├── stock.sql
│   │   │   │   ├── plan.sql
│   │   │   │   └── shopping.sql
│   │   │   └── sqlc.yaml          # sqlc configuration
│   │   ├── models_gen.go          # sqlc generated types
│   │   └── queries_gen.go         # sqlc generated query functions
│   ├── config/
│   │   └── config.go              # LoadConfig()
│   └── audit/
│       └── audit.go               # Audit log writing
├── pkg/
│   └── unitconvert/               # Shared conversion utilities (cross-package, public API)
│       └── converter.go
├── frontend/                      # SvelteKit application
│   ├── package.json
│   ├── svelte.config.js
│   ├── vite.config.ts
│   ├── tsconfig.json
│   ├── tailwind.config.ts
│   ├── src/
│   │   ├── app.html               # Root HTML template
│   │   ├── app.d.ts               # TypeScript type declarations
│   │   ├── lib/
│   │   │   ├── api/               # API client
│   │   │   ├── stores/            # Module-level stores
│   │   │   ├── ui/                # Shared UI components
│   │   │   └── util/              # Utility functions
│   │   ├── routes/                # SvelteKit routes
│   │   │   ├── +layout.svelte
│   │   │   ├── +page.svelte
│   │   │   ├── recipes/
│   │   │   ├── fridge/
│   │   │   ├── freezer/
│   │   │   ├── planning/
│   │   │   ├── shopping/
│   │   │   └── nutrition/
│   │   └── types/                 # TypeScript type definitions
│   │       ├── index.ts
│   │       ├── recipe.ts
│   │       └── stock.ts
│   └── static/                    # Static assets served by Vite
│       └── favicon.svg
├── Makefile                       # Build/test/lint aliases
└── deploy/
    └── mise-en-place.service      # systemd service file template
```

---

## 4.2 Naming Conventions Across Layers

Consistent naming across Go, SQL, and TypeScript:

| Entity | Go Type | SQL Table | TypeScript Interface |
|--------|---------|-----------|---------------------|
| Recipe | `Recipe` | `recipes` | `Recipe` |
| Ingredient | `Ingredient` | `ingredients` | `Ingredient` |
| Pantry Stock | `StockRow` | `pantry_stock` | `StockRow` |
| Meal Plan | `MealPlan` | `meal_plans` | `MealPlan` |
| Meal Plan Item | `MealPlanItem` | `meal_plan_items` | `MealPlanItem` |
| Shopping List | `ShoppingList` | `shopping_lists` | `ShoppingList` |
| Shopping List Item | `ShoppingListItem` | `shopping_list_items` | `ShoppingListItem` |
| Audit Log | `AuditEntry` | `audit_log` | `AuditEntry` |
| Food Log | `FoodLogEntry` | `food_logs` | `FoodLogEntry` |
| Frozen Item | `FrozenItem` | `frozen_items` | `FrozenItem` |

**Field naming consistency (Go ↔ SQL ↔ TypeScript JSON):**

```text
Go struct field → SQL column name → JSON serialization
─────────────────────────────────────────────────────────
Title           → title           → "title"         (JSON: raw, snake_case)
ShortDesc       → short_desc      → "shortDescription" (JSON: camelCase via field tag)
BaseServingCount→ base_serving_count → "baseServingCount" (JSON: camelCase)
FlavorProfiles  → flavor_profiles  → "flavorProfiles" (JSON: camelCase)
CreatedAt       → created_at      → "createdAt"   (JSON: camelCase)
```

**JSON serialization rule:** Use `json:"fieldName"` struct tags to control JSON keys. Use `snake_case` for SQL column names, `camelCase` for JSON API keys, and `PascalCase` (default) for Go struct fields.

```go
// GOOD — struct tags route the naming
type Recipe struct {
    ID              int            `db:"id" json:"id"`
    Title           string         `db:"title" json:"title"`
    ShortDesc       string         `db:"short_desc" json:"shortDescription"`
    Region          string         `db:"region" json:"region"`
    FlavorProfiles  []string       `db:"flavor_profiles" json:"flavorProfiles"`
    BaseServingCount int           `db:"base_serving_count" json:"baseServingCount"`
    MacrosPerPortion *MacroSet      `db:"macros_per_portion" json:"macrosPerPortion,omitempty"`
   CreatedAt        time.Time      `db:"created_at" json:"createdAt"`
    UpdatedAt        time.Time      `db:"updated_at" json:"updatedAt"`
}

// GOOD — omit empty optional fields in JSON output
type RecipeCreatePayload struct {
    Title           string   `db:"title" json:"title"`
    ShortDesc       string   `db:"short_desc" json:"shortDescription,omitempty"`
    Region          string   `db:"region" json:"region,omitempty"`
    FlavorProfiles  []string `db:"flavor_profiles" json:"flavorProfiles,omitempty"`
    BaseServingCount int     `db:"base_serving_count" json:"baseServingCount"`
    MacrosPerPortion *MacroSet `db:"macros_per_portion" json:"macrosPerPortion,omitempty"`
}
```

---

## 4.3 API Design

### 4.3.1 REST Resource Naming

```text
Rule: Resources are plural nouns; sub-resources are nested via path segments.

├── GET    /api/recipes              — list
├── GET    /api/recipes/:id          — get single
├── POST   /api/recipes              — create
├── PUT    /api/recipes/:id          — update (partial)
├── DELETE /api/recipes/:id          — delete
├── GET    /api/recipes/:id/ingredients  — sub-resource
│                                   GET /api/recipes/:id/coverage
├── GET    /api/stock                — list stock
├── POST   /api/stock                — add stock
├── GET    /api/plans                — list plans
├── GET    /api/plans/:id            — get plan
├── POST   /api/plans                — create plan
├── PUT    /api/plans/:id            — update plan
├── GET    /api/plans/:id/coverage   — computed coverage data
├── GET    /api/shoppinglists                — list
├── POST   /api/shoppinglists/:id/complete   — complete list action
├── GET    /api/nutrition/logs               — list food logs
├── GET    /api/nutrition/goals              — get goals
└── PUT    /api/nutrition/goals              — update goals
```

### 4.3.2 HTTP Method Mapping

| Operation | Method | Status on Success | Status on Failure |
|-----------|--------|-------------------|-------------------|
| List (read many) | GET | 200 | 400 (bad query), 500 |
| Get (read one) | GET | 200 | 404, 500 |
| Create | POST | 201 | 400 (malformed), 422 (validation), 409 (conflict) |
| Update | PUT | 200 | 404 (not found), 422 (validation) |
| Delete | DELETE | 200 | 404 (not found) |
| Action (complete) | POST | 200 | 400 (invalid state), 404 |

---

## 4.4 JSON Serialization Conventions

### 4.4.1 omitempty Usage

```go
// GOOD — use omitempty for optional fields that may not be set
type Recipe struct {
    ID             int       `json:"id"`
    Title          string    `json:"title"`
    Region         string    `json:"region,omitempty"`        // empty string means "unspecified"
    FlavorProfiles []string  `json:"flavorProfiles,omitempty"`  // nil/empty means "no profiles"
    Macros         *MacroSet `json:"macrosPerPortion,omitempty"` // nil means not set
}

// BAD — never use omitempty for required fields
type Recipe struct {
    Title   string `json:"title,omitempty"`  // ❌ title is always required
    BaseSv  int    `json:"baseServingCount,omitempty"`  // ❌ always required
}

// Edge case: when omitempty hides meaningful zero
type StockInput struct {
    Amount float64 `json:"amount,omitempty"` // ❌ 0 is a valid amount for "consume all"
}
```

### 4.4.2 snake_case vs. camelCase

```text
Rule:
- SQL columns: snake_case (Go standard, matches DB)
- Go struct fields: PascalCase (Go exported naming)
- API JSON keys: camelCase (matches existing API design, TypeScript convention)
- Response payloads: camelCase in JSON
```

---

## 4.5 Authentication / Session Patterns

```text
Rule:
- UI endpoints: LAN trust (no auth). No sessions, no cookies needed for v1.
- API endpoints: Bearer token in Authorization header. Token is configured at deploy time via MISE_API_TOKEN env var.
- Token never stored in the database (v1); stored as env var or config file.
- Always log the actor type ("api" or "user") in audit log entries, never the token value.
```

```go
// GOOD — auth middleware for API endpoints
func apiAuth(next http.Handler) http.Handler {
    return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
        authHeader := r.Header.Get("Authorization")
        if authHeader == "" {
            writeAuthError(w, "API token required")
            return
        }

        parts := strings.SplitN(authHeader, " ", 2)
        if len(parts) != 2 || parts[0] != "Bearer" {
            writeAuthError(w, "Invalid authorization header format")
            return
        }

        token := parts[1]
        if token != cfg.APIToken {
            writeAuthError(w, "Invalid API token")
            return
        }

        // Token is valid — pass request through
        next.ServeHTTP(w, r)
    })
}

// Bad — comparing tokens with == instead of constant-time comparison
// GOOD — use subtle.ConstantTimeCompare to prevent timing attacks
if subtle.ConstantTimeCompare(token, cfg.APIToken) != 1 {
    writeAuthError(w, "Invalid API token")
    return
}
```

---

## 4.6 Audit Trail Implementation

```go
// GOOD — audit entry written immediately after state mutation
func (s *StockService) AddStock(ctx context.Context, req AddStockRequest) error {
    // Perform mutation
    stock, err := s.repo.AddStock(ctx, req)
    if err != nil {
        return err
    }

    // Write audit entry in the SAME transaction
    // Actor = "user" for UI mutations, "api" for API mutations
    entry := AuditEntry{
        Actor:      "user",        // set from request context / middleware
        Action:     "CREATE",
        Resource:   "PantryStock",
        ResourceID: stock.ID,
    }
    if err := s.auditWriter.Write(ctx, entry); err != nil {
        // Log but don't fail the original operation (audit is secondary concern)
        logger.Warn("audit log write failed", zap.Error(err))
    }

    return nil
}

// Audit log entries are NEVER modified or deleted
// UI shows them in a "History" view — append-only by definition
```

---

## 4.7 Input Validation

```text
Rule: Server-side validation is MANDATORY for all API endpoints.
Client-side validation is NICE-TO-HAVE (better UX only).

1. All POST/PUT requests MUST validate the request body on the server.
2. Validation returns 422 Unprocessable Entity with field-level errors.
3. Validation errors include field name, error code, and human message.
4. Backend validation MUST reject anything the frontend doesn't validate —
   the frontend can always be bypassed.
```

```go
// GOOD — server-side validation in handler
func (h *RecipeHandler) Create(w http.ResponseWriter, r *http.Request) {
    var body RecipeCreatePayload
    if err := readJSON(w, r, &body); err != nil {
        writeJSONError(w, http.StatusBadRequest, "Invalid JSON body")
        return
    }

    errs := ValidateRecipeCreate(body)
    if len(errs) > 0 {
        writeValidationErrors(w, errs)
        return
    }

    recipe, err := h.service.Create(r.Context(), body)
    // ...
}

// BAD — trusting frontend validation alone
// if !validateClientSide(body) { showToast("error") }  // Only frontend validation!
// h.service.Create(r.Context(), body)  // Server accepts anything
```

---

## 4.8 Error Response Format

All error responses follow this **consistent JSON shape**:

```json
// Standard error (4xx, 5xx)
{
  "error": {
    "code": "NOT_FOUND",
    "message": "Recipe not found"
  }
}

// Validation error (422)
{
  "error": {
    "code": "VALIDATION_ERROR",
    "errors": [
      { "field": "title", "message": "Title is required" },
      { "field": "baseServingCount", "message": "Must be at least 1" }
    ]
  }
}
```

```go
// GOOD — canonical error response writer
func writeError(w http.ResponseWriter, code string, message string, status int) {
    writeJSON(w, status, map[string]any{
        "error": map[string]string{
            "code":    code,
            "message": message,
        },
    })
}

func writeValidationErrors(w http.ResponseWriter, errs ValidationErrors) {
    writeJSON(w, http.StatusUnprocessableEntity, map[string]any{
        "error": map[string]any{
            "code":   "VALIDATION_ERROR",
            "errors": errs,
        },
    })
}
```

---

## 4.9 Documentation Standards

### 4.9.1 Go Comments (Godoc)

```go
// Every exported type, function, and method MUST have a godoc comment.

// GOOD — explains purpose, params, return values, errors
// FormatDuration returns a human-readable string representation of d.
// Supported units: years, months, days, hours, minutes, seconds.
// If d is zero, returns "0s". If d < 0, the sign is preserved.
func FormatDuration(d time.Duration) string {
    // ...
}

// BAD — comment that just restates the signature
// FormatDuration formats duration
func FormatDuration(d time.Duration) string {
    // ...
}
```

### 4.9.2 SQL Comments

```sql
-- GOOD — inline comments for complex expressions
-- Calculate coverage: total required minus on-hand stock
SELECT
    d.ingredient_id,
    d.total_required,
    COALESCE(s.available, 0) AS available,
    d.total_required - COALESCE(s.available, 0) AS deficit
FROM recipe_demand d
LEFT JOIN stock_available s ON s.ingredient_id = d.ingredient_id
-- Only return items where demand exceeds stock
WHERE d.total_required > COALESCE(s.available, 0);

-- BAD — no documentation on WHY a complex query or migration exists
```

---

# 5. Review Checklist

Use this checklist on every commit. The Reviewer evaluates each criterion and marks it as **Pass**, **Flag**, or **Block**. The dual-criteria policy (readability + efficiency) applies to all items.

---

## 5.1 Readability Criteria

| # | Check | Pass | Flag | Block |
|---|-------|------|------|-------|
| R1 | Is every exported Go item documented with a godoc comment? | ☐ | — | ☐ |
| R2 | Are variable/function names descriptive and idiomatic? | ☐ | — | ☐ |
| R3 | Are acronyms/initialisms consistent (URL not Url, userID not userId)? | ☐ | — | ☐ |
| R4 | Is the file structure consistent with the expected tree (§4.1)? | ☐ | — | ☐ |
| R5 | Do Go comments explain *what* and *why*, not just restate the signature? | ☐ | — | ☐ |
| R6 | Is the SQL formatted consistently (keywords uppercase, aliases descriptive)? | ☐ | — | ☐ |
| R7 | Are TypeScript types explicit and not using `any`? | ☐ | — | ☐ |
| R8 | Component files are under 150 lines? | ☐ | — | ☐ |
| R9 | Is the code easy to follow without tracing through 5+ files? | ☐ | — | ☐ |
| R10 | Are error messages helpful and specific (not just "error")? | ☐ | — | ☐ |

---

## 5.2 Efficiency Criteria

| # | Check | Pass | Flag | Block |
|---|-------|------|------|-------|
| E1 | No unnecessary memory allocations (check `make`, `append` pre-allocation)? | ☐ | — | ☐ |
| E2 | No unbounded goroutines without context cancellation? | ☐ | — | ☐ |
| E3 | Database queries select only needed columns (no `SELECT *`)? | ☐ | — | ☐ |
| E4 | No unnecessary string formatting via `fmt.Sprintf` (use `strconv`)? | ☐ | — | ☐ |
| E5 | No unindexed foreign keys or missing composite indexes for common queries? | ☐ | — | ☐ |
| E6 | No N+1 queries in a single request handler? | ☐ | — | ☐ |
| E7 | Svelte `$derived` / `$state` used correctly (no redundant re-renders)? | ☐ | — | ☐ |
| E8 | Large structs use value receivers only when copy-cheap? | ☐ | — | ☐ |
| E9 | No secret/token leakage in logs? | ☐ | — | ☐ |
| E10 | Transaction scopes are short (<5 operations, no external calls)? | ☐ | — | ☐ |

---

## 5.3 Review Decision Rules

| Scenario | Action |
|----------|--------|
| Readability **and** Efficiency both pass | **Approve** |
| Readability passes, Efficiency flags | **Flag** — proceed but note the concern |
| Readability flags, Efficiency passes | **Flag** — proceed but note the concern |
| **Both** Readability and Efficiency fail | **Block** — Developer must revise or push off the feature |
| One fails **and** the fix would break existing behavior | **Flag** with explicit reasoning; ask user for direction |

---

*End of Coding Standards.*

*Last updated: 2026-12-17. This document is design-phase reference and will be refined as P2 implementation begins.*
