# Mise En Place

**Status:** P2 in progress — first build being assembled.  
**Last updated:** 2026-12-18

A quick, self-hosted app for tracking your pantry, building meal-prep plans from your recipes, and generating shopping lists for whatever the plan needs — so you shop less, prep smarter, and waste less food.

Mise En Place (French for *"everything in its place"*) is a single-user web application rooted in a simple idea: if you know exactly what you have, what you want to cook, and what you're missing, grocery runs and food waste both go down.

**See [`design_docs/`](design_docs/) for detailed design specifications of each tab.**

---

## Table of Contents

- [1. Overview & Goals](#1-overview--goals)
- [2. Deployment](#2-deployment)
- [3. AI Integration](#3-ai-integration)
- [4. Information Architecture](#4-information-architecture)
  - [4.1 Recipes](#41-recipes)
  - [4.2 Fridge](#42-fridge)
  - [4.3 Freezer](#43-freezer)
  - [4.4 Planning](#44-planning)
  - [4.5 Shopping List](#45-shopping-list)
  - [4.6 Nutrition](#46-nutrition)
- [5. End-to-End Workflow](#5-end-to-end-workflow)
- [6. Data Model](#6-data-model)
- [7. Design Decisions](#7-design-decisions)
- [8. Roadmap](#8-roadmap)
- [9. Tech Stack](#9-tech-stack)

---

## 1. Overview & Goals

Mise En Place is a single-user (one household) web application for:

1. **Pantry tracking** — knowing what raw ingredients are on hand (Fridge tab), with amounts and unit conversion.
2. **Meal-prep planning** — selecting recipes to prepare over a prep window and computing live whether the pantry covers the plan (Planning tab).
3. **Shopping lists** — automatically generating and working shopping lists for whatever the plan needs (Shopping List tab).
4. **Reducing food waste** — shopping only for what's missing relative to the actual plan.
5. **Agentic tracking** — letting a local AI server read and modify app data (recipes, ingredients, lists).

### Non-goals (for now)

- Multi-user / multi-household support, accounts, or social features.
- Mobile native apps — browser access on LAN devices is the target.
- Cloud services of any kind.

---

## 2. Deployment

- The app runs as a **single Go binary** on the user's home server (Linux, systemd-supervised).
- It serves **both** a static SPA (SvelteKit, rendered as static HTML/JS/CSS) **and** a JSON API (`/api/*`) over one port.
- It **serves a web UI over the local network**. Any LAN device can open the site — no install, no cloud.
- Data lives on the server (MariaDB). Backups/restore are a design consideration, not yet implemented.
- **No internet dependency.** The app does not require or depend on cloud APIs.

---

## 3. AI Integration

The user operates their own local AI server. The goal is a **bidirectional, machine-readable surface** so that AI can act on the pantry the same way a person can through the UI:

- **AI reads:** pantry stock (fridge/freezer), recipe catalog, plan state, shopping lists.
- **AI writes (the agentic goal):** AI can modify any user-modifiable content — add/expand recipes, add ingredients to the fridge, add items to shopping lists, manage pantry state.
- **Design surface:** a stable REST API with:
  - Read endpoints for all data.
  - Write/ingest endpoints for the mutations above.
  - **Token-based auth** for the AI API (Bearer token via `Authorization` header).
  - **Audit trail** (`audit_log` table) recording AI-initiated changes (who/what changed what, and when).
- **API stability:** the API is effectively a product dependency of the AI server — breaking changes should be avoided once the AI side starts relying on it.

---

## 4. Information Architecture

The web UI has six tabs: **Recipes · Fridge · Freezer · Planning · Shopping List · Nutrition**.

### 4.1 Recipes

**Detailed design:** [Recipes tab](design_docs/recipes.md)

- **Purpose:** the catalog of all recipes. Everything else is built from this catalog.
- **Data per recipe:** title, short description, region, flavor profiles (tags), base serving count, ingredient list with amounts and units, steps/notes.
- **Add/edit/delete** recipes manually (and in the future via AI).
- The ingredient list is the authoritative source for amounts in the planning coverage math (see §4.4).
- Recipes carry **substitute options** per ingredient (e.g., "chicken" → breasts OR thighs).

### 4.2 Fridge

**Detailed design:** [Fridge tab](design_docs/fridge.md)

- **Purpose:** ingredient inventory — all raw ingredients (produce, meats, grains, oils, spices, etc.) with **amounts**.
- View: a simple list with amounts.
- Add flow: preselected drop-down of known ingredients → one-tap select → enter amount. Ability to add new ingredient types registers into the shared registry.
- **Merge behavior:** adding an ingredient already in stock increases the existing row (amounts accumulate) rather than creating a duplicate row.
- **Unit conversion:** amounts are stored in normalized units (g, ml, count). The app converts input/display units automatically (e.g., 2 lb → 907 g). Ingredients carry a unit class (weight / volume / count) so conversions only apply within a type.
- **Remove/consume** amounts (manual adjustment) or driven by the workflow (§5: purchases add stock; completed recipes deduct stock).

### 4.3 Freezer

**Detailed design:** [Freezer tab](design_docs/food-freezer.md)

- **Purpose:** tracks **prepped/cooked meal inventory** — completed recipes that have been portioned and frozen. Distinct from the Fridge tab (raw ingredients only).
- **Data:** source recipe, portions, creation date. Location is `"freezer"`.
- **Behaviors:** list frozen items; mark an item as consumed; confirmed recipes can seed freezer entries.

### 4.4 Planning

**Detailed design:** [Planning tab](design_docs/planning.md)

- **Purpose:** build a meal-prep plan for a prep window by selecting recipes, adjusting portions, and seeing live whether the pantry covers it.
- **Portion scaling:** each recipe has a base serving count. Portioned amount scales as `requested_portions / base_servings`. Coverage math is per-portion.
- **Live coverage panel:** compares scaled ingredient requirements against current stock. Lists ingredients that run out and **how much more is needed** (deficit per ingredient). Substitutions in use are annotated.
- **Finishing the plan:** all covered → "you're all set." Any deficit → auto-builds a shopping list from the deficits.
- **Substitution fallback:** if the preferred ingredient type is insufficient, the system falls back to alternatives and notes this in the coverage panel.

### 4.5 Shopping List

**Detailed design:** [Shopping List tab](design_docs/shopping-list.md)

- **Purpose:** the list of items needed to build the active plan — everything short after the coverage check.
- **View:** flat list of items needed, with amount, unit, and recipe references.
- **Behaviors:**
  - Clipboard copy as plain-text/markdown.
  - Check off items as found while shopping.
  - **"Mark list complete":** purchased amounts merged to fridge stock; list marked complete.
  - **Out-of-stock handling (D3):** computes a recommended cut set (fewest recipes to remove so the remaining plan is satisfiable); user can override with different recipes (validated to keep the plan coverable within ingredient caps).
  - **Confirm completed recipes:** each confirmation deducts that recipe's ingredients from stock (merge logic). Once all confirmed, the plan is complete.

### 4.6 Nutrition

**Detailed design:** [Nutrition tab](design_docs/nutrition.md)

- **Purpose:** track what the user eats, monitor daily macro goals, and see how planned recipes contribute to nutrition.
- **Food log:** per-meal entries tied to a recipe (or arbitrary quick-add) with consumption date, portions, and computed macros.
- **Daily summary:** protein, carbs, fat, calories vs goals with percentage bars.
- **Weekly view (P3 extension):** Mon–Sun strip with per-day summaries.

---

## 5. End-to-End Workflow

1. **Stock the pantry.** Add ingredients to the Fridge tab (drop-down or new type + amount; units auto-converted).
2. **Build a plan.** On the Planning tab, browse/search all recipes, check-mark which to prep, adjust portions per recipe.
3. **Coverage check (live).** The app deducts scaled ingredient requirements from fridge stock, applying substitution fallback when preferred types are insufficient. Shows which ingredients are out and how much more is needed.
4. **Finish the plan.** All covered → "you're all set." Any deficit → auto-builds a shopping list from the deficits.
5. **Shop.** Download the list, shop, check items off. *If an item not found:* app proposes the fewest recipes to cut; the user may choose different recipes (validated to keep the scaled plan coverable).
6. **Mark list complete.** Purchased amounts added to fridge stock; list closed.
7. **Cook & confirm.** Preps the planned recipes and confirms each as completed; each confirmation deducts that recipe's ingredients from stock.
8. **Plan closed; cycle repeats.** (Future: confirmed recipes appear in the Freezer.)

---

## 6. Data Model

| Entity | Purpose |
|---|---|
| **Ingredient** | Shared registry: canonical name, unit class, aliases, category, **substitutions** (alternative ingredient IDs). |
| **Recipe** | Title, short description, region, flavor profiles, base_serving_count, ingredient list with amounts/units/substitute options, steps/notes. |
| **PantryStock** | `{Ingredient, amount (canonical unit), location: fridge or freezer, creation_date}`. Fridge tab = fridge rows. Freezer tab = freezer rows. |
| **MealPlan** | Label/timewindow, set of chosen Recipe IDs (via MealPlanItem), status (`draft → list_built → shopping → in_progress → complete | abandoned`). |
| **MealPlanItem** | Links a Recipe to a MealPlan with `requested_portions`. |
| **ShoppingList** | Belongs to a MealPlan; status (`open → shopping → complete`). |
| **ShoppingListItem** | `{Ingredient, required amount + unit, recipe references, checked, notes}`. |
| **FrozenItem** | Completed recipe item: source Recipe, portions, creation_date. Freezer tab entity. |
| **FoodLog** | Consumption entry: recipe, consumption_date, portions, macros_consumed. |
| **NutritionPreset** | `preferred_type` mapping per ingredient family; daily macro goal. |
| **AuditLog** | `{action, entity_type, entity_id, payload JSON, performed_by, occurred_at}` — append-only audit trail for AI and user changes. |

---

## 7. Design Decisions

All decisions are confirmed unless marked "future".

- **D1 — Shopping list UI: single active plan.** *(Confirmed. The workflow is one prep cycle at a time; one list = simple state.)*
- **D2 — Fridge additions merge.** *(Adding an ingredient already in stock increases the existing row.)*
- **D3 — Out-of-stock: recommended cut set + user override.** *(App computes the fewest recipes to cut and shows them; user can override, validated to keep the scaled plan coverable within ingredient caps.)*
- **D4 — Stock semantics.** *(Purchases add stock at mark-complete; completed recipes deduct stock at confirmation.)*
- **D5 — Canonical units.** *(Store in normalized units; input/display in user's natural units via conversion.)*
- **D6 — Cut-set tie-breaking.** *(Prefer removing recipes that consume the most of the missing ingredient.)*
- **D7 — LAN access model (v1).** *(No LAN auth by default — LAN trust. AI API always token-authenticated. Structured for future upgrade.)*
- **D8 — Ingredient substitution.** *(Recipes declare valid substitute options. User preference settings define preferred type per ingredient family. System uses substitution fallback in coverage math when preferred type is out of stock.)*

---

## 8. Roadmap

| Phase | Scope |
|---|---|
| **P0** | Design document + resolve open questions. ✅ Complete (2026-12-17). |
| **P1** | Choose tech stack, set up repo tooling (build/test/lint). ✅ Complete (2026-12-17). |
| **P2 — Core MVP** | ✅ _In progress._ Recipes + Fridge CRUD (API + UI), Planning check-marks + portion adjustment, Shopping List CRUD, DB connection to remote MariaDB. |
| **P3** | Out-of-stock handling (cut-set per D3/+user override), plan re-editing, Freezer tab, ingredient substitution management. |
| **P4 — AI surface** | Stable documented read/write API, token auth, audit log of AI changes visible in UI; AI server can add recipes/ingredients/jlists. |
| **P5** | Multi-plan shopping, ingredient alias management, backup/restore tooling. |
| **P6+** | Weekly nutrition tracking, AI-suggested plans, expiry dates & rotation. |

---

## 9. Tech Stack

| Layer | Choice | Tooling |
|---|---|---|
| **Backend** | Go | Go 1.27, chi v5 (router), `go-sql-driver/mysql`, `sqlc`, `goose/v3` |
| **Frontend** | SvelteKit | Svelte 5 Runes, Vite, Tailwind CSS, SvelteKit adapter-static |
| **Database** | MariaDB | MariaDB 11.x, `mariadb` CLI (driver via Go mysql) |
| **Deployment** | Linux | Single Go binary (`go:embed` frontend assets), systemd supervision |

**Rationale:**

- **Low compute footprint:** Go compiles to a single static binary (~15 MB memory).
- **Zero runtime DB overhead:** `sqlc` generates strongly-typed Go code from SQL — schema mismatches are compile errors.
- **Unified deploy:** A single Go binary serves both the SPA and JSON API on one port, one process.
- **Low learning curve:** Svelte 5 syntax (`$state`, `$derived`) is familiar from React/vanilla JS.

---

*The user has explicitly said the workflow will keep growing — this document is expected to be revised as decisions land and the roadmap phases ship.*
