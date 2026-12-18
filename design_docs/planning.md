# Planning Tab — Detailed Design

> **Scope:** Meal Plan entity, portion scaling, coverage math, substitution fallback algorithm, cut-set solver, and the "finish plan" workflow. This is the most complex section of the app.

---

## 1. MealPlan Entity

| Field | Type | Required | Notes |
|---|---|---|---|
| `id` | string | Yes | Immutable. Unique. |
| `name` | string | No | Optional label (e.g., "Week of 2026-12-01"). |
| `status` | enum: draft → list_built → shopping → in_progress → complete \| abandoned | Yes | Default is `draft`. Status transitions are defined by behavior steps (detailed below). |
| `createdAt` | datetime | Yes | Immutable. |
| `updatedAt` | datetime | Yes | Updated on any change. |
| `items` | array of `MealPlanItem` | Yes | All chosen recipes for this plan. |
| `calculatedDemand` | computed object (cache) | No | Cached result of coverage math. Regenerated on every `items[]` change. Contains per-ingredient scaled demand totals and coverage status. |
| `coverageSnapshot` | computed object (cache) | No | Cached last snapshot of the coverage panel state. Stored on "finish plan" to record what existed at that moment. |

---

## 2. MealPlanItem Entity

Represents one recipe's role in a plan.

| Field | Type | Required | Notes |
|---|---|---|---|
| `id` | string | Yes | Immutable. |
| `mealPlanId` | string | Yes | FK → MealPlan. |
| `recipeId` | string | Yes | FK → Recipe. The recipe being prepared. |
| `requestedPortions` | int | Yes | Number of portions the user wants (≥ 1). |
| `scaledIngredients` | array of `RecipeIngredient` (computed) | No | Derived from `Recipe.ingredients × scalingFactor`, computed on demand or cached. Contains: `{ ingredientId, amount, unit, substituteOptions }`. |

**Scaling factor formula:**
```
scalingFactor = requestedPortions / recipe.baseServingCount
```

**Example:**
```
Recipe: baseServingCount = 4
MealPlanItem: requestedPortions = 3
scalingFactor = 3 / 4 = 0.75

Recipe ingredient: 500 g chicken breast
Scaled: 500 × 0.75 = 375 g chicken breast
```

---

## 3. Coverage Math — Step by Step

The coverage math is the core algorithmic engine of Mise En Place. It runs in real-time on the Planning page as users add/remove recipes and change portion counts.

### Step 1: Collect items

All `MealPlanItem`s in the plan (regardless of check-mark status — a checked or unchecked item still consumes ingredients once the user decides to make it).

### Step 2: Scale each item's ingredients

For each `MealPlanItem`:
```
scalingFactor = item.requestedPortions / recipe(baseServingCount)
scaledIngredients = recipe.ingredients.map(ing => ({
  ingredientId: ing.ingredientId,
  amount: ing.amount × scalingFactor,
  unit: convertToCanonicalUnit(ing.unit, recipeIngredient.unitClass),
  ...
}))
```

### Step 3: Aggregate demands

Sum `scaledIngredients.amount` across all items for each unique `ingredientId`:
```
totalDemand[ingredientId] = Σ(item.scaledIngredients.amount where ingredientId matches)
```

### Step 4: Look up on-hand stock

For each `ingredientId` in `totalDemand`, look up the corresponding `PantryStock` rows:
```
onHand[ingredientId] = Σ(PantryStock.amount where ingredientId matches AND location matches (e.g., 'fridge')
```

### Step 5: Compute remaining

```
remaining[ingredientId] = onHand[ingredientId] - totalDemand[ingredientId]
```
If `remaining > 0`, the ingredient is sufficient. If `remaining ≤ 0`, the ingredient is out.

### Step 6: Apply substitution fallback

For each ingredient where `remaining ≤ 0`, apply the substitution logic (see §5 below). If a substitute covers the deficit, note the substitution and recompute remaining.

### Step 7: Display

Show the **Coverage Panel** (see §7 below) with all ingredients, their remaining on-hand, deficit amount, and any substitution notes.

---

## 4. Output: Coverage Panel Data Structure

The Coverage Panel displays:

```
| Ingredient   | Needed (scaled) | On-hand        | Deficit     | Substitution note        |
|------------- | --------------- | ------------- | ---------- | ------------------------- |
| Chicken breast | 400 g         | 450 g         | —          | (sufficient)              |
| Rice        | 600 g           | 900 g           | —          | (sufficient)              |
| Carrots     | 350 g            | 200 g          | −150 g     | (no substitutes available) |
| Tomatoes    | 200 g            | 0 g            | −200 g     | (out of stock)            |
```

**Data structure:**
```
coveragePanel = [
  {
    ingredientId: string,
    name: string,
    needed: number (scaled total),
    onHand: number (from stock),
    deficit: number (negative if sufficient, positive = shortfall),
    subtitutionNote: string | null
  },
  ...
]
// Sort by deficit (most deficient first), then by name
```

---

## 5. Substitution Fallback Algorithm (Detailed)

The substitution fallback logic runs **after** step 5 of the coverage math, when a deficit is detected.

**Inputs:**
- `ingredientId` in deficit
- `deficitAmount` (positive number = shortfall)
- `Ingredient.substitutions[]` (list of substitute ingredient IDs, per the Ingredient entity)
- `UserPreferences.preferredType` (per-ingredient-family preference map)
- `PantryStock` (all stock rows)

**Algorithm:**

1. **Check preferred type first:**
   - Look up `UserPreferences.preferredType[ingredientId]` → gives a preferred substitute `ingredientId`.
   - Look up `PantryStock` for the preferred type.
   - If `onHand ≥ deficitAmount`, use it. Return the preferred type as the substitution.
   - If insufficient, continue to step 2.

2. **Check recipe-level substitute options:**
   - Look up each ingredient's `RecipeIngredient.substituteOptions` (recipe-level options).
   - These take precedence over general `Ingredient.substitutions[]` because they are declared by the recipe author and are specific to this recipe.
   - For each substitute, check if `onHand[substituteId] ≥ deficitAmount`.
   - If yes, use it. Return it as the substitution.
   - If none are sufficient, continue to step 3.

3. **Check Ingredient-level substitutions:**
   - Look up `Ingredient.substitutions[]` for the ingredient.
   - For each substitute, check if `onHand[substituteId] ≥ deficitAmount`.
   - If yes, use it. Return the substitution.

4. **If no substitute covers the deficit:**
   - The ingredient remains in deficit.
   - `substitutionNote` = "No substitute available."

**Annotation string example:**
```
"Using chicken thighs (pref: chicken breasts, pref out)"
"Using substitute: carrot juice (100 ml)"
"No substitute available."
"Sufficient: no substitution needed."
```

---

## 6. "Finish Plan" Behavior

When the user clicks "Finish Plan" (or "Build List"):

### 6.1 Path A: All covered

- Condition: Every ingredient has `remaining > 0` (deficit is empty).
- Action: Show UI toast/banner: "You're all set — ingredients for your meal plan are in stock."
- Plan status: transitions to `draft` (ready for shopping or cooking).
- No shopping list is created.

### 6.2 Path B: Deficits exist (auto-build list)

- Condition: At least one ingredient has `deficit > 0` (after subtitution).
- Action:
  1. **Create a new `ShoppingList`** linked to this `MealPlan`.
  2. For each ingredient with `deficit > 0`, create a `ShoppingListItem`:
     ```
     {
       ingredientId: ..., 
       requiredAmount: deficit,
       unit: canonical unit,
       sourceRecipeIds: [ list of recipeIds that consume this ingredient ],
       checked: false,
       notes: substitutionNote (if a substitution was applied)
     }
     ```
  3. Set `ShoppingList.status = open` (or `shopping`).
  4. Set `MealPlan.status = list_built`.
  5. Show UI: "Deficit for X ingredients — shopping list built. Review the Shopping List tab."
  6. User is shown the Coverage Panel with the final state (what was covered, what was not, and substitution notes).

---

## 7. Per-Recipe Portion Adjustment UI

**Location:** In the Planning tab, each check-marked recipe has an inline portion count input:

```
[ ✓ ] Sweet chili chicken        [3] servings    (base: 4)   [−] [+ ]
[ ] Beef stew                     [1] servings    (base: 4)   [−] [+ ]
```

The `[]` checkbox toggles the recipe's inclusion in the plan. The `[3]` input is an inline numeric field — the user can click, type a new value, or use `−/+]` buttons to adjust.

**Behavior:**
- Adjusting portions **immediately recalculates** the coverage panel.
- The default is 1 × base serving (i.e., `requestedPortions = baseServingCount`, scaling factor = 1.0).
- Minimum is 1.

---

## 8. Plan Editing

**Before "Finish Plan":**
- User can add/remove check marks.
- User can adjust portion counts.
- User can remove a `MealPlanItem` entirely (recipe not checked off + delete button).
- These changes **always trigger live re-calculation** of the coverage panel.

**After "Finish Plan":**
- The plan is not directly editable from the Shopping List tab — you must go back to the Planning tab.
- The user can return to the Planning tab and modify the plan (add/remove recipes, change portions) which triggers the plan's `updatedAt` and triggers recalculation.
- The shopping list updates only when the plan is "finished" again (or when the user navigates to the Shopping List tab, which always reflects the current state of the active plan).

**Plan persistence:**
- Plans are persistent objects in the data store.
- The UI initially shows only one active plan (D1).
- Completed plans can be loaded later (future multi-plan feature — P5 roadmap).
- The active plan is determined by: `status in {draft, list_built, shopping, in_progress}` (there should be exactly one active plan at a time).

---

## 9. Cross-Document References

- Coverage panel data: [shopping-list.md](shopping-list.md) (uses same coverage data for shopping list creation).
- Cut-set algorithm (D3): [shopping-list.md](shopping-list.md) §4.
- Ingredient substitution: [recipes.md](recipes.md) (substituteOptions), [fridge.md](fridge.md) (Ingredient.substitutions).
- Stock management: [fridge.md](fridge.md).
- API for plans/lists: [api.md](api.md).
- Food/Freezer: [food-freezer.md](food-freezer.md) (how plans relate to freezer items).
- Entity definitions: [README §6](../README.md#6-data-model-sketch).
