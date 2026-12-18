# Architecture — Mise En Place

> **Scope:** High-level system architecture. Concepts only — no framework or language commitments (per P1, P1 has not been executed yet).

---

## 1. System Overview

Mise En Place is a **single-user, single-server, LAN-delivered web application**. One person runs it from their home server; devices on the local network access the UI via a browser. A separate local AI server is a peer — it reads and writes pantry data via a documented API but is not a dependency for core functionality.

**Key constraints:**
- No internet required at runtime.
- Single owner — no accounts, no multi-tenant isolation.
- Data must survive server restarts (local disk persistence).
- Must be operable by a solo maintainer.

---

## 2. C4 Context Diagram (Textual)

```
┌─────────────────────────────────────────────────┐
│  Home network (user's LAN)                      │
│                                                 │
│  ┌──────────────┐     ┌──────────────────┐     │
│  │   Browser    │ HTTP│   Mise En Place   │     │
│  │  (LAN user   │◄────│   App Server      │     │
│  │   devices)   │     │                   │     │
│  │  phone,      │     │                   │     │
│  │  laptop,     │     │  ┌────────────┐   │     │
│  │  tablet      │     │  │  Data Store │   │     │
│  └──────────────┘     │  │  (local    │   │     │
│       ▲              │  │  disk file) │   │     │
│       │ (optional)   │  └────────────┘   │     │
│       │              │                   │     │
│  ┌──────────────┐     │  ┌────────────┐   │     │
│  │   AI Server  │ HTTP│  │  Audit Log │   │     │
│  │  (local LLM   │◄───│  │            │   │     │
│  │  or agent)   │     │  └────────────┘   │     │
│  └──────────────┘     └──────────────────┘     │
│                                                 │
└─────────────────────────────────────────────────┘
```

**Relationships:**
- Any device on LAN → Browser → App Server (HTTP, port configurable, no cloud).
- App Server ↔ Data Store (local disk — file-based or embedded SQL; technology TBD, per P1).
- App Server ↔ Audit Log (append-only records, stored in the data store alongside application data).
- AI Server → App Server (HTTP, bearer token auth, LAN network only).

---

## 3. Container-Level View

```
┌─────────────────────────────────────────────────────────────────┐
│                       App Server (1 process)                    │
│                                                                 │
│  ┌───────────────────┐    ┌─────────────────────┐             │
│  │  HTTP Server       │    │  Business Logic     │             │
│  │  - Serves static   │    │  Layer              │             │
│  │    web UI files    │    │  - Recipe CRUD      │             │
│  │  - Handles API     │    │  - Stock CRUD       │             │
│  │    requests        │    │  - Plan coverage    │             │
│  │    (both UI + API) │    │  - Shopping list    │             │
│  └────────┬──────────┘    │  - Nutrition log    │             │
│           │               │  - Out-of-stock cut │             │
│           │               └────────┬────────────┘             │
│           │                        │                           │
│  ┌────────┴──────────┐    ┌────────┴────────────┐             │
│  │  API Layer         │    │  Domain Services    │             │
│  │  - Public API      │    │  - Coverage engine  │             │
│  │    (token-auth)   │    │  - Cut-set solver   │             │
│  │  - UI handler      │    │  - Unit convertor   │             │
│  │    (non-auth)     │    │  - Macro calculator │             │
│  └────────┬──────────┘    └────────┬────────────┘             │
└───────────┼────────────────────────┼──────────────────────────┘
            │                         │
┌───────────┴──────────────┐  ┌──────┴──────────────┐
│   Data Store             │  │   Audit Log          │
│   (embedded DB or file)  │  │   (append-only log   │
│                          │  │   entries)           │
└──────────────────────────┘  └──────────────────────┘
```

**Layer responsibilities:**

| Layer | Concerns |
|---|---|
| **HTTP Server** | Router for both UI pages (serve static HTML/CSS/JS + server-rendered HTML) and API endpoints (JSON). Handles request parsing, response formatting. |
| **API Layer** | Public endpoints (LAN access, no auth required), API endpoints (token-authed Bearer token). Middleware performs auth check. |
| **Domain Services** | Pure business logic with no framework dependencies: coverage math, unit conversion, cut-set algorithm, macro calculation. These can be unit-tested independently. |
| **Data Store** | Persistent storage — records survive server restarts. Format TBD (file-based JSON, SQLite, or embedded key-value — a P1 decision). |

---

## 4. AI Server Interface Concept (API Surface)

The AI server interacts with the **API Layer** only — it never talks to the data store or the UI directly.

**What the AI can do:**

| Direction | Operations |
|---|---|
| **Read** | List/search recipes, get recipe detail, list pantry stock (fridge/freezer), read plan state (draft/in-progress/completed), read shopping list items |
| **Write** | Create recipes, update recipes, add/modify pantry stock, modify active plan (add/remove/replace items) |
| **Audit** | All mutations are logged (who/what, what changed, when). The UI exposes this log. |

**The AI server does NOT need access to:**
- Nutrition logs (purely personal/consumer-level; the AI wouldn't act on this).
- User preferences (except read, which the AI would use for personalization — future).

---

## 5. Data Store Concept

### 5.1 What must be persisted

All data described in the **Data Model Sketch** (§6 of README) must be durable:

- Recipes (all fields)
- Ingredient registry (Ingredients + aliases + substitutions)
- UserPreferences (preferred_type mappings, daily_macro_goal)
- PantryStock (fridge + freezer locations)
- MealPlan (active plan + historical plans)
- MealPlanItem (per-plan recipe selections)
- ShoppingList + ShoppingListItem
- FoodLog (nutrition entries)
- FrozenItem (prepped meals)
- AuditLog (mutable audit trail)

### 5.2 Failure model

| Failure | Consequence | Recovery |
|---|---|---|
| App process crashes | Lost in-flight data only; disk data is committed on each transaction | Restart process — no data loss |
| Disk full | Cannot persist new writes; reads still work | Free disk space; system resumes writes |
| Server reboot | In-memory state resets; disk data persists | On start, read disk state into memory |

**No replication, no clustering.** Single-server by design. Backups are a P5 concern.

---

## 6. UI Architecture Concept

### 6.1 SPA vs. traditional

The UI must support interactive views (weekly strip, per-day detail, week-strip navigation, inline editing) that are awkward with pure server-rendered HTML. A **single-page application (SPA)** approach is strongly implied, at least for views that need client-side state management (planning, nutrition, shopping).

**Approach A (simple):** Server-rendered HTML pages with HTTP page navigation. Each tab = a server page. Simple but requires a full page load for every navigation.

**Approach B (SPA):** A lightweight SPA framework (React, Svelte, or similar) renders all UI from one shell with client-side routing. State lives in the browser; the server is a JSON API. The Nutrition tab's week-strip + day-detail + weekly summary is a natural fit for a client-side state machine.

**Recommendation (uncommitted):** Approach B for UIs with interactive state (Planning, Nutrition, Shopping); Approach A or hybrid for simple read-only views (Recipe catalog can be server-rendered with SPA detail pages).

### 6.2 State management

- **Planning state** — client-side: user toggles checkmarks, adjusts portions, sees live coverage. Server syncs on plan save, but live interactions are local-first.
- **Stock state** — server-of-truth; client polls or websocket-pushes when it changes (e.g., after "mark list complete").
- **Nutrition state** — per-day / weekly aggregation; computed client-side from logged entries.

### 6.3 Frontend architecture (React-style components)

The UI is composed of reusable components:
- `RecipeCard` — recipe summary card (title, tags, short desc)
- `MacroBar` — progress bar + numeric display (used in Nutrition)
- `CutSetPanel` — proposed cuts + accept/override UI (used in Planning/Shopping)
- `CoveragePanel` — per-ingredient comparison (needed, plan detail)
- `ShoppingListCheckbox` — check-off + serving hint + "couldn't find" action

Components are independent of the server implementation — they receive data via props and make API calls via a lightweight HTTP client.

---

## 7. Deployment Topology

```
┌───────────────────────────────────────┐
│  Home Server                          │
│                                       │
│  systemd / supervisord (process       │
│  supervisor — starts app on boot,     │
│  restarts on crash)                   │
│                                       │
│  MiseEnPlace App (port configurable,  │
│  default TBD)                         │
│       └── Data Store (local dir,     │
│           file format TBD)            │
│                                       │
│  AI Server (separate process on same  │
│  host or another LAN host) — talks    │
│  to the app's /api/ endpoints.        │
└───────────────────────────────────────┘
```

**Details:**
- **Process supervision:** The app must auto-restart on crash — a `systemd` service file, `supervisord`, or equivalent. Startup script should listen on a configured port, logging to stdout/stderr.
- **Network address:** Binding to all LAN interfaces (`0.0.0.0`) so devices on the home network can reach it. A config file or env var sets the port.
- **No reverse proxy needed** (but supported). The app owns its HTTP server directly.
- **No cloud dependencies.** All data, config, and logic is local.

---

## 8. Security Boundaries

```
┌────────────────────────────────────────────────────────┐
│  LAN Trust Zone (no auth required)                     │
│  ┌──────────────┐      ┌──────────────────┐           │
│  │  Browser     │ HTTP│  App Server       │           │
│  │  (any device │─────►│  UI endpoints    │           │
│  │   on LAN)    │      │  (read/write UI) │           │
│  └──────────────┘      └──────┬───────────┘           │
│                               │                        │
│  ┌────────────────────────────┼──────────────────┐    │
│  │  AI Token Auth Zone        │                   │    │
│  │  ┌──────────────┐  Bearer│  App Server       │    │
│  │  │  AI Server   ││Token │  API endpoints    │    │
│  │  │  (LAN peer)  │───────►│  (token-auth,     │    │
│  │  └──────────────┘       │   audit log)       │    │
│  └─────────────────────────┴───────────────────┘    │
└────────────────────────────────────────────────────────┘
```

### 8.1 LAN Trust Zone (UI endpoints)

- No authentication required.
- Rationale: single-user personal app, mostly personal use.
- Can be upgraded to LAN auth (password/token) later (D7).

### 8.2 AI Token Auth Zone (API endpoints)

- Bearer token required in `Authorization: Bearer <token>` header for all `/api/*` endpoints.
- Token is configured in server config (env var or config file).
- Invalid/missing token → `401 Unauthorized`.
- All operations via the API are recorded in the audit log.

### 8.3 Boundary summary

| Access type | Auth | Audit logged | Notes |
|---|---|---|---|
| UI (browser) | None (LAN trust) | No (user actions are tracked via plan state) | Direct browser → app |
| API (AI server) | Bearer token | Yes | Token configured at deploy time |
| Admin (future) | TBD | Yes | P5 — backup/restore, config management |

---

## 9. Cross-Document References

Detailed design docs for each subsystem live in this directory:

- Recipes: [recipes.md](recipes.md)
- Fridge / Stock: [fridge.md](fridge.md)
- Freezer: [food-freezer.md](food-freezer.md)
- Planning / Coverage / Cut-set: [planning.md](planning.md)
- Shopping List / Out-of-stock: [shopping-list.md](shopping-list.md)
- Nutrition / Macro tracking: [nutrition.md](nutrition.md)
- API surface: [api.md](api.md)
- AI Integration: [ai-integration.md](ai-integration.md)

For entity-level field definitions, see the Data Model Sketch in the [README](../README.md#6-data-model-sketch).
