# Implementation Plan: Editor Session Tracking

**Branch**: `001-session-tracking` | **Date**: 2026-11-25 | **Spec**: [spec.md](spec.md)

**Input**: Feature specification from `/specs/001-session-tracking/spec.md`

## Summary

A Neovim plugin that starts a session at startup and records active time, lines added and removed, and commits, then shows them through `:SessionStats` and `:SessionHistory`. The design splits the code in two: a **pure core** (plain Lua, no `vim.*`) that holds every rule (time accounting, interval merging, line carry-over, aggregation, validation, formatting), and a thin **shell** that talks to Neovim, git and the disk. Each session is its own atomically-written JSON file, which makes several Neovim instances safe without locks. Git is driven through the CLI using a temporary index so the user's repository state is never changed. See [research.md](research.md) for each decision and its alternatives.

## Technical Context

**Language/Version**: Lua (LuaJIT as embedded in Neovim 0.12+)

**Primary Dependencies**: none at runtime beyond Neovim and the `git` CLI (and `tmux` only for the optional focus check). Test-time only: `mini.nvim` (`mini.test`).

**Storage**: JSON files, one per session, under `<data_dir>/sessions/`; damaged files go to `<data_dir>/corrupt/`

**Testing**: `mini.test` run headless. Unit tests for the pure core; integration tests with real temporary git repositories and child Neovim processes for the shell.

**Target Platform**: macOS and Linux, Neovim 0.12+, `git` 2.30+

**Project Type**: Neovim plugin (library)

**Performance Goals**: startup cost under 5 ms; no measurable typing latency; checkpoint and git work never block the main loop

**Constraints**: local only, no network, no file contents or names stored; at most one checkpoint interval of data lost on abrupt exit; every error reported at most once

**Scale/Scope**: one developer, tens of sessions per day, a few years of history (thousands of small files), repositories of any size

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

| Principle | Status | How the plan satisfies it |
|-----------|--------|---------------------------|
| I. Private and Local-Only | Pass | No network code. Stored fields are listed in the data model and exclude contents, names and remotes. Git calls are local and read-only. |
| II. Never Slow Down the Editor | Pass | Event handlers only store a timestamp (R3). Startup defers all work with `vim.schedule` (R9). Git and file reads are async with timeouts. The only synchronous work is one small final write on exit, using the values from the last checkpoint; no git call runs on exit. |
| III. Honest, Defined Metrics | Pass | Metric definitions are in the spec and in the README. `null` is stored and `unavailable` is shown when unknown. Known limitations are documented (R5). |
| IV. Crash-Safe Data | Pass | Periodic checkpoints, temp-file-and-rename writes, schema version, damaged files moved aside, one file per session for multi-instance safety (R2). |
| V. Test-First, Pure Core | Pass | All rules live in `core/` with no `vim.*`; an automated check fails the build otherwise (R10). Tasks will put each failing test before its code. |
| VI. Simplicity and Small Scope | Pass | Lua only, no runtime dependencies, no config UI, no statusline, no export. |

**Post-design re-check (after Phase 1)**: all six still pass. No complexity violations, so the Complexity Tracking table is not needed.

## Project Structure

### Documentation (this feature)

```text
specs/001-session-tracking/
├── plan.md
├── research.md
├── data-model.md
├── quickstart.md
├── contracts/
│   ├── user-interface.md
│   └── session-file.schema.json
├── checklists/
│   └── requirements.md
└── tasks.md             # created later by /speckit-tasks
```

### Source Code (repository root)

```text
plugin/
└── session_tracker.lua          # registers commands and a VimEnter hook only

lua/session_tracker/
├── init.lua                     # setup(opts), wiring (shell)
├── core/                        # PURE: no vim.*, no io, no os.time
│   ├── config.lua               # defaults and option validation (reports issues as data)
│   ├── tracker.lua              # state machine: ticks, focus, idle, sleep gaps
│   ├── intervals.lua            # merge, clip, union of intervals
│   ├── lines.lua                # numstat parsing, carry-over on baseline rebuild
│   ├── session.lua              # session record: create, update, status, validate
│   ├── aggregate.lua            # day/week totals per project from sessions
│   └── format.lua               # durations and the text of both windows
└── shell/                       # IMPURE: Neovim, git, disk
    ├── events.lua               # autocmds and the tick timer
    ├── git.lua                  # async git CLI (project, branch, tree, diff, commits)
    ├── refresh.lua              # coalesced git refresh: lines baseline, branch carry, commits
    ├── store.lua                # atomic write, read, set-aside of damaged files
    ├── notify.lua               # report-once messages
    └── ui.lua                   # read-only floating window

tests/
├── helpers/                     # fake clock, temp git repo builder, child Neovim helper
├── unit/                        # core tests (plain tables in, plain tables out)
└── integration/                 # shell tests: real git, real files, headless Neovim

scripts/
├── bootstrap.sh                 # fetches mini.nvim into .deps/
├── check-pure-core.sh           # fails if core/ mentions vim.
└── startup-bench.sh             # measures startup cost with and without the plugin

Makefile                         # test, lint, format, check
README.md                        # install, commands, definitions, data location, tmux note
```

**Structure Decision**: a single Neovim plugin with a strict `core/` versus `shell/` split. The core receives all inputs (times, parsed git output, file contents as tables) as arguments and returns plain tables, so every rule can be tested without Neovim, git or a clock. The shell is intentionally thin and is covered by integration tests.

## Complexity Tracking

No constitution violations. Nothing to justify.
