# Mise En Place

**Status:** Design phase — no application code exists yet. This document is the design and requirements source of truth.

A quick, self-hosted app for tracking your pantry, building meal-prep plans from your recipes, and generating shopping lists for whatever the plan needs — so you shop less, prep smarter, and waste less food.

Mise En Place (French for "everything in its place") is intended as an open-source project rooted in a simple idea: if you know exactly what you have, what you want to cook, and what you're missing, grocery runs and food waste both go down.

**Last updated:** 2026-12-17

**See [`design_docs/`](design_docs/) for detailed design specifications of each tab.**

---

## Table of Contents

- [1. Overview & Goals](#1-overview--goals)
- [2. Deployment Vision](#2-deployment-vision)
- [3. AI Integration Vision](#3-ai-integration-vision)
- [4. Information Architecture](#4-information-architecture)
  - [4.1 Recipes](#41-recipes)
  - [4.2 Fridge](#42-fridge)
  - [4.3 Freezer](#43-freezer)
  - [4.4 Planning](#44-planning)
  - [4.5 Shopping List](#45-shopping-list)
  - [4.6 Nutrition](#46-nutrition)
- [5. End-to-End Workflow](#5-end-to-end-workflow)
- [6. Data Model Sketch](#6-data-model-sketch)
- [7. Design Decisions (recommended defaults)](#7-design-decisions-recommended-defaults)
- [8. Open Questions (Resolved)](#8-open-questions-resolved)
- [9. Roadmap & Future Extensions](#9-roadmap--future-extensions)
- [10. Tech Stack (intentionally unchosen — considerations)](#10-tech-stack-intentionally-unchosen--considerations)

---

## 1. Overview & Goals

Mise En Place is a single-user (one household) web application for:

1. **Pantry tracking** — knowing what raw ingredients are currently on hand (Fridge tab), with amounts and unit conversion.
2. **Meal-prep planning** — selecting recipes to prepare over a prep window and computing, live, whether your pantry covers the plan (Planning tab).
3. **Shopping lists** — automatically generating, downloading, and completing a shopping list for the gaps (Shopping List tab).
4. **Reducing food waste** — shopping only for what's missing relative to the actual plan, and (in the future) using expiry/rotation data.
5. **Agentic tracking** — letting a local AI server read and modify app data (recipes, ingredients, lists) so pantry management can be partially automated.

### Non-goals (for now)

- Multi-user / multi-household support, accounts, or social features.
- Mobile native apps — browser access on LAN devices is the target.
- Cloud services of any kind.
- Freezer tracking beyond prepped meal inventory (see §4.3).

---

## 2. Deployment Vision

- The app **runs as a service on the user's own home server** (a resident process, auto-restarted if it dies; how it's supervised is a tech-stack decision, not yet made).
- It **serves a web UI over the local network**. Any device on the LAN (phone, laptop, tablet) can open the site at the server's address and use the service — no install, no cloud.
- **No internet dependency.** The app does not require or depend on cloud APIs. The only external-ish peer is the user's own AI server (see §3), which is also local.
- Data lives on the server (see §10) and survives restarts; backups/restore are a design consideration, not yet specified.

---

## 3. AI Integration Vision

The user operates their own AI server. The goal is a **bidirectional, machine-readable surface** so that AI can act on the pantry the same way a person can through the UI:

- **AI reads:** pantry stock (fridge/freezer), the recipe catalog, plan state, shopping lists. E.g., "what do I have on hand right now?", "what was on last week's list?".
- **AI writes (the agentic goal):** AI can modify pretty much any user-modifiable content —
  - add/expand **recipes** (e.g., capture a recipe the user dictates or imports),
  - add **ingredients** to the fridge (and eventually the freezer),
  - **add items to shopping lists** (e.g., "you're low on garlic, add a bulb"),
  - manage pantry state (e.g., note something was used/consumed).
- **Design surface (a goal, not a finalized tech choice):** a stable, documented API — read endpoints for all data, write/ingest endpoints for the mutations above, with **token-based auth** (the AI server authenticates with a secret; the LAN UI access model is separate, see §7 D7) and an **audit trail** recording AI-initiated changes (who/what changed what, and when) so the user can see the AI's actions in the UI.
- **Suggested AI behaviors (ideas, not requirements):** suggest recipes that fully fit current stock; propose a plan that uses ingredients about to expire; auto-draft a shopping list when the user starts a plan.
- The API must be stable and documented because it is effectively a **product dependency** of the AI server integration — breaking changes should be avoided once the AI side starts relying on it.

---

## 4. Information Architecture

The web site has the following primary navigation tabs: **Recipes · Fridge · Freezer · Planning · Shopping List**.

### 4.1 Recipes

**Detailed design:** [Recipes tab](design_docs/recipes.md)

- **Purpose:** the catalog of all recipes the user might want to prep. Everything else (plans, coverage math, shopping lists) is built from this catalog.
- **Data tracked per recipe:**
  - title
  - short description (one or two lines, for the list view)
  - region (where the recipe is from)
  - flavor profiles (tags, e.g., *spicy, umami, herby, rich*)
  - **full details (not shown in the list view):** ingredient list with amounts and units, steps/notes.
  - **Macro capture:** per the simple add-recipe form (Q5), the user inputs `macros_per_portion` values (calories kcal, protein g, carbs g, fat g) for the base serving. Storage is per-portion so that scaling in plans is automatic: total macros = `macros_per_portion × requested_portions / base_servings`. AI-assisted macro calculation is deferred.
- **View behavior:** the tab shows a card/list view with **only** title, short description, region, and flavor profiles — deliberately *not* the full recipe. Opening a recipe reveals the complete detail (ingredients/amounts/steps).
- **Behaviors:**
  - browse all recipes; search/filter (by title, region, flavor profile).
  - add/edit/delete a recipe (manually, and in the future via AI — see §3). **Add UI:** an expanding ingredient list (add/remove rows) and an expanding step counter (add/remove numbered steps); user specifies a **base serving count** when entering a recipe.
  - full ingredient list is the authoritative source of amounts for the planning coverage math (see §4.4), so recipe ingredients use the same ingredient registry and units as the Fridge tab.

### 4.2 Fridge

**Detailed design:** [Fridge tab](design_docs/fridge.md)

- **Purpose:** the ingredient inventory — tracks **all raw ingredients** (not just refrigerated items: produce, meats, grains, oils, spices, etc.). Answers "what do I have on hand right now?" with amounts and unit conversion.
- **Data tracked:** a simple list of ingredients, each with its **amount** (and unit). Conceptually these are stock rows: ingredient + amount + unit + location (the Fridge tab shows all `location: ingredient_stock` rows; see §6).
- **View behavior:** a pretty simple list with amounts — intentionally not feature-heavy.
- **Add flow:**
  - an **Add** button.
  - a **preselected drop-down of known ingredient types** (the shared ingredient registry, §6), so common items are one tap.
  - explicit **ability to add new ingredient types** not in the drop-down (custom ingredients register into the registry for future use).
  - the user enters the **amount of ingredient added**.
- **Decision D2 (recommended):** adding an ingredient that already has stock **merges into the existing row** (amounts accumulate) rather than creating a duplicate row.
- **Unit conversion (supported feature):** the app normalizes amounts so that "2 pounds of chicken" is stored/compared in grams. Conversions cover the common weight/volume/count units (e.g., lbs ↔ oz ↔ g; cups ↔ ml; eaches). Ingredients carry a unit class (weight / volume / count) so conversions only apply within a type. Display unit can be user-friendly (e.g., show "2 lb" while storing "907.18 g").
- **Other behaviors:** remove/consume amounts (manual adjustment), and automatic changes driven by the workflow (§5: purchases add stock; completed recipes deduct stock).

### 4.3 Freezer

**Detailed design:** [Freezer tab](design_docs/food-freezer.md)

- **Purpose:** tracks **prepped/cooked meal inventory** from meal prep — completed recipes that have been portioned and frozen. Distinct from the Fridge tab (raw ingredients only). Not for frozen raw ingredients.
- **Data tracked:** a list of completed-recipe (meal-prep) items. Each frozen item records its **source recipe, amount/portions, and the date it was made (creation_date)**. Expiry dates are deferred; the user will perform physical tracking as needed.
- **Behaviors:** list frozen items with source recipe and creation date; mark an item as consumed (removing it); optionally, confirming a completed recipe in the workflow could create a freezer entry automatically.

### 4.4 Planning

**Detailed design:** [Planning tab](design_docs/planning.md)

- **Purpose:** build a meal-prep plan for a prep window by selecting recipes, adjusting per-recipe portion counts, and see live whether the current pantry can cover it.
- **View:** all recipes (or a searchable subset — search by title/region/flavor) presented with **check marks** and a per-recipe **portion count input** (default: 1× base serving).
- **Behaviors:**
  - **Portion scaling.** Each recipe carries a **base serving count** (set when the recipe is authored). When a recipe is check-marked in a plan, the user specifies the number of **portions requested** (e.g., "3 servings"). All ingredient amounts are scaled linearly as `requested_portions / base_servings`. A portion adjustment panel lets the user change servings for each recipe on the fly.
  - **Check-marking recipes** accumulates their scaled ingredient requirements. The app **computes ingredient consumption from the fridge**: for every ingredient, it compares total scaled required vs. current fridge stock and shows the running remaining amount.
  - **Ingredient substitution fallback.** Recipes may declare valid substitution options for ingredients using generic terms (e.g., "chicken" → breasts OR thighs). The system uses the user's **preferred type** per ingredient family as the default. If the preferred type is out of stock but an alternative is available, the system falls back to the alternative and notes this in the coverage panel ("using chicken thighs as substitute for chicken breasts; preferred is insufficient").
  - A **live "running out / out" panel** appears as coverage breaks: it lists every ingredient that is out (or will run out), **and exactly how much more is needed to complete the plan** (deficit = required − on-hand, per ingredient). Substitutions in use are annotated.
  - **Finishing the plan** (an explicit "finish"/"build list" action):
    - if **all** ingredients are covered → notify the user **they're all set** (no shopping needed).
    - otherwise → **automatically build a new shopping list** from the deficits (§4.5), and the plan is saved as the active plan.
  - Plans are retained as artifacts (even if the UI initially exposes only one active plan — see D1), which supports the future multi-plan capability.

### 4.5 Shopping List

**Detailed design:** [Shopping List tab](design_docs/shopping-list.md)

- **Purpose:** the list of items needed to build the active plan — everything short after the coverage check.
- **Confirmed design:** the Shopping List tab always shows the list for the single active plan (D1). Simpler state, simpler mental model, and it matches the real workflow (one prep cycle at a time: plan → shop → cook → confirm). The data model (§6) already stores plans as separate objects, so the UI can gain multi-plan support later without rework.
- **View:** every item needed to build the plan, with amount and unit (optionally noting which recipe(s) it serves). Flat list with extensible grouping architecture — the data model supports grouping; the UI layer (possibly React-style) will evolve to dial in grouping visuals later.
- **Behaviors:**
  - **Easy download** of the list (clipboard copy as plain text/markdown — resolved, see Q9). Format is a flat plain-text list — CSV or other exports are lower priority.
  - **Check off items** as they're picked up while shopping.
  - **"Mark list complete"** action: confirms all items were found and purchased. Effect on data: **the purchased amounts are added to fridge stock** (merge per D2), and the list is marked complete.
  - **Out-of-stock handling** (an item wasn't found):
    - Problem to solve: with an ingredient unavailable, the remaining plan no longer fits what can actually be acquired. The app finds **the fewest recipes to cut** such that the *remaining* plan satisfies the available ingredients (deficits become zero given what was actually purchased + what's on hand).
    - Recommended approach (D3): compute a recommended cut set (smallest number of recipes; ties broken toward recipes that consume the most of the missing ingredient), **show it to the user with an option to choose different recipes to cut** — user-chosen sets are accepted if they still leave the scaled plan fully coverable (D3 validation: the overriding recipe must not exceed its own ingredient caps). The cut recipes are removed from the active plan (and can be re-added later, e.g., into a future plan).
    - After a cut, the shopping list updates to match the trimmed plan.
  - **Confirming completed recipes (post-shopping):** once shopping is done, the user works through the plan and **confirms each recipe as completed** (cooked/prepped). Each confirmation **deducts that recipe's ingredient amounts from fridge stock** (merge logic; a row hits zero and is effectively consumed). Once all confirmed recipes of the plan are done, the plan is complete. (Future, §9: a confirmed recipe can also seed a freezer entry once the Freezer tab is implemented.)

### 4.6 Nutrition

**Detailed design:** [Nutrition tab](design_docs/nutrition.md)

- **Purpose:** track what the user eats, monitor daily macro goals, and see how planned recipes contribute to nutrition — so pantry management doubles as a light food-log tool.
- **FoodLog entry:** for each meal, the user logs a meal (tied to a Recipe from the catalog or a quick-add arbitrary entry). Each entry records `consumption_date`, `portions`, and `mealPlanItemId` (optional — null if not tied to a plan). The app computes `macros_consumed` from the recipe's per-serving macros × portions.
- **MacroGoal:** stored in `UserPreferences`. The user sets daily targets for calories (kcal), protein (g), carbs (g), and fat (g).
- **Daily nutrition summary:** for each logged meal, a running total of the day (protein, carbs, fat, calories) compared against daily goals with a simple percentage bar.
- **Weekly nutrition tracking (P3 extension):** a week-strip view (Mon–Sun) showing per-day summaries; tapping a day expands to the Day Detail view (meal breakdown + daily totals vs goals). A "weekly check-in" reminder nudges the user to review the week and set goals for the next week.
- **Inventory connection logic:** once a meal is logged from a planned recipe, the app tracks which planned-recipe meals were actually consumed and uses this to inform future plan suggestions (what the user actually eats vs. what was planned). This data feeds the AI preference-learning loop (§3).

---

## 5. End-to-End Workflow

The full user journey, numbered:

1. **Stock the pantry.** Add ingredients to the Fridge tab (drop-down or new type + amount; units auto-converted, e.g., 2 lb chicken → grams).
2. **Build a plan.** On the Planning tab, browse/search all recipes and check-mark the ones to prep. For each checked recipe, adjust the **portions** (e.g., "3 servings" of a recipe whose base yield is 4 portions).
3. **Coverage check (live).** The app deducts the recipes' **scaled** ingredient requirements (portions scaled as `requested / base_servings`) from fridge stock, applying **ingredient substitution fallback** when preferred types are insufficient. The live panel shows which ingredients run out and **how much more of each is needed** to complete the plan; substitutions in use are annotated.
4. **Finish the plan.** All covered → user is notified **"you're all set."** Any deficit → the app **automatically builds the shopping list** from the deficits.
5. **Shop.** The user downloads the list, shops, and checks items off as found.
   - *If an item is not found:* the app proposes **the fewest recipes to cut** so the remaining plan is satisfiable with what's available; the user may accept the recommendation or **choose different recipes to cut** (must keep the scaled plan coverable — D3 validation). The list and plan update.
6. **Mark list complete.** Purchased amounts are **added to fridge stock**; the list is closed.
7. **Cook & confirm.** The user preps the planned recipes and **confirms each recipe as completed**; each confirmation **deducts that recipe's ingredients from stock**.
8. **Plan closed; cycle repeats.** (Future: confirmed recipes can also appear in the Freezer as completed recipes; the AI may already have suggested this whole loop, §9.)

---

## 6. Data Model Sketch


**Entity relationships and detailed field specs:** [Architecture](design_docs/architecture.md).  
Conceptual entities only — **no schema, no storage technology, no ORM commitment** is made here.

- **Ingredient** — the shared registry: canonical name, unit class (weight / volume / count), optional aliases (for matching), optional category (for list grouping), **substitutions** (list of substitute ingredient IDs — alternative ingredients that satisfy this ingredient in a recipe). Powers the Fridge add-drop-down, recipe ingredient references, and AI writes.
- **UserPreferences** — stored per user group/family: `preferred_type` mapping for each ingredient family (the user's default choice when a recipe accepts multiple variants, e.g., "chicken → breasts"). Used by the planning coverage check for substitution fallback when the preferred type is out of stock.
- **Recipe** — title, short description, region, flavor profiles (tags), **base_serving_count** (how many portions this recipe yields), full ingredient list (references to Ingredients + amount + unit + per-ingredient substitute options for this specific recipe context), steps/notes.
- **PantryStock** — rows of {Ingredient, amount in a canonical unit, location: fridge | freezer, timestamp}. The **Fridge tab** shows all location=fridge rows (raw ingredient stock). The **Freezer tab** shows location=freezer rows (prepped meal inventory). Fields: `creation_date` on freezer rows (date the item was made). Future: expiry date.
- **MealPlan** — label/timewindow, set of chosen Recipe ids, computed demand + coverage snapshot (cache of the planning math), status (draft → list built → shopping → in progress → complete | abandoned). Plans persist as objects even if the UI shows one active plan (D1).
- **ShoppingList** — belongs to a MealPlan; status (open → shopping → complete); the set of ShoppingListItems.
- **ShoppingListItem** — Ingredient, required amount + unit (reflects scaled requirements), the Recipe(s) that need it, checked (found/bought or cut-missing), notes (e.g., "not found → cut recipe X").
- **(Future) FrozenItem** — completed recipe (prepped meal) item: source Recipe reference, amount/portions, creation_date; the Freezer tab's entity.
- **MealPlanItem** — each item links a Recipe to a MealPlan with `requested_portions` (number of portions selected by the user); used for per-recipe scaling in coverage math.

---

## 7. Design Decisions (recommended defaults)

Where the request was "up for debate," the recommended default is recorded here with rationale and the alternative. **All open questions are now resolved** (see §8). D3 includes validation that user-chosen overrides still leave the scaled plan fully coverable within ingredient caps.

- **D1 — Shopping list UI: single active plan.** *Confirmed.* The workflow is one prep cycle at a time; one list = simple state, simple "mark complete" semantics, no cross-plan item attribution. *Alternative:* selectable list of built plans (deferred; data model already supports it). **[resolved — Q1]**
- **D2 — Fridge additions merge.** Adding an ingredient that already has stock increases the existing row rather than adding a duplicate. *Rationale:* the Fridge is "how much of X do I have", not "purchase history rows"; merging keeps the list simple and the coverage math correct. *Alternative:* separate rows with timestamps (useful later for expiry tracking). **[recommended, low risk]**
- **D3 — Out-of-stock: recommended cut set + user override.** The app computes the fewest recipes to cut and shows them, but lets the user pick different recipes (verified to keep the scaled plan fully coverable within ingredient caps). *Rationale:* pure automation may cut the recipe the user cares about most; a recommendation plus override is both agentic-friendly and user-friendly. *Alternative:* fully automatic cut (no override) or fully manual (no recommendation). **[resolved — Q2]**
- **D4 — Stock semantics.** Purchases add to stock at "mark list complete"; completed recipes deduct stock at confirmation. *Rationale:* this makes the whole loop self-consistent — stock always reflects reality after each lifecycle event, which is exactly what the AI needs to reason over. **[recommended — core invariant]**
- **D5 — Canonical units.** Store amounts in normalized units (g, ml, count); allow input/display in the user's natural units via the conversion function. *Rationale:* makes the planning math exact regardless of how amounts were entered (2 lb chicken = 907 g). **[recommended]**
- **D6 — Cut-set tie-breaking.** When several minimum cuts exist, prefer removing recipes that consume the most of the *missing* ingredient. *Rationale:* keeps recipes that barely touch the scarce ingredient in the plan. **Note:** planning coverage uses per-recipe scaling (§4.4); when the preferred ingredient runs out, substitution fallback is applied first, and remaining ties are broken by this rule. **[recommended]**
- **D7 — LAN access model (v1):** Simple configurable auth module — default allows any LAN device to access the UI (LAN trust), with the **AI API always token-authenticated**. Structured so it can be upgraded to stronger LAN auth (password/token) later if needed. *Rationale:* the app is mostly personal use; AI writes are mutations and must be authenticated and audited. **[recommended, see Q8]**

---

## 8. Open Questions (Resolved)

All questions have been resolved. User decisions are recorded below with cross-references to the updated sections.

- **Q1 [RESOLVED] Shopping list UX.** *User confirmed:* single active plan (D1). The one-plan workflow matches the real lifecycle (plan → shop → cook → confirm).
- **Q2 [RESOLVED] Out-of-stock override.** *User confirmed:* recommended cut set with user override, **with validation** that any user-chosen override still leaves the scaled plan fully coverable within ingredient caps. (D3)
- **Q3 [RESOLVED] Scope of the "Fridge" tab.** *User confirmed:* Fridge = all raw ingredients (not just refrigerated items). The Freezer tab is for prepped/cooked meal inventory, not frozen raw ingredients. Data model: PantryStock.location is `"fridge"` (ingredient stock) or `"freezer"` (prepared meal inventory). (§4.2, §4.3, §6)
- **Q4 [RESOLVED] Ingredient identity granularity.** *User reshaped:* each ingredient stays a separate entity, but the system supports **ingredient substitution**. Recipes can declare valid substitution options for generic ingredients. User has preference settings for a preferred type per ingredient family. If the preferred type is out of stock and an alternative is available, the system uses the alternative and notes this in the coverage panel. Data model additions: `Ingredient.substitutions`, `UserPreferences.preferred_type`, `RecipeIngredient.substitute_options`. (§4.4, §6)
- **Q5 [RESOLVED] First recipe data entry.** *User confirmed:* simple add-recipe UI with an expanding ingredient list (add/remove rows) and expanding step counter (add/remove steps). Recipe also captures base serving count. (§4.1)
- **Q6 [RESHAPED — not deferred]** *User confirmed:* portion scaling is a **core requirement** (moved from P6 to P2). When adding a recipe, the user inputs a **base serving count** (how many portions that recipe yields). When building a plan, the user adjusts how many portions they want per recipe (e.g., "3 servings" of a recipe that makes 4). All scaling is `requested_portions / base_servings`. Coverage math uses per-portion amounts. Plan UI shows portion count per recipe with input controls. Data model: `Recipe.base_serving_count`, `MealPlanItem.requested_portions`. (§4.4, §5, §6, §9)
- **Q7 [RESHAPED] Expiry dates on stock.** User confirmed: create **creation_date** on frozen items (date the meal-prep item was made). Defer expiry dates; physical tracking is acceptable. The Freezer tab stores prepped meal inventory, not frozen raw ingredients. (§4.3)
- **Q8 [RESHAPED] LAN UI authentication.** User confirmed: simple configurable auth module — LAN auth is a module structured so it can be upgraded later to stronger auth. Default is no auth (LAN trust), as in D7. AI API remains token-authenticated. (§7 D7)
- **Q9 [RESOLVED] Shopping list download format.** *User confirmed:* clipboard copy as plain text/markdown for v1. CSV and other exports are lower priority. (§4.5)
- **Q10 [RESOLVED] Shopping list organization.** *User confirmed:* flat list as default, but plan the UI so grouping/visuals can be dialed in later. The data model already supports grouping; the UI layer (possibly React-style) will evolve. (§4.5)

---

## 9. Roadmap & Future Extensions

| Phase | Scope |
| --- | --- |
| **P0 (now)** | This design document; resolve §8 open questions with the user. |
| **P1** | Choose the tech stack (per §10 considerations) and set up repo tooling (build/test/lint — then update `AGENTS.md`). |
| **P2 — Core MVP** | Recipes tab (catalog + detail + add flow with expanding list/step counter; base serving count), Fridge tab (stock list, add flow, unit conversion), Planning tab (check-marks, per-recipe portion adjustment, live coverage math with substitution fallback, finish → "all set" or auto-list), Shopping List tab (single active plan, clipboard copy, check-off, mark complete → stock adds, confirm-completed-recipes → stock deducts). |
| **P3** | Out-of-stock handling (minimum cut-set per D3/+user override with D3 validation + override UI, tie-breaking per D6), plan re-editing, Freezer tab (prepped meal inventory with creation_date tracking), ingredient substitution management (preferences + recipe-level options). |
| **P4 — AI surface** | Stable documented read/write API, token auth, audit log of AI changes visible in UI; AI server can add recipes/ingredients and adjust lists (§3). |
| **P5** | Multi-plan shopping list (Option B, §4.5), expiry dates & rotation (deferred; physical tracking per Q7 reshaped), AI-suggested plans (fit-to-stock, use-it-before-expiry), ingredient alias management, backup/restore tooling. |

The user has explicitly said the workflow will keep growing — this document is expected to be revised as decisions land and the roadmap phases ship.

---

## 10. Tech Stack (intentionally unchosen — considerations)

**Deliberately undecided.** The stack is a later step (P1). The constraints and considerations any choice must satisfy:

- **Resident service on a home server** — a long-running process that starts on boot, auto-restarts on crash, and is trivially supervised and logged.
- **LAN web delivery** — a browser-based UI (responsive, works on phone + laptop) served over the local network; no app stores, no cloud.
- **Durable local persistence** — recipes, stock, plans, and lists must survive restarts; simple backup/restore story without cloud infrastructure.
- **Machine-readable API** — stable read + write endpoints with token auth for the AI server (§3), since the AI integration is a design goal from day one; breaking API drift should be avoided.
- **Local AI connectivity** — the app may call the local AI server (for suggestions), and the AI server will call this app's API; both are LAN peers only.
- **No internet dependency at runtime.**
- **Simplicity** — one repo, minimal moving parts; a solo maintainer (the user) must be able to operate and fix it easily.
- **Easy unit-conversion support** — the conversion function (§4.2) should be straightforward to implement/maintain.

No framework, language, database, or process supervisor is chosen or implied by this document.
