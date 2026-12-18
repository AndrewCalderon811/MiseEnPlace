# Fridge Tab — Detailed Design

> **Scope:** Ingredient registry, PantryStock entity, Fridge tab UI, add flow, merge rules (D2), unit conversion, search, and AI integration for stock management.

---

## 1. Ingredient Entity (Registry)

The **Ingredient** entity is the shared identity registry for all ingredients across the app. Every recipe ingredient, pantry stock row, and shopping list item references an Ingredient by ID.

| Field | Type | Required | Notes |
|---|---|---|---|
| `id` | string | Yes | Immutable. Unique across the registry. |
| `canonicalName` | string | Yes | The canonical/display name (e.g., "Chicken breast", "Rice (long grain)"). |
| `unitClass` | enum: weight \| volume \| count | Yes | Determines which units apply. Weight → g/oz/lb; Volume → ml/cup; Count → pieces each. |
| `aliases` | string array | No | Alternative names for matching. ["chicken breast", "breast of chicken", "chicken breast (raw)"]. |
| `category` | string | No | Grouping category for list UI (e.g., "Produce", "Dairy", "Meat", "Grains"). Optional — foods with no category fall in an "Uncategorized" bucket. |
| `substitutions` | string array | No | List of substitute `Ingredient.id` values. If "chicken breast" has `substitutions: ["chicken_thighs_id"]`, then chicken thighs can replace chicken breast when the preferred type is out of stock. |

**Storage note:** Ingredients are a finite set (~100–500 items in practice — more for home cooks with many cuisines). They persist across all plans, recipes, and stock entries.

---

## 2. PantryStock Entity

Each row represents a physical quantity of an ingredient stored at a known location.

| Field | Type | Required | Notes |
|---|---|---|---|
| `id` | string | Yes | Immutable. Unique primary key. |
| `ingredientId` | string | Yes | FK → Ingredient. The item being tracked. |
| `amount` | number | Yes | The stored quantity in the stored unit (canonical — see Unit Conversion §4). |
| `unit` | string | Yes | The unit the amount is expressed in. **Always in canonical unit** (g, ml, count) — stored, not displayed. Display conversion happens at the UI layer. |
| `location` | enum: fridge \| freezer | Yes | See §4.2. |
| `createdAt` | datetime | Yes | When this stock row was first created. Immutable. |
| `updatedAt` | datetime | Yes | Timestamp of the last modification. Updated on merge, adjustment, deletion. |

### 2.1 Location semantics (per README Q3 reshaped)

| Value | Meaning | Shown in |
|---|---|---|
| `fridge` | Raw ingredients stored in a refrigerator/pantry (fresh produce, meats, grains, oils, etc.) | Fridge tab (§4.2) |
| `freezer` | Prepped/cooked meal inventory (frozen prepared meals). Not for frozen raw ingredients. | Freezer tab (§4.3) |

---

## 3. Fridge Tab UI

### 3.1 Main View

The Fridge tab displays a **simple list/table**:

| Ingredient name | Amount + Unit | Category | Location | Actions |
|---|---|---|---|---|
| Chicken breast | 450 g | Meat | Fridge | [Edit] [−] [Delete] |
| Rice (long grain) | 900 g | Grains | Fridge | ... |
| Carrots | 200 g | Produce | Fridge | ... |

**Columns:**
- **Name:** Ingredient `canonicalName`.
- **Amount + Unit:** Amount displayed in the display unit (user-friendly, e.g., "1 lb"), but the actual amount stored in the canonical unit. Conversion is transparent to the user.
- **Category:** Food category label (if one exists).
- **Actions:**
  - **Edit:** Change amount or delete.
  - **− (minus) button:** Quick decrease by a fixed amount (e.g., "− 100 g").
  - **Delete:** Remove the stock row entirely.

### 3.2 Add Flow (Detailed)

1. User clicks **"+ Add"** button (floating or at top of list).
2. **Ingredient selection dropdown** appears:
   - **Preselected recent items** at the top (ingrédients added most recently in the last 7 days, up to 5).
   - **All ingredients** below (alphabetical by canonicalName, groupable by category).
   - User selects an ingredient from this dropdown.
3. **Amount + Unit input:**
   - User enters the quantity.
   - Unit dropdown preselected to the ingredient's most commonly-used display unit (but can be overridden; the system converts to canonical on save).
4. **Location selector:** "Fridge" (default) or "Freezer" (optional — most add-to-fridge actions default to `fridge`).
5. **Submit:** Saves the PantryStock row.

#### Adding a new ingredient type

If the ingredient the user wants is not in the dropdown:
1. User clicks **"Add new type"** option in the dropdown.
2. A new form appears:
   - `Name` (text input, required)
   - `Category` (optional dropdown or text — for grouping).
   - `Unit class` (dropdown: weight / volume / count) — auto-populates available display units.
   - `Aliases` (optional, comma-separated).
3. After creating the ingredient, the user continues with the Amount + Unit input (step 3 above).

**Merging:** Upon saving, if a PantryStock row already exists for this `ingredientId` + `location`, the amounts are **merged per D2** (existing amount + new amount). If no matching row exists, a new row is created.

---

## 4. D2 Merge Rules — Detailed

When adding stock for an ingredient already tracked:

**Matching criteria:**
1. **Ingredient match:** By `Ingredient.id` (exact match — canonical identity).
2. **Location match:** Stock rows are tracked per location (`fridge` vs. `freezer` are separate).
3. **Unit conversion:** The incoming amount is converted to the stored unit's canonical unit before comparing with existing rows.

**Merge behavior:**
- Incoming `amount` (converted to canonical unit) is **added** to the existing `PantryStock.amount`.
- `PantryStock.updatedAt` is updated to the current timestamp.
- **No new row is created.** The existing row's amount simply increases.

**Example:**

| Before | After (add 250 g of same ingredient) |
|---|---|
| `id: abc`, `amount: 500 g`, `unit: g` | `id: abc`, `amount: 750 g`, `unit: g` |

---

## 5. Unit Conversion

### 5.1 Unit class hierarchy

| Unit Class | Display Units | Stored Canonical Unit | Notes |
|---|---|---|---|
| **weight** | g, oz, lb, kg | g (grams) | 1 lb = 453.592 g, 1 oz = 28.3495 g |
| **volume** | ml, cup, tsp, tbsp, l | ml (milliliters) | 1 cup = 236.588 ml, 1 tsp = 4.929 ml |
| **count** | each, piece, whole | count (each) | No conversion needed. |

### 5.2 Storage vs. display

All amounts are **stored in canonical units**. The UI **displays** in the user's preferred unit:

1. User enters "2 lb" → system converts to 907.184 g → stores as `amount: 907.184, unit: g, unitClass: weight`.
2. User views "PantryStock" → system converts 907.184 g back to 2.0 lb → displays "2 lb".
3. The stored unit is always the canonical unit; the display unit is a UI layer concern.

### 5.3 Conversion precision

Conversion uses standard conversion factors (not approximations). For display, one decimal place is sufficient in all cases (e.g., 907.2 g displayed as "2.0 lb"). Rounding only affects display; calculations use full precision.

---

## 6. Removing / Consuming Stock

Three mechanisms adjust stock downward:

### 6.1 Manual reduction
- User clicks "−" (minus) on a stock row → prompts for amount to subtract.
- If the reduction would bring `amount` ≤ 0, the row is **deleted** (not set to zero).

### 6.2 Automated deduction (recipe confirmation)
- When a recipe is confirmed completed in the Planning workflow (see [planning.md](planning.md)), ingredient amounts are deducted from Fridge stock.
- If a stock row's amount goes to or below zero, it is deleted.
- This is the primary consumption channel (see Workflow Step 7 in README §5).

### 6.3 Automated addition (list complete)
- When the shopping list is marked complete, purchased amounts are added to Fridge stock (merging per D2).

---

## 7. AI Stock Management

The AI server can manage stock via the following API endpoints (described in detail in [api.md](api.md)):

- `POST /api/stock` — add or create stock row.
- `PUT /api/stock` (if the API supports updates) — adjust an existing stock row.
- `DELETE /api/stock/:id` — remove a stock row.

**Validations on AI writes:**
- `ingredientId` must reference an existing Ingredient.
- `amount` > 0.
- `unit` must be valid for the ingredient's `unitClass`.
- `location` must be `fridge` or `freezer`.
- All writes are audit-logged.

---

## 8. Search and Filtering

The Fridge tab supports:
- **Name search** (substring on `canonicalName` and `aliases[]`).
- **Category filter** (dropdown with unique category values + "All").
- **Location toggle** (show Fridge / Freezer / All).

Results are sorted by `canonicalName` (alphabetical) with optional reverse sort.

---

## 9. Cross-Document References

- Ingredient + substitutions: [recipes.md](recipes.md) (RecipeIngredient references), [planning.md](planning.md) (substitution fallback)
- Freezer tab: [food-freezer.md](food-freezer.md)
- API endpoints: [api.md](api.md)
- AI integration: [ai-integration.md](ai-integration.md)
- Entity schema (data model): [README §6](../README.md#6-data-model-sketch)
