# TODO — Human ↔ Agent Tasks

**Purpose:** Bidirectional task queue for items requiring human input or approval during autonomous agent execution.

## Why this exists

Agents run autonomously but sometimes need human decisions (e.g., confirming an unexpected DB schema, approving a design direction, confirming tool setup). Rather than blocking the entire pipeline to wait, agents append items here. The human reviews the list, checks off resolved items or provides answers inline, then the agent continues.

## Format

```
- [ ] #T<n> **<short title>** — <one-line description of what's needed>
  - **Asked by:** <AgentType> — <YYYY-MM-DD>
  - **Priority:** <P0-blocker | P1-critical | P2-nice-to-have | P3-later>
  - **Blocking task:** <what the agent is trying to do when this came up>
  - **Context:** <brief explanation, include any commands or outputs that triggered this>
  - **Answer:** <human writes answer here or updates inline in conversation>
  - **Status:** <waiting | done | superseded>
```

## Conventions

- **T-numbers are assigned sequentially** starting at T1. Never reuse numbers.
- **P0 items** stop the entire pipeline. Agent must halt work and report to the conversation until human responds.
- **P1 items** should be addressed soon. Agent notes them and tries workaround; if none possible, stops and reports.
- **P2/P3 items** — agent records and continues work. Notes them at end of agent log entry.
- Human can answer items **either** by writing in the `Answer:` field **or** simply by replying in the conversation. The orchestrator will reconcile.
- When human resolves something, they can check it off `[x]` and update `Status: done` in the conversation, the orchestrator updates the file.
- When an agent completes or determines an item is no longer needed, it updates `Status: done` or `Status: superseded`.
- **Never overwrite or delete** existing todos — always append new numbered entries.

## Current List

_No pending items._

<!--
Example for reference only:

- [ ] #T1 **DB migration approach** — Goose needs to create the initial migration for the user's existing `mise_en_place` DB
  - **Asked by:** Developer — 2026-12-17
  - **Priority:** P1
  - **Blocking task:** P2 scaffolding — setting up schema
  - **Context:** The user's existing DB already has some tables. Should I create a new `migrations/` dir with a fresh "init" migration, or use Goose's `up` to handle any existing migrations?
  - **Answer:** Create a fresh init migration — the DB is empty so all tables are new.
  - **Status:** done
-->

- [ ] #T2 **MariaDB TLS connectivity gap** — CLI `mariadb` v15.2 can't connect to remote server (192.168.0.50:3306) due to TLS negotiation failure (`SSL is required, but the server does not support it`). Go driver should handle this via `tls=skip_verify` in DSN.
  - **Asked by:** Orchestrator — 2026-12-17
  - **Priority:** P1
  - **Blocking task:** P2 scaffolding — first DB connect test before migrations
  - **Context:** TCP port 3306 is OPEN (server reachable). Go driver `go-sql-driver/mysql` defaults to TLS with `skip_verify`, but unverified. The CLI client can't negotiate TLS with this MariaDB 11.x server.
  - **Action:** During P2 scaffolding, the Developer must do a `go run` connection test with `tls=skip_verify` DSN. If it fails, escalate as P0.
  - **Answer:** I disabled ssl requirement on the db, should be good to go 
  - **Status:** waiting
