# Recipes Tab — Detailed Design

> **Scope:** Recipe entity, UI flows, AI write surface, flavor profiles, and macro capture behavior.

---

## 1. Recipe Entity — Field Specification

| Field | Type | Required | Notes |
|---|---|---|---|
| `id` | string (UUID / auto-increment) | Yes | Immutable once created. |
| `title` | string | Yes | Human-readable recipe name. Indexed for search. |
| `shortDescription` | string | Yes | 1–2 lines. Shown in the recipe list view. |
| `region` | string | No | Where the recipe is from (e.g., "Thai", "Southern US"). Freeform text — see §4.2 options. |
| `flavorProfiles` | string array | No | Tags like `["spicy", "umami", "herby", "rich"]`. User-defined — see §4.3. |
| `baseServingCount` | int | Yes | How many portions this recipe yields when prepared per the base recipe. Minimum 1. Used for scaling in plans. |
| `macrosPerPortion` | object | No | Per-base-portion nutrition: `{ calories: int (kcal), protein: int (g), carbs: int (g), fat: int (g) }`. Optional — not all recipes will have macros (e.g., old recipes, imported recipes before manual macro entry). |
| `ingredients` | array of `RecipeIngredient` | Yes | The authoritative ingredient list. Each entry links to an Ingredient entity (see below). |
| `steps` | string array | No | Ordered step-by-step cooking instructions. Index = order. |

### RecipeIngredient Entity (nested inside `Recipe.ingredients`)

| Field | Type | Required | Notes |
|---|---|---|---|
| `ingredientId` | string | Yes | FK to the Ingredient entity (canonical identity). |
| `amount` | number | Yes | Quantity in the specified unit. |
| `unit` | string | Yes | The unit of measurement (e.g., `g`, `oz`, `cup`). Must be valid for the ingredient's `unitClass`. |
| `substituteOptions` | array of `SubstituteOption` | No | Alternate `ingredientId` values that can stand in for this ingredient in this specific recipe. Empty = no substitutable options declared at the recipe level. |

### SubstituteOption Entity (nested inside `RecipeIngredient.substituteOptions`)

| Field | Type | Required | Notes |
|---|---|---|---|
| `ingredientId` | string | Yes | The substitute ingredient's ID. Must reference an existing Ingredient entity. |

**Storage note:** `RecipeIngredient` objects live *inside* the `Recipe` document in the data store. They reference `Ingredient` IDs but do not contain full `Ingredient` objects (those are looked up from the Ingredient registry). This keeps ingredients dully canonical in the Ingredient registry while allowing recipe-level customization (a recipe might substitute `chicken breasts` with `chicken thighs` — the Ingredients are separate entities).

---

## 2. UI Flows

### 2.1 Recipe List View

**What the user sees:**
- A card-based or list-based grid. Each card shows:
  - **title** (bold)
  - **short Description** (smaller text)
  - **region** badge or label
  - **flavor profiles** as colored badge pills
- Cards **do not** show ingredients, steps, or macros — only summary data.

**Interactions:**
- **Search bar** at the top: filters by `title` (substring), `region` (substring), `flavorProfiles` (match).
- **Filter chips:** tap a flavor badge to filter recipes with that tag; tap to deselect to remove the filter.
- **Tap a card** → navigate to recipe detail view.

**Empty state:** "No recipes yet. Add your first recipe to get started."

### 2.2 Recipe Detail View

**What the user sees:**
- Full recipe header (title, region, flavor badges, base serving count, short description).
- If `macrosPerPortion` is set: a small "Per portion:" row showing calories, protein, carbs, fat.
- **Ingredients section:** a list of all ingredients with amounts in their display units (e.g., "200 g chicken breast"). Unit conversion happens transparently.
- **Steps section:** numbered ordered list of steps.
- **Actions:** "Edit" and "Delete" buttons.

### 2.3 Add Recipe Flow

This is the "simple recipe form" referenced in the README. It expands progressively:

1. **Basic info panel:**
   - `Title` (text input, required)
   - `Short description` (text area, required)
   - `Region` (text input, optional)
   - `Flavor profiles` (optional — see §4.3 for UX)
   - `Base serving count` (number input, required, default 4)

2. **Ingredients (collapsible section, expand on user action):**
   - "Add ingredient" button.
   - Each row has:
     - **Ingredient selector** (dropdown of known ingredients from the Ingredient registry, preselected recent + alphabetical).
     - **New ingredient type** option: if the user wants to add a new ingredient, a button/option lets them create one inline (new ingredient is registered in the Ingredient registry).
     - **Amount** (number input).
     - **Unit** (dropdown — units appropriate for the selected ingredient's `unitClass`).
     - **Substitute options** (optional, expandable): a list of possible substitute `ingredientId`s. This is the *recipe-level* substitution capability, distinct from ingredient-level `substitutions[]` that are more general.
     - **Remove** (trash icon).
   - Rows can be added/removed freely. No fixed limit.

3. **Steps (collapsible section, expand on user action):**
   - "Add step" button.
   - Each step is a numbered text area (multi-line text).
   - Steps are ordered; reordering is not required for v1 (add at the bottom only).
   - Remove step button per-row.

4. **Macros (optional, expandable section):**
   - Fields: `Calories (kcal)` (number), `Protein (g)` (number), `Carbs (g)` (number), `Fat (g)` (number).
   - These values are stored as `macrosPerPortion`.
   - Optional: leave blank if macros are not known for this recipe.

5. **Submit:** saves the recipe → goes to the recipe detail view.

### 2.4 Edit / Delete

- **Edit:** Same UI as Add, prepopulated with existing data. `id` is immutable.
- **Delete:** Confirmation prompt ("Delete 'X'? This cannot be undone. Recipes used in active plans may become invalid.") — if the recipe is in an active plan, the plan's validity should be checked (future safety).

---

## 3. Flavor Profiles Design

**Decision:** Flavor profiles are **user-defined tags** — there is no predefined list. When the user types or selects a flavor profile, it is stored as a string in the `flavorProfiles` array.

**UX considerations:**
- **Tag input:** A type-ahead field where the user can type a new flavor profile name (e.g., enter "umami" and it's saved as a new tag).
- **Common tags are suggested:** A hardcoded list of common profiles (spicy, herby, sweet, savory, umami, rich, tangy, mild) appears as suggestions/tap-chips for quick selection.
- **No validation of tag name** beyond length (e.g., max 30 chars).
- **Search and filter** by flavor profile works as a string match (exact tag name).

**Why not predefined?** Users have idiosyncratic taste vocabulary. A predefined list would constrain expression without adding value for the core workflow (planning, coverage).

---

## 4. Region Design

**Decision:** Region is **freeform text** (no predefined list).

**Rationale:** There is no natural finite set of food regions — and "region" is a weak, subjective categorization anyway. A predefined list would either be too restrictive (e.g., "Sichuan" vs. "Chinese" vs. "Asian") or so comprehensive as to be useless. Freeform text is simpler and sufficient for the search/filter use case (substring match is good enough).

**Storage:** plain string field, stored as-is. Indexed for search.

---

## 5. Macro Capture Behavior

(See also D8 in the README, §7.)

**Capture:** During recipe entry (the Add/Edit forms), an optional expandable section lets the user input four numeric fields: `macrosPerPortion.calories`, `macrosPerPortion.protein`, `macrosPerPortion.carbs`, `macrosPerPortion.fat`. These are stored per base portion.

**Scaling in plans:** When a meal plan references a recipe, the recipe's macros are scaled linearly:
```
total_calories = macrosPerPortion.calories × (requestedPortions / baseServingCount)
```
(Analogous formulas for protein, carbs, fat.)

**AI-assisted macro calculation** (e.g., recipe parsing from external sources or URL scraping) is deferred as a P5/future extension.

**Missing macros in plans:** If a recipe has no macros stored (`macrosPerPortion` is null), the plan coverage math proceeds as normal (only ingredients matter); macro tracking simply has no data for that recipe. Nutrition logs for such recipes will be partial (the log will record portions consumed but zero macros if the user is unaware).

---

## 6. API Endpoints for Recipe CRUD (AI-Readable/Writable)

These are the API endpoint specs from the README's §10, described here for the Recipes domain.

### `POST /api/recipes`

Create a new recipe.

```
Request: {
  title: string,
  shortDescription: string,
  region: string (optional),
  flavorProfiles: string[] (optional),
  baseServingCount: int,
  macrosPerPortion: { calories: int, protein: int, carbs: int, fat: int } (optional),
  ingredients: [{
    ingredientId: string,
    amount: number,
    unit: string
  }],
  steps: string[] (optional)
}

Response 201: { id: string, ... (full recipe object) }
```

### `GET /api/recipes/:id`

Get one recipe by ID.

```
Response 200: { ... full recipe object ... }
Response 404: { code: "NOT_FOUND" }
```

### `PUT /api/recipes/:id`

Update a recipe (partial or full update). Send only the fields you want to change.

```
Request: { ... partial recipe fields ... }

Response 200: { ... updated full recipe ... }
```

### `DELETE /api/recipes/:id`

Delete a recipe.

```
Response 200: { deleted: true, id: string }
```

### `GET /api/recipes` (list)

List all recipes (supports filters).

```
Query params:
  ?search=<string>       — substring match on title, shortDescription
  ?region=<string>       — substring match on region
  ?flavor=<string>       — exact match on a flavor profile tag
  ?limit=<int>           — max results (default: all)
  ?offset=<int>          — pagination offset

Response: {
  total: int,
  items: [ ... recipe summary objects ... ]
}
```

**Summary objects** (for list view) contain: `id`, `title`, `shortDescription`, `region`, `flavorProfiles`, `baseServingCount`, `macrosPerPortion`.

---

## 7. AI Write Safety

For AI-initiated recipe writes (API endpoints), the server validates:

- `title` is non-empty string.
- `shortDescription` is present.
- `baseServingCount` ≥ 1.
- `ingredients[]` is non-empty.
- Each `ingredientId` in `ingredients[]` references a known Ingredient.
- Each `unit` is valid for the ingredient's `unitClass`.
- `macrosPerPortion` values are non-negative if present.

If any validation fails, return `422 Unprocessable Entity` with a `field` and `message` for each error.

All AI-initiated writes are recorded in the audit log (see [api.md](api.md) and [ai-integration.md](ai-integration.md) for audit details).

---

## 8. Cross-Document References

- Ingredient registry: [fridge.md](fridge.md)
- Planning/coverage: [planning.md](planning.md)
- API endpoints general: [api.md](api.md)
- AI integration: [ai-integration.md](ai-integration.md)
- Entity definitions (data model): [README §6](../README.md#6-data-model-sketch)
