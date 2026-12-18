# AI Integration — Detailed Design

> **Scope:** AI server interaction model, read/write patterns, concurrency/safety, example workflows, error handling.

---

## 1. Interaction Model

```
┌──────────────┐                    ┌──────────────────┐
│   User's AI  │  HTTP (Bearer    │   Mise En Place   │
│   Server     │◄────────────────►│   App Server      │
│              │  Token Auth)      │   /api/*          │
└──────────────┘                    └──────────────────┘
```

- **Direction:** Bidirectional (AI can read AND write).
- **Network:** LAN-only (both servers are on the same local network).
- **Auth:** Bearer token, configured at app install/deploy time. No mutual auth (the AI server just needs the token).
- **Dependency:** The AI server is an **optional peer** — the app runs fine without it. The app does not need to know about the AI server.

---

## 2. AI Read Patterns

**What the AI can read (and typical runtime use cases):**

| Endpoint | Typical AI use |
|---|---|
| `GET /api/stock` | "What do I have on hand right now?" — for recipe planning suggestions. |
| `GET /api/stock?location=freezer` | "What's in the freezer?" — to suggest frozen meal consumption. |
| `GET /api/recipes` | "Show me all recipes I've saved." — for catalog browsing or filtering. |
| `GET /api/recipes/:id` | "Get full details for recipe #42." — to understand ingredients/steps. |
| `GET /api/plans/:id` | "Get active plan with coverage." — to check plan status before making suggestions. |
| `GET /api/shoppinglists/:id` | "What's the active shopping list?" — to see what the user needs to buy. |

**AI read timing:** The AI can read at any time. Reads are idempotent and non-mutating. No concurrency issues with reads.

---

## 3. AI Write Patterns

**What the AI can modify (and typical runtime use cases):**

| Endpoint | Typical AI use |
|---|---|
| `POST /api/recipes` | "Add that Italian lasagna recipe I just discovered." |
| `PUT /api/recipes/:id` | "Update the recipe with better macros." |
| `POST /api/stock` | "You're out of garlic — add a bulb to the fridge." |
| `DELETE /api/recipes/:id` | "Remove that recipe I no longer use." |

**AI write timing (runtime):** The AI can write whenever called (via the user's LLM agent or a scheduled AI task).

**AI write validations (same as manual write validations):**
- Required fields present.
- Referenced IDs (ingredient, recipe) exist.
- Numeric values are valid (≥ 0).
- `macrosPerPortion` fields are non-negative.
- Unit validity for ingredient's `unitClass`.

**If validation fails:** Return 422 with field-level error messages, as specified in [api.md](api.md).

---

## 4. Concurrency and Safety

### 4.1 AI writes vs. user writes

**Scenario:** The AI modifies a recipe while the user is viewing/editing it.

**Strategy: last-write-wins** (not conflict resolution).

```
User opens recipe #42 at 10:00 AM.
AI modifies same recipe at 10:05 AM.
User clicks "Save" at 10:06 AM.
```

In this case:
1. The user's save overwrites the AI's edit (user is authoritative).
2. The audit log records the AI's edit at 10:05.
3. The user sees the result of their save.

**For AI writes:** The AI can detect the latest state before writing (by reading first, then writing based on that read). If the AI writes something stale, it is overwritten by any subsequent user or AI write.

### 4.2 Audit log as source of truth

The audit log is **always** append-only and never overwritten. It provides a complete history of who/what changed what and when — even if the application data was overwritten (last-write-wins), the audit log shows the full timeline.

### 4.3 No concurrent plan modifications

The README's D1 design (single active plan) limits concurrency. Only one plan can be active at a time. If the AI tries to create a new plan while another plan is in `in_progress`, it should either:
- Replace the existing plan (if the user explicitly instructed the AI to "start a new plan").
- Or wait for the user to finish the current cycle.
- Or simply fail with 409 Conflict if a plan is already in `in_progress`.

---

## 5. Example AI Workflows (User Stories)

### 5.1 "What can I make?"

**User says:** "I have 3 lbs of beef, 2 heads of lettuce, tomato, and onion. What can I make this week?"

**AI workflow:**
1. `GET /api/stock` → get current stock.
2. `GET /api/recipes?search=beef` → get all beef recipes.
3. For each recipe, get `GET /api/recipes/:id` and check whether the recipe's ingredients are all covered by stock.
4. Return: "The following beef recipes are fully coverable with your current stock: Lasagna, Beef Stew. Recommendation: Lasagna uses the most beef."

### 5.2 "Build a shopping list."

**User says:** "Draft a shopping list for the Asian stir-fry plan."

**AI workflow:**
1. `GET /api/plans?all=1` → find the active plan named "Asian stir-fry".
2. `GET /api/plans/:id` → get full plan with coverage data.
3. `GET /api/shoppinglists/:id` → if the plan already has a shopping list, return it.
4. If no shopping list exists, the AI can call `POST /api/plans/:id` or directly build the ShoppingList. (Or the AI simply reads the coverage panel data and presents it as a shopping list.)

### 5.3 "You're running low on garlic."

**User says:** "You're running low on garlic. What should I do?"

**AI workflow:**
1. `GET /api/stock?location=fridge` → get current fridge stock.
2. `GET /api/plans/:active` → get the active plan's demand.
3. Compute: "Garlic: you have 1 clove, but your plan needs 3 cloves. You're short by 2 cloves."
4. Suggestion: "Add a bulb of garlic to your next shopping trip, or reduce the stir-fry portion."
5. If the user replies "add a bulb of garlic", the AI calls `POST /api/stock` with the garlic amount.

---

## 6. Error Handling for the AI

### 6.1 Response codes and meaning

| Status | Meaning |
|---|---|
| 200, 201 | Success |
| 400 | Malformed request. AI should log the error and retry with a different request if possible. |
| 401 | Unauthorized (wrong/missing token). AI should NOT retry (it's a configuration error). |
| 404 | Resource not found. AI should handle gracefully (e.g., if a recipe was deleted, try another). |
| 422 | Validation error. AI should fix the request based on error messages and retry. |
| 409 | Conflict (e.g., concurrent modification). AI can retry after a delay (but last-write-wins means no correctness issue). |
| 500 | Server error. AI should wait (1–5 seconds exponential backoff) and retry. |

### 6.2 Retry policy

- **Retry on 429 (rate limiting) only.** The app itself does not implement rate-limiting (single-user, low traffic), but it may be worth adding in future.
- **Retry on 5xx only** — backoff: 1s, 2s, 4s (max 3 retries).
- **Retry on 4xx ONLY if the error is self-correctable** (e.g., 422 with a fixable validation error).

### 6.3 Graceful degradation

If the AI cannot reach the app's API (server is down):
- The AI should report the error to the user: "I couldn't check your pantry right now. The server may be offline."
- The user's pantry data is still intact on the server.

---

## 7. User Preferences and AI Learning

Over time, the AI can learn user preferences by reading and writing `UserPreferences` via the API:

- `PUT /api/nutrition/ingredient-presets` — the AI can update preferred types based on user behavior (e.g., if the user keeps overriding substitutions, the AI learns the user's true preference).
- `PUT /api/nutrition/goals` — the AI can suggest new macro goals based on consumption patterns (read from `GET /api/nutrition/weekly-summary`).

These are future enhancements (post-P3), but the API endpoints are designed to support them.

---

## 8. Cross-Document References

- API endpoints: [api.md](api.md)
- Recipes: [recipes.md](recipes.md)
- Stock: [fridge.md](fridge.md)
- Plans: [planning.md](planning.md)
- Nutrition: [nutrition.md](nutrition.md)
- Entity schema (data model): [README §6](../README.md#6-data-model-sketch)
