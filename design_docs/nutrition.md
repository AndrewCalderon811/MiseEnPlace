# Nutrition Tab — Detailed Design

> **Scope:** FoodLog entity, MacroGoal (in UserPreferences), Nutrition tab UI specification, macro calculation, inventory connection, and SPA framework implications.

---

## 1. FoodLog Entity

| Field | Type | Required | Notes |
|---|---|---|---|
| `id` | string | Yes | Immutable. Unique. |
| `mealPlanItemId` | string (nullable) | No | FK → MealPlanItem (optional — if the log entry is tied to a planned meal). If null, this is a "quick-add" entry (not tied to any plan). |
| `recipeId` | string | No | FK → Recipe. The recipe or arbitrary meal being logged. (Nullable for quick-add arbitrary meals — a quick-add entry might just be "ate 2 servings of yogurt" and not tied to any recipe.) |
| `consumptionDate` | ISO date (YYYY-MM-DD) | Yes | Date the meal was consumed. Indexed. |
| `portions` | number | Yes | Number of servings/portions consumed. |
| `macrosConsumed` | object | Yes | Computed on save: `{ calories: number (kcal), protein: number (g), carbs: number (g), fat: number (g) }`. Stored explicitly (not computed at query time). |
| `notes` | string | No | Optional freeform note (e.g., "lunch, had it with a side salad"). |

## 2. MacroGoal (in UserPreferences)

The macro goal lives inside `UserPreferences` (per README §6):

```
UserPreferences.daily_macro_goal = {
  calories: number (kcal),
  protein: number (g),
  carbs: number (g),
  fat: number (g)
}
```

**Storage note:** Stored in the `UserPreferences` entity. Configurable via the UI (Settings → Nutrition → Daily Macro Goals).

---

## 3. Nutrition Tab UI Specification

### 3.1 Top: Week-strip View

A row of 7 cells (one per day), showing:

```
Mon 12/14    Tue 12/15    Wed 12/16    Thu 12/17 [highlighted]    Fri 12/18    Sat 12/19    Sun 12/20
   0g protein        45g protein      [today]         30g protein         0g protein     (future day)     0g protein
```

**Properties:**
- Tapping a day cell **expands** it into the Day Detail view (next section).
- The current day is highlighted in the brand color.
- Days past are dimmed (data available).
- Days future are lighter (no data yet, but entries can still be logged).
- Each day cell shows a small summary: "2 meals, 1800 kcal" or a simple colored bar (green if ≥ goal, red if < goal, gray if no meals logged).

### 3.2 Day Detail View

When a week-strip day is tapped, it expands (or slides in as a detail panel):

```
───────────────────────────────────────────
☀️ Thursday, 12/17
───────────────────────────────────────────

🍽️  Lunch
  Chicken stir-fry (×2 servings)        520 kcal
  White rice (1 serving)                205 kcal
  Broccoli (1 serving)                  55 kcal

🍽️  Dinner
  Beef stew (×1 serving)                680 kcal
------------------------------------------
📊 Day total                           1460 kcal
   Protein: 85g (target: 120g)  ───▉ 71%
   Carbs:    180g (target: 250g) ───── 72%
   Fat:      55g (target: 80g)   ───▉ 69%
───────────────────────────────────────────
[ + Log a meal ]  [ + Quick-add entry ]
───────────────────────────────────────────
```

**Components:**
- **Meal entries:** List of FoodLog entries for the selected day, grouped by meal type (lunch, dinner, snack — optional, auto-detected by time or manually selected).
- **Day totals row:** Cumulative macros for the day vs. goals.
- **Macro progress bars:** Linear progress bars from 0% to 100%+ of the daily goal. Color-coded: green (≥ 100%), yellow (75–99%), red (< 75%).
- **Quick-add buttons:** 
  - "Log a meal": link to an existing recipe (from the recipe catalog).
  - "Quick-add entry": arbitrary entry (not tied to a recipe — user just types the name and macros).

### 3.3 Weekly Summary (bottom of tab)

A summary bar at the bottom showing week-level aggregates:

```
📊 Week Summary (12/14 – 12/20)
───────────────────────────────────
🍽️  Meals logged:    8 of 21 potential
📈 Avg daily calories:   1620 kcal  (goal: 2000 kcal)
   Avg daily protein:     78g       (goal: 120g)
   Avg daily carbs:      195g       (goal: 250g)
   Avg daily fat:         52g        (goal: 80g)
✔️  Days goals met:   3 of 7
───────────────────────────────────
Macro consistency (std dev of daily calories): 280 kcal
  (lower = more consistent)
```

**Details:**
- **`meals logged`:** Count of FoodLog entries / count of total expected meals (depends on plan).
- **average daily macros:** Mean of daily totals across all logged days in the week.
- **macro consistency:** Standard deviation of daily total calories across the week. A single number representing how consistent the user's calorie intake is.
- **days goals met:** Count of days where all 4 macro goals (calories, protein, carbs, fat) were all at or above 100% of the daily_goal target. Shows a green check for met days, red X for missed.
- **std dev:** Displayed as a plain number (not a chart — charts are P5).

---

## 4. Macro Calculation

When a FoodLog entry is saved, the macros are calculated:

```
macrosConsumed = {
  calories: macrosPerPortion.calories × portions,
  protein:  macrosPerPortion.protein ×  portions,
  carbs:    macrosPerPortion.carbs ×    portions,
  fat:      macrosPerPortion.fat ×      portions
}
```

If `macrosPerPortion` is null (e.g., the recipe has no macros), the entry's `macrosConsumed` values are all `0`. The user is warned: "This recipe has no macro data recorded."

---

## 5. Inventory Connection (Weekly Check-in as Pantry Reconciliation)

The Nutrition tab's weekly check-in **doubles as inventory reconciliation** — logging a meal as eaten can also confirm inventory deduction.

### 5.1 Logic

When the user logs a meal as eaten from a **planned recipe** in the Nutrition tab:

1. Check: Is this recipe's stock already deducted? 
   - If YES: No-op on inventory. Just log the FoodLog entry and update the Nutrition view.
   - If NO: The stock has NOT been deducted yet (the recipe was previously skipped/missed in the cooking flow). Deduct the stock now: same math as recipe confirmation in the Planning tab (§5 of [planning.md](planning.md)).

2. **How does the system know if stock was deducted?**
   - Each recipe in a plan has a `confirmed` status (tracked in the MealPlanItem). If the MealPlanItem's `completedAt` is set, the stock was already deducted.
   - If the recipe was NOT part of a plan (quick-add entry), there is no stock to deduct — it is just a nutrition log.

3. **FoodLog creation from meal check-in:** The Nutrition tab queries the plan's confirmed meals that haven't been "eaten" yet and auto-populates them as loggable entries.

### 5.2 Implications

- The Nutrition tab is **both a tracker and a reconciliation tool**. It ensures that even if the user skips the "confirm done" step in the Planning workflow, the stock deduction still happens when they log the meal in the Nutrition tab.
- This prevents stock discrepancies (inventory that doesn't match reality because confirmation steps were skipped during cooking).

---

## 6. SPA Framework Considerations

The Nutrition tab has significant interactive state:
- Week-strip view ↔ Day detail ↔ Weekly summary navigation.
- Tapping days to expand/collapse.
- Live macro totals updating when new entries are logged.
- Progress bars animating on updates.

**This requires a client-side state management approach.** A SPA framework (React, Svelte, Vue) is strongly implied for this tab. The alternative (server-rendered HTML with full-page navigation for each day) would be jarring given the need for inline day expansion and weekly context.

**Architecture note:** The frontend uses a component model where the week strip component manages the selected day's state, and the day detail view receives data via props/API calls. This architecture should be reusable across other interactive views (Shopping List with check-off state, Planning with live coverage math).

---

## 7. Cross-Document References

- FoodLog entity: [README §6](../README.md#6-data-model-sketch).
- Planning/coverage: [planning.md](planning.md) (stock deduction logic).
- Inventory management: [fridge.md](fridge.md).
- API for nutrition: [api.md](api.md).
- AI integration: [ai-integration.md](ai-integration.md).
- Entity schema (data model): [README §6](../README.md#6-data-model-sketch).
