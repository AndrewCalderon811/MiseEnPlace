# Freezer Tab — Detailed Design

> **Scope:** FrozenItem entity, Freezer tab UI, creation from recipe completion, consumption, and the distinction between Fridge (raw ingredients) and Freezer (prepped meals).

---

## 1. FrozenItem Entity

| Field | Type | Required | Notes |
|---|---|---|---|
| `id` | string | Yes | Immutable. Unique. |
| `sourceRecipeId` | string | Yes | FK → Recipe. The recipe this freezer item came from. |
| `portions` | int | Yes | How many servings/portions this frozen item represents. |
| `createdAt` | datetime | Yes | Immutable. When it was frozen. |
| `locationDetail` | string | No | Freeform location description: which shelf/bin in the freezer, e.g., "top shelf" or "bin 3". |

---

## 2. Freezer Tab UI

### 2.1 Main View

A simple list of frozen items:

```
═══════════════════════════════════════════════════
❄️ Freezer

┌──────────────────────────┬──────────────┬──────────┬──────────┐
│ Source Recipe            │ Portions     │ Made       │ Location │
├──────────────────────────┼──────────────┼────────────┼──────────┤
│ Chicken fried rice       │ 4            │ 2026-12-10 │ Top shelf│
│ Beef stew                │ 3            │ 2026-12-10 │ Middle   │
│ Sweet chili chicken      │ 2            │ 2026-12-08 │ Top shelf│
│ Mushroom risotto         │ 2            │ 2026-12-05 │ Bottom   │
└──────────────────────────┴──────────────┴────────────┴──────────┘
```

**Clicking a row:** Shows the full recipe detail for the source recipe (opens recipe detail view with the recipe linked). This is useful because the user might not remember exactly what was in the recipe — they just want to see what they have.

### 2.2 Actions per item

For each FreezerItem row:
- **Mark consumed:** Removes this item from the Freezer list.
- **Remove:** Same as consumed — removes the item. (There is no distinction between "consumed" and "removed" — the Freezer tab does not track why the item was removed.)

**Confirm consumed / Remove button:** When clicked, the item is deleted. The item is **NOT** deducted from PantryStock (because the stock was already deducted when the recipe was confirmed as completed in the Planning/Cooking workflow — see §4 below).

### 2.3 Empty state

"No frozen meals yet. Confirmed recipes will appear here."

---

## 3. Creating FrozenItem Records

### 3.1 Flow: Recipe confirmation → FreezerItem

When a recipe is confirmed completed in the Planning workflow:

1. The user sees a toggle/choice for that recipe:
   ```
   [✓] Sweet chili chicken (×2) — Cooked
   ┌─── Cooked into freezer? ────────────────────┐
   │  [✓] Save as freezer entry (will appear in  │
   │      Freezer tab as a consumed ready meal)   │
   │  [✓] Portion stored: [2] servings            │
   └──────────────────────────────────────────────┘
   ```
   (This is the workflow shown at [food-freezer.md](food-freezer.md) step 5: the user optionally saves the confirmed recipe as a freezer entry. The toggle is optional, not required.)

2. If checked: a new `FrozenItem` is created with:
   - `sourceRecipeId` = the recipe's ID.
   - `portions` = `MealPlanItem.requestedPortions`.
   - `createdAt` = current datetime.

3. The FrozenItem appears in the Freezer tab.

**Alternative future:** The user could batch-create freezer entries later (e.g., at the end of a cooking session). For v1, creation is tied to recipe confirmation.

---

## 4. Stock Relationship — Why the Freezer is Separate

| Aspect | Fridge (PantryStock) | Freezer (FrozenItem) |
|---|---|---|
| **What it tracks** | Raw ingredients (produce, meats, grains, oils, spices) | Prepped/cooked meals |
| **Entity** | `PantryStock` | `FrozenItem` |
| **Location field** | `PantryStock.location = "fridge"` or `"freezer"` | `sourceRecipeId` points to `Recipe` |
| **Relationship to recipes** | Ingredients reference an `Ingredient` | Items reference a `Recipe` |
| **Stock deduction** | Deducted when recipe is confirmed | NOT deducted separately (stock was deducted when the recipe was already confirmed) |
| **Consumption** | Manually reduced or by cooking confirmation | Mark consumed → item removed from Freezer |

**Key insight:** The Freezer is the "cooked inventory" of finished meals. It does NOT touch the PantryStock (raw ingredients) — because stock was already deducted when the recipe was confirmed. The FreezerItem is a **separate ledger** that tracks prepped meal inventory.

---

## 5. "Mark Consumed" Logic

When a FrozenItem is consumed:

1. **Delete** the FreezerItem from the database.
2. **Do not** touch PantryStock.
3. **Do not** create any audit log entry (consumption of prepped meals is tracked by the user directly, not by AI).

This is intentionally simple — there is no need to record when someone ate a specific freezer item. The Freezer tab is a visual inventory list only.

---

## 6. Cross-Document References

- Planning workflow (recipe confirmation): [planning.md](planning.md) §7.
- PantryStock (for comparison): [fridge.md](fridge.md).
- Recipes: [recipes.md](recipes.md).
- Entity schema (data model): [README §6](../README.md#6-data-model-sketch).
