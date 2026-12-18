# Shopping List Tab — Detailed Design

> **Scope:** ShoppingList entity, ShoppingListItem entity, UI, clipboard copy, mark list complete flow, out-of-stock handling (D3), and confirming completed recipes.

---

## 1. ShoppingList Entity

| Field | Type | Required | Notes |
|---|---|---|---|
| `id` | string | Yes | Immutable. Unique. |
| `mealPlanId` | string | Yes | FK → MealPlan. The plan this list was built from. |
| `status` | enum: open → shopping → complete | Yes | Starts as `open`. Transitions to `shopping` (user is actively shopping). Transitions to `complete` (mark list complete). |
| `createdAt` | datetime | Yes | Immutable. Created when the ShoppingList is first built. |
| `completedAt` | datetime | No | Set when `status` transitions to `complete`. |
| `items` | array of `ShoppingListItem` | Yes | All items to purchase. |

---

## 2. ShoppingListItem Entity

| Field | Type | Required | Notes |
|---|---|---|---|
| `id` | string | Yes | Immutable. Unique. |
| `shoppingListId` | string | Yes | FK → ShoppingList. |
| `ingredientId` | string | Yes | FK → Ingredient. The ingredient to buy. |
| `requiredAmount` | number | Yes | Amount needed (in canonical unit), computed from coverage math. |
| `unit` | string | Yes | The canonical unit. Display conversion happens in the UI. |
| `sourceRecipeIds` | string array | No | Recipes that created this deficit. Used for the "serves: Recipe A, Recipe B" hint. |
| `checked` | boolean | No | Default false. True when the item is found/purchased during shopping. |
| `notes` | string | No | E.g., "Substitution: using chicken thighs" or "not found → cut recipe X". |
| `cutReason` | string | No | If this item was reduced/removed by the cut-set algorithm, notes which recipes were cut. |

---

## 3. Shopping List UI

### 3.1 Main View

A flat list of items:

```
[✓] Chicken breast             200 g          [✓] Serves: Sweet chili chicken (x2), Beef stew (x1)
[ ] Rice (long grain)          300 g          [✓ ] Serves: Beef stew (x1)
[ ] Carrots                    150 g          [✓] Serves: Sweet chili chicken (x2)
[ ] Tomatoes                   200 g          [✓] Serves: Sweet chili chicken (x2)
```

**Columns:**
- **Checkbox (optional):** To check off items as found.
- **Ingredient name:** `Ingredient.canonicalName`.
- **Amount + Unit:** Display-conversion to user-friendly unit.
- **Serves hint:** Comma-separated list of source recipe names and quantities.

**Actions per item:**
- **"Serves ..." hint:** Click to expand/collapse a detail panel showing which recipe(s) and how many portions each contributes to this line item.
- **"I couldn't find this" button:** Triggers the out-of-stock cut-set algorithm (see §4).

**Header area:**
- Plan name / summary ("Plan: Week of 2026-12-01 — 4 recipes, 12 items".
- "Mark List Complete" button.
- "Copy to Clipboard" button.

---

## 4. Clipboard Copy — Format Specification

**Action:** User clicks "Copy to Clipboard".

**Output format:**

```
Meal Plan: Week of 2026-12-01
Checked: 2/12 items found

• Chicken breast — 200 g
• Rice (long grain) — 300 g
    serves: Beef stew (×1)
• Carrots — 150 g
    serves: Sweet chili chicken (×2), Beef stew (×1)
• Tomatoes — 200 g
    serves: Sweet chili chicken (×2)
• Salt — 20 g

---

Notes:
- Chicken thighs acceptable as substitute for breast.
- Check the Fridge tab first — you have 1 cup olive oil.
```

**Rules:**
- Plain text (markdown-style bullet list with •).
- Items sorted alphabetically by name.
- Checked items come first (sorted again alphabetically), then unchecked items.
- Serves hints are included indented under each item.
- Notes are appended after a `---` separator.
- Clipboard format: plain text (no rich text).

---

## 5. "Mark List Complete" Flow

When user clicks "Mark List Complete":

### 5.1 Validation

1. Verify `ShoppingList.status = open || shopping`. (Once complete, no editing is possible.)
2. Verify that `MealPlan.status` is one of `list_built` or `shopping`.

### 5.2 Execution

For **each `ShoppingListItem`** (regardless of `checked` status):
1. Add `requiredAmount` to `PantryStock` for the given `ingredientId`.
2. If an existing `PantryStock` row matches (D2 merge rules), merge amounts. Otherwise, create a new row.
3. Create the `PantryStock` entries with `location = "fridge"` (unless the original item was from a freezer deficit, which would be unusual).
4. Record in `PantryStock.createdAt = now`.
5. Set `ShoppingList.completedAt = now`.

### 5.3 State transitions

1. Set `MealPlan.status = "in_progress"` (plan is now being cooked).
2. Set `ShoppingList.status = "complete"`.
3. Show UI: "List complete. Pantry updated. Time to cook!"

---

## 6. Out-of-Stock Handling (D3 — Detailed)

This is the most complex algorithm in the app. When the user is shopping and cannot find an item, they click "I couldn't find [ingredient]".

**Input:** The missing `ingredientId`, and the current state of the plan (MealPlan + its MealPlanItems, PantryStock + the already-purchased items so far).

### 6.1 Pre-computation

1. Get the current on-hand stock: `PantryStock` rows + any ShoppingListItems that have already been `checked = true` (those amounts are now on the user's counter).
2. Get the current plan demand (from the MealPlan's `calculatedDemand` if cached, or recompute from items).

3. Compute: for each ingredient, what is still needed minus what is found on hand (including just-purchased items so far). This gives the **remaining deficit**.

### 6.2 Minimum-cut-set algorithm (conceptual formulation)

**Goal:** Find the minimum number of `MealPlanItem`s whose removal makes all remaining `MealPlanItem`s fully coverable with existing stock + purchased items.

**Formulation:**
```
Let:
  I = set of all MealPlanItems currently in the plan
  D = total ingredient demand from I (if all items are kept)
  S = available stock (PantryStock + checked ShoppingListItems)
  x[i] = 1 if we remove item i, 0 otherwise

Minimize:
  Σ x[i]  (minimize the count of removed items)

Subject to:
  For all ingredients j:
    Σ over all item i: (demand_j(i) × (1 − x[i])) ≤ S[j]

Where demand_j(i) is the total ingredient j demand from item i.
```

### 6.3 Solving strategy

For v1, use a **greedy approach** with tie-breaking (per D6):

1. **Initial check:** Calculate the current demand vs. available stock.
2. **Find the "critical ingredient"** — the ingredient with the largest positive deficit (most out of stock).
3. **Find the recipe(s) consuming this ingredient** — for each MealPlanItem that has this ingredient, compute the amount consumed.
4. **Rank candidates** for removal:
   - Per D6: prefer removing the item that consumes the most of the critical ingredient (ties: remove the one with the fewest total ingredients, then the one with the lowest `requestedPortions`).
   - Sort descending by "consumes this ingredient the most".
5. **Iterate:**
   a. Remove the top candidate (set x = 1).
   b. Recompute demand.
   c. Check if all ingredients are now covered (S[j] ≥ demand[j] for all j).
   d. If yes, stop. If not, repeat from step 2 (now with the candidate removed from demand).
   e. If a candidate's removal does not help any ingredient, skip to the next candidate.
6. **Tie-breaking validation (D6):** Among all candidate removals, prefer the one that removes the item consuming the most of the critical ingredient.

### 6.4 Output: Recommended Cuts UI

Show the recommended cuts to the user:

```
────────────────────────────────────────
✂️  Recommended: Remove these recipes...

[✓] Chicken fried rice (×2) — this fixes Chicken + rice shortage
[ ] Beef stew (×1)         — optional, would fix additional gap

────────────────────────────────────────
[ Accept recommendation ]
[ Choose different items to cut ]
────────────────────────────────────────
```

**Interactions:**
- **Accept recommendation:** Accept all checked items as cut.
- **Choose different items:** The items are shown in a selectable list. The user checks/unchecks which items they want to remove. **Validation (D3):** The resulting plan must still be fully coverable. If the user selects a set that is NOT coverable, show a warning: "This combination still leaves uncovered ingredients. Remove additional items: Carrots."
  - The validation runs the same coverage check (§5 of planning.md), and the UI shows which deficit items remain when the user selects a cut set.

### 6.5 After cuts are accepted

1. **Remove** the cut `MealPlanItem`s from the plan.
2. **Update** the plan's `calculatedDemand` (recalculate coverage).
3. **Update** the ShoppingList:
   - Remove items that are no longer needed (because their source recipe was cut).
   - Add/modify items that have new deficits after recalculating demand.
4. **Update** the Coverage Panel (§5 of planning.md) to show the new state.
5. Show UI: "Shopping list updated. Continue shopping."

---

## 7. Confirming Completed Recipes (Post-Shopping)

After shopping, the user works through the plan and confirms each recipe is complete (cooked/prepped).

### 7.1 Flow

The **Planning tab** has a "Confirm Completed Recipes" view:
- All recipes in the plan are listed.
- Each recipe has a "Done" checkmark button.
- Marking a recipe "done":
  1. Deduct that recipe's ingredients from PantryStock (per D4: stock deduction at confirmation).
  2. Deduct amount per-item: `amount = recipe_ingredient.amount × requestedPortions / baseServingCount`.
  3. If the deduction brings a PantryStock row to ≤ 0, delete the row (fully consumed).
  4. Optionally: if a `FreezerItem` record exists for this recipe, create one (see [food-freezer.md](food-freezer.md)). (This is future work — currently, confirmation only affects stock.)

### 7.2 All recipes complete

When **all recipes** in the plan are marked "done":
- The plan transitions to `completed` status.
- The active plan is now the completed one (a new plan would be created from the Planning tab for the next cycle).
- User sees: "All recipes done! 🎉"

### 7.3 Partially complete

If some recipes are done but not all:
- The plan remains `in_progress`.
- The user can continue confirming remaining recipes.
- The "done" recipes' ingredients have already been deducted from stock.

---

## 8. Cross-Document References

- Cut-set algorithm: [planning.md](planning.md) (§3, §5).
- Coverage math: [planning.md](planning.md) §3.
- Inventory connection: [food-freezer.md](food-freezer.md).
- API endpoints: [api.md](api.md).
- AI server integration: [ai-integration.md](ai-integration.md).
- Entity schema (data model): [README §6](../README.md#6-data-model-sketch).
