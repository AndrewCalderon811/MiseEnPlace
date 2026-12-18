# API Surface — Detailed Design

> **Scope:** Complete API surface for the app — endpoints, auth, data shapes, error handling, and audit trail. All endpoints live under `/api/`.

---

## 1. Base and Auth

**Base path:** `/api/`

**Authentication:** Bearer token via `Authorization: Bearer <token>` header.

- Token is configured in server config (env var or file).
- **No auth (LAN trust)** applies to the **web UI** (HTML/CSS/JS served by the app).
- **Bearer token auth** applies to **all `/api/*` endpoints**.
- Missing/invalid token → `401 Unauthorized` with JSON body: `{"code": "AUTH_REQUIRED", "message": "API token required"}`.

---

## 2. Endpoint Specification

### 2.1 Recipes

#### `GET /api/recipes`

List recipes (supports filters).

```
Query params:
  search=string      — substring match on title, shortDescription
  region=string      — substring match on region
  flavor=string      — exact match on a flavor profile tag
  limit=int          — max results (default: all)
  offset=int         — pagination offset

Response 200: {
  total: int,
  items: [
    {
      id: string,
      title: string,
      shortDescription: string,
      region: string,
      flavorProfiles: string[],
      baseServingCount: int,
      macrosPerPortion: { calories: int, protein: int, carbs: int, fat: int } | null
    },
    ...
  ]
}
```

#### `GET /api/recipes/:id`

Get one recipe by ID.

```
Response 200: {
  id, title, shortDescription, region, flavorProfiles,
  baseServingCount, macrosPerPortion | null,
  ingredients: [{ ingredientId, amount, unit, substituteOptions: [{ ingredientId }] }],
  steps: string[]
}
Response 404: { code: "NOT_FOUND", message: "Recipe not found" }
```

#### `POST /api/recipes`

Create a new recipe.

```
Request: {
  title: string,
  shortDescription: string,
  region?: string,
  flavorProfiles?: string[],
  baseServingCount: int,
  macrosPerPortion?: { calories: int, protein: int, carbs: int, fat: int },
  ingredients: [{ ingredientId: string, amount: number, unit: string }],
  steps?: string[]
}

Response 201: { id: string, ... (full recipe object) }
Response 422: { code: "VALIDATION_ERROR", errors: [{ field: string, message: string }] }
```

#### `PUT /api/recipes/:id`

Update a recipe (partial update — omit fields you don't want to change).

```
Request: { ... partial fields ... }

Response 200: { ... updated full recipe ... }
```

#### `DELETE /api/recipes/:id`

```
Response 200: { code: "DELETED", id: string }
```

---

### 2.2 Stock (Ingredients + PantryStock)

#### `GET /api/stock`

List all pantry stock.

```
Query params:
  location=fridge|freezer (optional — default: all locations)

Response 200: [
  { id, ingredient: { id, canonicalName }, amount, unit, location, createdAt, updatedAt },
  ...
]
```

#### `POST /api/stock`

Add stock (or merge per D2 if an existing row matches).

```
Request: {
  ingredientId: string,
  amount: number,
  unit: string,       // display unit — converted to canonical on save
  location: "fridge" | "freezer"
}

Response 200: { ... merged or new PantryStock object ... }
```

#### `DELETE /api/stock/:id`

```
Response 200: { code: "DELETED", id: string }
```

---

### 2.3 Plans (MealPlan)

#### `GET /api/plans`

List plans (supports status filter).

```
Query params:
  status=draft|list_built|shopping|in_progress|complete|abandoned
  all=1  — return all plans regardless of status (default: only active plans

Response 200: [ { id, name, status, createdAt, updatedAt, items: [ ... ] }, ... ]
```

#### `GET /api/plans/:id`

Get one plan with full computed demand/coverage.

```
Response 200: {
  id, name, status, createdAt, updatedAt,
  items: [
    {
      id, recipeId, recipeName,
      requestedPortions, baseServingCount,
      scaledRequirements: [ ... ]  // per-ingredient scaled demand
    },
    ...
  ],
  coverage: {
    status: "covered" | "partial" | "empty",
    ingredients: [ ... ],   // coverage panel data
    deficit: [ ... ],       // ingredients with deficit > 0
  }
}
```

#### `POST /api/plans`

Create a plan with items.

```
Request: {
  name?: string,
  items: [{ recipeId, requestedPortions }]
}

Response 201: { ... plan object with items and coverage ... }
```

#### `PUT /api/plans/:id`

Update plan (add/remove items, change portions).

```
Request: {
  name?: string,
  items?: [ { id?, recipeId, requestedPortions } ],  // full list of items to replace
  // or partial:
  addItem?: { recipeId, requestedPortions },
  removeItem?: string,   // id of MealPlanItem to remove
  updateItem?: { id, requestedPortions }
}

Response 200: { ... updated plan ... }
```

---

### 2.4 Shopping Lists

#### `GET /api/shoppinglists`

List shopping lists (currently at most 1 active).

```
Response 200: [ { id, mealPlanId, status, items: [ ... ] }, ... ]
```

#### `GET /api/shoppinglists/:id`

Full list including items with full ingredient details.

```
Response 200: {
  id, mealPlanId, status, createdAt, completedAt | null,
  items: [
    {
      id, ingredientId, ingredientName, requiredAmount, unit,
      sourceRecipeIds: [], checked, notes, cutReason
    },
    ...
  ]
}
```

#### `POST /api/shoppinglists/:id/complete`

Mark list complete (triggers stock add per D4).

```
Request: {}  (empty body, or omitted)

Response 200: { status: "completed", stockAdded: int, planStatus: "in_progress" }
```

---

### 2.5 Nutrition

#### `GET /api/nutrition/logs`

List daily food logs.

```
Query params:
  startDate=YYYY-MM-DD   — inclusive
  endDate=YYYY-MM-DD     — inclusive
  recipeId=string        — optional: filter by recipe

Response 200: [
  {
    id, mealPlanItemId | null, recipeId | null,
    consumptionDate, portions,
    macrosConsumed: { calories, protein, carbs, fat },
    notes,
    recipeName?: string
  },
  ...
]
```

#### `GET /api/nutrition/weekly-summary`

Get aggregated daily totals + averages + goal compliance.

```
Query params:
  startDate=YYYY-MM-DD  — start of week
  endDate=YYYY-MM-DD    — end of week

Response 200: {
  startDate, endDate,
  days: [
    {
      date,
      total: { calories, protein, carbs, fat },
      meals: int,         // count of FoodLog entries
      goalsMet: bool      // all macros ≥ daily_goal
    },
    ...
  ],
  averages: {
    dailyCalories, dailyProtein, dailyCarbs, dailyFat
  },
  goalsMetCount: int,       // how many days had all goals met
  totalMeals: int,
  weeklyStdDev: int         // std dev of daily total calories
}
```

#### `POST /api/nutrition/logs`

Log a meal eaten.

```
Request: {
  mealPlanItemId?: string,      // optional — if tied to a planned meal
  recipeId?: string,            // optional — null for quick-add arbitrary meals
  consumptionDate: YYYY-MM-DD,
  portions: number,
  notes?: string
}

Response 201: {
  id, mealPlanItemId, recipeId, consumptionDate,
  portions,
  macrosConsumed: { calories, protein, carbs, fat },
  notes
}
```

#### `GET /api/nutrition/goals`

```
Response 200: {
  daily: {
    calories: int,
    protein: int,
    carbs: int,
    fat: int
  }
}
```

#### `PUT /api/nutrition/goals`

Update macro goals.

```
Request: {
  daily: {
    calories?: int,
    protein?: int,
    carbs?: int,
    fat?: int
  }
}

Response 200: { code: "UPDATED", goals: { ... } }
```

---

### 2.6 Ingredient Presets (UserPreferences)

#### `GET /api/nutrition/ingredient-presets`

Alias for `UserPreferences.preferredType` — get preferred types and other prefs.

```
Response 200: {
  preferredType: { ingredientId: string (preferred type id?), ... },
  daily_macro_goal: { calories, protein, carbs, fat }
}
```

#### `PUT /api/nutrition/ingredient-presets`

Update preferences.

```
Request: {
  preferredType?: { ingredientId: string } | null,
  daily_macro_goal?: { calories, protein, carbs, fat } | null
}

Response 200: { ... updated UserPreferences ... }
```

---

## 3. Audit Trail Design

All mutations to `Recipe`, `PantryStock`, `MealPlan`, `MealPlanItem`, `ShoppingList`, and `ShoppingListItem` made via the API are logged.

### 3.1 AuditLog Schema

```
{
  id: string,
  timestamp: datetime,
  actor: string,        // "api", "user" (from UI), or name of AI service
  action: string,       // "CREATE", "UPDATE", "DELETE"
  resource: string,     // "Recipe", "PantryStock", etc.
  resourceId: string    // ID of the affected entity
  diff?: object,        // optional pre/post diff (for UPDATE)
}
```

### 3.2 When entries are created

| Actor | When |
|---|---|
| `"user"` | All mutations from the web UI (browser HTTP). |
| `"api"` (or a named AI service) | All mutations from `/api/*` endpoints. |

**Note:** The audit trail is **append-only** — audit entries are never modified or deleted.

**Storage:** Audit entries are stored in a dedicated table/collection (e.g., `AuditLog`). They are queried separately from application data.

### 3.3 Display in UI

Audit entries are visible in the **Planning tab** (or a future "History" view). They show:
- Timestamp
- Actor
- Action (what changed)
- Resource (which entity)
- Brief description (e.g., "API: created 'Chicken stir fry'.")

---

## 4. Response Format

All API responses are JSON:

```json
{
  "code": "string (optional, present on errors)",
  "message": "string (optional, human-readable error message)",
  "field": "string (optional, the field that caused the error)",
  "... data ...": "..."
}
```

### HTTP Status Codes

| Code | Meaning |
|---|---|
| 200 | Success |
| 201 | Created |
| 400 | Bad request (malformed JSON) |
| 401 | Unauthorized (bad/missing token) |
| 403 | Forbidden (token valid, but not allowed) |
| 404 | Not found |
| 422 | Validation error (specific field errors) |
| 500 | Internal server error |

---

## 5. Cross-Document References

- Recipes entity: [recipes.md](recipes.md)
- Stock: [fridge.md](fridge.md)
- Plans/cut-set: [planning.md](planning.md)
- Shopping lists: [shopping-list.md](shopping-list.md)
- Nutrition: [nutrition.md](nutrition.md)
- AI integration: [ai-integration.md](ai-integration.md)
- Entity schema (data model): [README §6](../README.md#6-data-model-sketch)
