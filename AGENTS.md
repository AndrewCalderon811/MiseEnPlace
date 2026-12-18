# AGENTS.md — Mise En Place

Instructions for AI agents (and human contributors) working in this repository.

## Project purpose

Mise En Place is a self-hosted, single-user web app for tracking a home pantry (raw ingredients with amounts), building meal-prep plans from a recipe catalog, and generating/working shopping lists for plan gaps — with the long-term goal of agentic pantry management via the user's own AI server.

## Current status

- **Design phase. No application code exists yet.**
- `README.md` is the design document and the source of truth for requirements, recommended design decisions, and open questions. Keep it current: when an open question is resolved, record the decision there.
- Until a tech stack is chosen, do not introduce framework, language, or infrastructure commitments in new documents or plans — the README lists stack considerations without choosing a stack for a reason.

## Repository conventions

- `/Brainstorm/` is a git-ignored sandbox (pattern `/Brainstorm/*` in `.gitignore`) for scratch notes, explorations, and discarded ideas. It is never committed; treat it as disposable.
- The repo is a single project repository; keep the tree clean and avoid unrelated churn.

## Build / test / lint

- **TBD.** No tech stack has been chosen, so there are no build, test, lint, or type-check commands yet. When the stack is selected in the implementation phase, record the actual commands here (and in the README if warranted).

## Development guidance

- Prefer simple, maintainable, readable solutions; avoid unnecessary abstractions and dependencies.
- Follow the data-model sketch in the README (conceptual entities) and the documented workflow; where behavior is defined there (e.g., stock merge semantics, coverage math, cut-set rules), implement to that spec.
- The AI API surface (read + write, token auth, audit trail) is a design goal from day one — shape data access so that surface stays stable.
- Never claim a feature works without running appropriate verification once code exists.
