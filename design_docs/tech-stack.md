# Tech Stack Specification — Mise En Place

> **Status:** Selected and implemented (P1).

---

## 1. Selected Stack

| Layer | Choice | Specific Tooling |
|---|---|---|
| **Backend** | Go 1.23+ | `chi` (router), `go-sql-driver/mysql`, `sqlc`, `goose` |
| **Frontend** | SvelteKit 2+ | Svelte 5 Runes, Vite, Tailwind CSS |
| **Database** | MariaDB 11.x | `mariadb` (SQL driver) |
| **Deployment** | Linux | Single Go binary embedding frontend (`go:embed`), `systemd` |

---

## 2. Rationale

- **Low Compute Footprint:** Go compiles to a single static binary with a ~15 MB memory footprint, minimizing host OS consumption.
- **Real SPA UX:** Svelte 5's reactive compiler provides butter-smooth DOM updates (essential for the Nutrition week-strip and Planning coverage panels) without React-style virtual DOM overhead.
- **Zero Runtime DB Friction:** `sqlc` generates strongly-typed Go code directly from hand-written SQL. The compiler catches schema mismatches at build time.
- **Unified Deployment:** A single Go binary serves both the JSON API and the SvelteKit static UI, simplifying `systemd` configuration and network topology.
- **Low Learning Curve:** Svelte's syntax (`$state`, `$derived`) is highly accessible for developers coming from React, while Go's strict conventions ensure a clean, maintainable backend.

---

## 3. Project Structure & Flow

```
[Client Browser (LAN)]
        │
        ▼ HTTP
[Mise En Place Go Binary (1 process, 1 port)]
        │
        ├── Serves SvelteKit static assets (HTML, JS, CSS)
        ├── Serves JSON API endpoints (e.g., /api/recipes, /api/plans/...)
        ├── Runs pure Go domain logic (coverage math, cut-set)
        └── Connects to MariaDB via `sqlc` generated code
```

## 4. Dev Workflow

- **Go:** `air` for hot-reloading the backend server.
- **SvelteKit:** `npm run dev` for hot-reloading the frontend.
- **Integration:** Vite proxies `/api/*` requests to the local Go port during development.
