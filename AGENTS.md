# AGENTS.md — Mise En Place

Instructions for AI agents and human contributors working in this repository.

## Project purpose

Mise En Place is a self-hosted, single-user web app for tracking a home pantry (raw ingredients with amounts), building meal-prep plans from a recipe catalog, and generating/working shopping lists for plan gaps — with the long-term goal of agentic pantry management via the user's own AI server.

## Current status

- **Design phase (P1 complete). P2 scaffolding pending user approval.**
- `README.md` is the design document and the source of truth for requirements, recommended design decisions, and open questions. Keep it current: when an open question is resolved, record the decision there.
- `design_docs/` contains detailed design specifications for each tab.
- `docs/` contains coding standards and testing conventions.
- Tech stack: **Go** (chi router), **SvelteKit 2+** (Svelte 5 Runes, Tailwind CSS), **MariaDB 11.x**.

---

## Git Workflow

- All agent work happens on the **`agent` branch**. Never commit to `main`.
- The user handles all branch merges to `main`.
- Agents may **not** modify `AGENTS.md` directly — only the orchestrator root agent may update it.
- Every agent task that produces file changes must include the git commit hash in the agent log entry.
- Regular commit cadence: at minimum, at the end of each successful agent task.
- Git permissions are narrowly scoped: status, add, diff, show, log, branch, blame, annotate, remote only. No force-push, branch deletion, merge, or push tags — user handles those.

---

## Agentic Workflow

Every actionable task (bug fix, feature, refactoring, or scaffolding step) runs through the **full PLC → Dev → Test → Review pipeline**. No phase may be skipped, regardless of change size.

### Phase 0: Planning (Planner subagent)

The Planner investigates the request, inspects relevant source files, identifies all affected components and dependencies, and produces:

- A concrete implementation plan (ordered steps for the Developer).
- Acceptance criteria that are independently verifiable.
- A test plan describing what the Tester must verify.
- An estimated list of affected files.
- Identified risks and edge cases.

The Planner **does not** modify code.

### Phase 1: Implementation (Developer subagent)

The Developer reads the Planner's plan, inspects the actual source files, and implements the changes. The Developer must:

- Follow existing architecture, conventions, and coding standards.
- Run the project's build system after changes (`go build ./...` for Go, `npm run build` for SvelteKit).
- Correct any compilation errors before declaring the task complete.
- Report the commands executed, their outcomes, and all files changed.
- Commit changes to the `agent` branch.

### Phase 2: Independent Testing (Tester subagent)

The Tester **independently** runs the build, tests, linting, and type checks — regardless of whether the Developer reports success. The Tester:

- Verifies every acceptance criterion against the actual code.
- Runs relevant automated tests (unit, integration, E2E if applicable).
- Reports exact commands, actual outcomes, and any criteria that could not be verified.
- Returns a verdict: **PASS**, **FAIL**, or **PARTIAL**.
- Does **not** modify implementation files or change tests to make verification pass.

### Phase 3: Independent Review (Reviewer subagent)

The Reviewer independently examines the actual implementation and diff. The Reviewer:

- Checks for functional defects, regressions, edge cases, security concerns, and maintainability issues.
- Compares the implementation against the original request and acceptance criteria.
- Reports findings with file references and severity.
- Returns a verdict: **APPROVE**, **REQUEST CHANGES**, or **NEEDS CONTEXT**.

### Correction Loop

If the Tester reports **FAIL** or the Reviewer returns **REQUEST CHANGES**:

1. Collect the specific findings.
2. Send findings back to the Developer with evidence.
3. Require corrections to the underlying defects.
4. Have the Tester rerun the affected checks.
5. Have the Reviewer reexamine the corrected changes.
6. Repeat until the Tester passes **and** the Reviewer explicitly approves.

No arbitrary iteration limits. Do not stop once the code merely compiles.

---

## Coding Standards & Review Policy

> **Mandate:** Every code change is evaluated against **human readability** and **efficiency**. See [docs/coding-standards.md](docs/coding-standards.md) for the full language-specific conventions, code examples, and review checklist.

A change must pass **both** readability and efficiency criteria — or the feature is pushed to a later phase.

### Readability criteria (high-level)

- Variable and function names clearly indicate purpose.
- Code is organized in logical sections with comments where needed.
- Error messages are human-readable and actionable.
- Functions are short (preferably under 50 lines) with single responsibilities.
- The same logic appears once (DRY), not duplicated across files.
- Interfaces are minimal — one method where possible, not more.

### Efficiency criteria (high-level)

- Database queries use prepared statements (via `sqlc`), not string concatenation.
- HTTP handlers parse and validate requests before passing to domain logic.
- No unnecessary allocations in hot paths (loops, repeated queries).
- File I/O is buffered; network calls are not made inside loops.
- JSON marshaling uses `omitempty` where appropriate to keep payloads lean.

The **Reviewer** evaluates both criteria on every commit using the 10-item checklist in [docs/coding-standards.md §5](docs/coding-standards.md).

---

## Testing Process

All testing is fully autonomous — no human intervention required. The Tester has end-to-end authority to set up databases, run tests, verify behavior, and tear down. See [docs/testing-process.md](docs/testing-process.md) for:

- Go table-driven testing conventions.
- API endpoint test matrices (auth-required vs. LAN-trust).
- SvelteKit Vitest/Playwright testing.
- MariaDB test environment setup (DB_CONNECT, test DB isolation, seed data, teardown).
- 7-gate CI-like quality sequence (build → vet → test → lint → integration → API contract → end-to-end).
- Phase-by-phase coverage targets (P2 through P4+).

---

## Agent Capabilities & Installed Tools

This section defines what each agent type can and cannot do, plus the available tool ecosystem.

### Subagent permissions

| Agent | Edit files | Run subagents | Run shell | Modify AGENTS.md |
|---|---|---|---|---|
| Orchestrator (root) | Yes | Yes (planner, developer, tester, reviewer) | Yes | **Yes** (orchestrator only) |
| Planner | No | Yes (grep, glob, read, shell, question) | Yes | **No** |
| Developer | Yes | No (may use grep, glob, read, shell) | Yes | **No** |
| Tester **denied** | No | Yes (grep, glob, read, shell) | Yes | **No** |
| Reviewer **denied** | No | Yes (grep, glob, read, shell) | No | **No** |

> **Note:** Agent types marked with `**denied**` have their edit and subagent permissions explicitly denied in their configuration (`effect: deny`). The Tester and Reviewer may only inspect and report.

### Shell-accessible tool commands

| Tool | Command | Status | Notes |
|---|---|---|---|
| Git (all scoped ops) | `git <status/add/diff/show/log/branch/blame/annotate/remote>` | **Available** | No force-push, merge, branch deletion, push tags |
| Go build | `go build ./...` | **Available** | Requires `go.mod` (P2 creates it) |
| Go vet | `go vet ./...` | **Available** | Requires `go.mod` |
| Gofmt | `gofmt -d .` | **Available** | Requires Go 1.27 |
| sqlc | `go run github.com/sqlc-dev/sqlc/cmd/sqlc` | **Available** | v1.31.1 via `go run`, needs project `go.mod` |
| Goose (migrations) | `go run github.com/pressly/goose/v3/cmd/goose` | **Available** | v3.30.2 via `go run`, needs project `go.mod` + `go get` |
| yq (YAML processor) | `go run github.com/mikefarah/yq/v4@latest` | **Available** | v4.55.1 |
| MariaDB client | `mariadb` / `mysql` | **Available** | Client v15.2; server installed but not running |
| MariaDB server | `mariadbd` | **Unavailable** | Not directly executable; use Docker or system service |
| Docker | `docker` | **Available** | v29.9.2 (running containers present) |
| Node.js / npm | `node` / `npm` | **Available** | Node 26.13.0, npm 12.2.2 |
| go run (arbitrary) | `go run <module>` | **Available** | Downloads and builds transient modules on demand |
| `go get` | Module download | **Available** | For adding dependencies within projects |

### MariaDB server status

The MariaDB server daemon is **not currently running**. Before P2 migrations and testing begin, the agent must start the server. Options:
1. **Docker** (recommended for agents): `docker run -d --name mp-db -e MARIADB_ROOT_PASSWORD=root -e MARIADB_DATABASE=mise_en_place -p 3306:3306 mariadb:11`
2. **System service** (if installed): `sudo systemctl start mariadb`
3. **Direct daemon** (if available): `sudo mariadbd-safe &`

---

## Agent Log

Every subagent appends a summary to [`.agent-log/README.md`](.agent-log/README.md) after completing a task.

### Entry format

```
## YYYY-MM-DD HH:MM - <AgentType> - <short desc>
**Task:** <what was asked>
**Files changed:**
- `path` — what changed
**Commands:**
- `cmd` → `output` (ok/fail)
**Outcome:** <summary>
**Gaps:** <unresolved issues>
```

**Rules:**
- Append only — never overwrite or delete previous entries.
- Include git commit hash if work was committed.
- Record all commands executed and their actual outcomes (ok/fail).
---

## Human-Agent Communication

When an agent needs a human decision during autonomous execution, it appends an entry to [`.agent-log/TODOS.md`](.agent-log/TODOS.md) with the priority level, context, and description of what's needed. The orchestrator then **halts the pipeline and notifies the user** if the item is P0 or P1. P2/P3 items are recorded and the agent continues.

### How it works

1. Agent encounters a situation requiring human judgment → opens/corresponds to a TODO item
2. If P0/P1: the orchestrator pauses work, reads the TODO, and **immediately** notifies the user in conversation with all context
3. If P2/P3: the agent logs the item, continues execution, and revisits the TODO when it naturally comes up in phase progression
4. Human answers either by checking off the item in the conversation or writing inline
5. The orchestrator reads `.agent-log/TODOS.md` at the start of each major task to check for pending human input
6. When the human resolves something, the orchestrator marks it done and proceeds

### Priority guide

| Priority | Meaning | Agent behavior |
|---|---|---|
| **P0** | Blocks all progress, potential data loss or schema conflict | **Stop immediately**, notify human |
| **P1** | Should be resolved soon (e.g., design decision needed) | Note it, try workaround, stop if stuck |
| **P2** | Nice-to-have, not blocking | Continue, revisit later |
| **P3** | Future consideration | Log, defer |

### Response

The human can respond in any of these ways:
- Reply inline in the conversation — the orchestrator captures the answer and marks the TODO completed
- Update `.agent-log/TODOS.md` directly — write the answer in the `Answer:` field and check off the box
- Use a different communication channel (not yet configured) — note here but confirm later

### Example flow

```
Agent: I've hit P0 #T1 about the migration approach for the existing 
       `mise_en_place` database. I'm reading `migrations/` and found  
       conflicting version records. Should I:
       (A) Create a new `001_init.sql` that checks IF NOT EXISTS, or
       (B) Generate a downshift migration from the existing schema?

Human: Go with (A) — fresh start, IF NOT EXISTS on all tables.

Agent: Understood. Updated migration to use IF NOT EXISTS for all 
       7 tables. Marking #T1 as done. Resuming P2 scaffolding.
```


---

## Repository conventions

- `/Brainstorm/` is a git-ignored sandbox (pattern `/Brainstorm/*` in `.gitignore`) for scratch notes, explorations, and discarded ideas. It is never committed; treat it as disposable.
- The repo is a single project repository; keep the tree clean and avoid unrelated churn.

---

## Build / test / lint

These commands are TBD for the current design phase. Once tech stack is selected (Go), the commands will be:

- **Go build:** `go build ./...`
- **Go vet:** `go vet ./...`
- **Go test:** `go test ./... -v -count=1`
- **sqlc:** `sqlc generate` (from project root, using `sqlc.yaml`)
- **SvelteKit build:** `npm run build` (from `frontend/` or project root)
- **SvelteKit test:** `npm run test`
- **Full test sequence:** see [docs/testing-process.md §5 — CI-like Quality Gates](docs/testing-process.md#5-ci-like-quality-gates)

---

## Development guidance

- Prefer simple, maintainable, readable solutions; avoid unnecessary abstractions and dependencies.
- Follow the data-model sketch in the README (conceptual entities) and the documented workflow; where behavior is defined there (e.g., stock merge semantics, coverage math, cut-set rules), implement to that spec.
- The AI API surface (read + write, token auth, audit trail) is a design goal from day one — shape data access so that surface stays stable.
- Never claim a feature works without running appropriate verification once code exists.
- **No-deviation policy:** The full pipeline (Planner → Developer → Tester → Reviewer) applies to every task, regardless of size or perceived triviality.
- **Self-contained scope:** Never introduce features, APIs, dependencies, or project structure not specified in the request or existing design documents. Never invent module paths, config, or tooling.
- **Agent log discipline:** Every successful task must end with an agent log entry appended to `.agent-log/README.md`.
