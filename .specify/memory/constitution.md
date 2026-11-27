# session-tracker.nvim Constitution

## Core Principles

### I. Private and Local-Only
All session data stays on the user's machine. The plugin MUST NOT make network requests, send
telemetry, or run remote code. By default data is stored under Neovim's data directory
(`stdpath("data")`); the user MAY choose another location through a setting, and data MUST NOT
be stored inside a project. It MUST NOT record file contents, typed text or file names beyond
what a feature in the spec explicitly needs (for example the project name or the hashes of the
user's own counted commits).
*Rationale*: The data describes how and when someone works; it is personal.

### II. Never Slow Down the Editor
The plugin MUST NOT block typing, startup or exit. Per-event handlers (autocmds, timers) MUST be
cheap and MUST NOT run git or touch the disk on the typing path; slow work runs asynchronously
(`vim.system` with a callback, `vim.uv` timers). The plugin's lazy-loaded startup cost MUST stay
under 5 ms and be measured. Errors MUST be caught and reported once, never thrown into the user's
editing session.
*Rationale*: A tracker is background infrastructure; if it is noticeable it will be uninstalled.

### III. Honest, Defined Metrics
Every number shown (active time, lines added and removed, commits) MUST have a written
definition in the spec, including what is excluded (idle time, unfocused time, generated or
formatted changes). The plugin MUST NOT silently estimate or round up. Where a value cannot be
known (for example not inside a git repository) it MUST be shown as unavailable, not as zero.
*Rationale*: A metric you cannot explain is a metric you cannot trust.

### IV. Crash-Safe Data
Session data MUST survive crashes, `kill`, power loss and several Neovim instances running at
the same time. Progress is checkpointed periodically (not only at `VimLeavePre`), writes are
atomic (write to a temporary file, then rename), and a corrupt or unknown-version data file MUST
be set aside, never overwritten or silently discarded. Stored data has a schema version.
*Rationale*: `VimLeavePre` does not fire on every exit, and history is the product.

### V. Test-First, Pure Core (NON-NEGOTIABLE)
Logic (time accounting, idle handling, aggregation, formatting, data migration) MUST live in
modules that do not call the `vim.*` editor API, so it is unit-tested without Neovim. Tests are
written first, MUST be seen to fail, and only then is the code written. The editor integration
layer (autocmds, commands, git calls) is thin and covered by headless Neovim integration tests.
*Rationale*: Spec-driven work needs checkable behavior, and time logic is easy to get subtly wrong.

### VI. Simplicity and Small Scope
Version 1 does exactly what the spec lists. Lua only, no runtime plugin dependencies unless the
plan justifies each one, and no feature without a spec requirement behind it. Targets Neovim 0.12
or newer; the plan MUST state any other supported version.
*Rationale*: A small, finished tool beats a large unfinished one.

## Technical Constraints

- Language: Lua, loaded through `require("session_tracker")` with a `setup(opts)` function and
  sensible defaults, installable with lazy.nvim from a local path or a Git URL.
- Platforms: macOS and Linux. Windows is out of scope for v1.
- Git is read through the `git` command line. A missing `git` or a non-repository directory MUST
  degrade gracefully (Principle III).
- Every user setting has a documented default, and the plugin works with no configuration.
- All behavior the user can see (commands, output, storage location) is documented in `README.md`.

## Development Workflow

- Work follows Spec Kit: constitution, specify, clarify, plan, tasks, analyze, implement. The spec
  is the source of truth; if code and spec disagree, change one deliberately and record why.
- Every task that adds behavior has a test written before the implementation (Principle V).
- Commits are small and grouped by purpose, using conventional-commit style messages.
- Before a change is complete: unit tests and integration tests pass, `stylua --check` and
  `luacheck` (or the linter the plan names) report no errors, and `README.md` matches behavior.

## Governance

This constitution overrides other practices for this repository. A conflict between the
constitution and a spec, plan or task is a critical finding and MUST be resolved by changing the
spec, plan or task, not by ignoring the principle. Amendments are made in a separate commit that
states the reason, update this file's version and date, and note any spec, plan or task that
needs to change. Versions follow semantic versioning: MAJOR for removing or redefining a
principle, MINOR for adding a principle or materially expanding guidance, PATCH for wording and
clarifications. Compliance is checked in `/speckit-plan` (Constitution Check) and
`/speckit-analyze`.

**Version**: 1.1.0 | **Ratified**: 2026-11-25 | **Last Amended**: 2026-11-27
