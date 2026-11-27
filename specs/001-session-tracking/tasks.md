---

description: "Task list for Editor Session Tracking"
---

# Tasks: Editor Session Tracking

**Input**: Design documents from `/specs/001-session-tracking/`

**Prerequisites**: [plan.md](plan.md), [spec.md](spec.md), [research.md](research.md), [data-model.md](data-model.md), [contracts/](contracts/)

**Tests**: REQUIRED. The constitution (Principle V, non-negotiable) demands tests before code. In every phase, write the test tasks first and watch them fail before writing the code that makes them pass.

**Organization**: Tasks are grouped by user story so each story can be built and tested on its own.

## Format: `[ID] [P?] [Story] Description`

- **[P]**: Can run in parallel (different files, no dependency on unfinished tasks)
- **[Story]**: The user story (US1 to US5) the task belongs to
- Paths are relative to the repository root. `core/` means `lua/session_tracker/core/`, `shell/` means `lua/session_tracker/shell/`.
- Field citations such as `data-model.md` `Session file.intervals` point at the canonical definition; do not copy the constraint into the code comments.

## Phase 1: Setup (Shared Infrastructure)

**Purpose**: project skeleton, test runner and the checks that enforce the constitution

- [X] T001 Create the `Makefile` with targets `bootstrap`, `test`, `test-unit`, `test-integration`, `lint`, `format`, `bench`, and create the directory layout from plan.md with a `.gitkeep` in each folder that has no file yet (`lua/session_tracker/core/`, `lua/session_tracker/shell/`, `plugin/`, `tests/helpers/`, `tests/unit/`, `tests/integration/`, `scripts/`)
- [X] T002 [P] Write `scripts/bootstrap.sh` that clones `mini.nvim` into `.deps/` (shallow, idempotent) and add `.deps/` to `.gitignore`
- [X] T003 [P] Add `stylua.toml` and `.luacheckrc` (global `vim` allowed only under `lua/session_tracker/shell/`, `plugin/` and `tests/`)
- [X] T004 [P] Write `scripts/check-pure-core.sh` that fails if any file under `lua/session_tracker/core/` contains `vim.`, `io.`, `os.time`, `os.date` or `os.clock`, and wire it into `make lint`
- [X] T005 [P] Write `tests/minimal_init.lua` (adds `.deps/mini.nvim` and the repo to the runtimepath, sets up `mini.test`) and `tests/helpers/child.lua` (starts a headless child Neovim with an isolated `data_dir`)
- [X] T006 [P] Write `tests/helpers/git_repo.lua` that builds a temporary git repository (init, configure author, commit files, edit, branch, switch) for integration tests
- [X] T007 Install `stylua` and `luacheck` (`brew install stylua luacheck`) and confirm that `make lint` and `make test` both run (with no tests yet) without errors

**Checkpoint**: `make lint` and `make test` run; the pure-core check is active.

---

## Phase 2: Foundational (Blocking Prerequisites)

**Purpose**: pieces every story needs

**⚠️ CRITICAL**: No user story work can begin until this phase is complete

- [X] T008 [P] Write failing tests in `tests/unit/config_spec.lua`: defaults, overrides, invalid type or below-minimum values fall back to the default and are reported as data (constraints per `data-model.md` Settings and [contracts/user-interface.md](contracts/user-interface.md) Options)
- [X] T009 Implement `core/config.lua` to make T008 pass; it returns the merged options and a list of issues, never prints; options follow `data-model.md` `Settings.idle_timeout`, `Settings.checkpoint_interval`, `Settings.min_session_seconds` and `Settings.data_dir`
- [X] T010 [P] Write failing tests in `tests/unit/intervals_spec.lua`: merge intervals that touch or overlap (never across a gap, so totals are not rounded up), clip to a period, union across several lists, total length, reject negative or reversed input (rules per `data-model.md` `Session file.intervals`)
- [X] T011 Implement `core/intervals.lua` to make T010 pass
- [X] T012 [P] Write failing integration tests in `tests/integration/notify_spec.lua`: the same message key is shown once per run, at `WARN` level
- [X] T013 Implement `shell/notify.lua` (report-once through `vim.notify`) to make T012 pass
- [X] T014 Write the failing `tests/integration/setup_spec.lua` first, covering: works without `setup`, calling `setup` twice does not start two trackers, invalid option reported once (FR-017), and a session starts when the plugin is loaded after `VimEnter` (`vim.v.vim_did_enter == 1`); the session-start assertions stay pending until T021 wires the tracker. Then write `plugin/session_tracker.lua` (registers `:SessionStats` and `:SessionHistory` as lazy stubs and one `VimEnter` autocmd that does `vim.schedule` then `require("session_tracker").setup()` when `setup` was not called, or schedules the start at once when Neovim has already started) and a skeleton `lua/session_tracker/init.lua` with an idempotent `setup(opts)` that applies `core/config.lua` and reports issues through `shell/notify.lua`

**Checkpoint**: config, interval maths, notifications and the plugin entry point are tested and green.

---

## Phase 3: User Story 1 - Track active coding time automatically (Priority: P1) 🎯 MVP

**Goal**: a session starts by itself and counts time only while the window is focused and not idle, including inside tmux.

**Independent Test**: run a child Neovim with a short idle limit, drive focus and activity events, and check the counted time includes the active periods and excludes the idle, unfocused and sleep periods.

### Tests for User Story 1 (write first, confirm they FAIL)

- [X] T015 [P] [US1] Write failing tests in `tests/unit/tracker_spec.lua` using explicit time arguments: counting while focused and active; stop after `idle_timeout` with the idle limit itself counted (spec Assumptions); pause on focus lost; resume on activity; a gap over 3 ticks is discarded as sleep; a clock that goes backwards never yields negative time; intervals recorded per `data-model.md` `Session file.intervals` and `Session file.active_seconds` stay equal
- [X] T016 [P] [US1] Write failing integration tests in `tests/integration/time_spec.lua`: a child Neovim with `idle_timeout = 10`, `FocusLost` and `FocusGained` triggered with `nvim_exec_autocmds`, real keystrokes via `nvim_feedkeys`; asserts per acceptance scenarios 1 to 6 of User Story 1; also asserts that an error thrown inside a handler or timer callback is reported once and never reaches the user (Principle II)
- [X] T017 [P] [US1] Write failing integration test in `tests/integration/tmux_spec.lua` using a fake `tmux` executable on `PATH`: `$TMUX` set and `focus-events off` produces one warning; `on` or no `$TMUX` produces none

### Implementation for User Story 1

- [X] T018 [US1] Implement `core/tracker.lua` (state machine from `data-model.md` In-memory state and State transitions, recording `Session file.intervals` and `Session file.active_seconds`) to make T015 pass
- [X] T019 [US1] Implement `shell/events.lua`: autocmds for `InsertCharPre`, `TextChanged`, `TextChangedI`, `CursorMoved`, `CursorMovedI`, `ModeChanged`, `CmdlineEnter`, `FocusGained` that only store a monotonic timestamp; `FocusLost` and `FocusGained` set focus; one 5-second timer calls `core/tracker.lua`; a tick-late detector for sleep; every handler and timer callback runs under `pcall` and reports an error once through `shell/notify.lua`
- [X] T020 [US1] Add the tmux focus-events check (async, once, only when `$TMUX` is set, via `shell/notify.lua`) in `shell/events.lua` per research R4, making T017 pass
- [X] T021 [US1] Wire `init.lua` to create the in-memory session and start `shell/events.lua` at setup, making T016 pass; keep every handler free of `vim.fn` calls and allocations

**Checkpoint**: User Story 1 works and is independently testable.

---

## Phase 4: User Story 2 - See the current session at a glance (Priority: P1)

**Goal**: `:SessionStats` shows project, start time, active time, lines and commits, with `unavailable` for anything unknown.

**Independent Test**: work for a minute, run `:SessionStats`, and compare each value; repeat outside git and without `git` on `PATH`.

### Tests for User Story 2 (write first, confirm they FAIL)

- [X] T022 [P] [US2] Write failing tests in `tests/unit/format_spec.lua` for the stats text: duration formatting rounded down to the minute (`0m`, `59m`, `1h 42m`; never rounded up), `unavailable` for `nil` lines and commits (never `0`), field order per [contracts/user-interface.md](contracts/user-interface.md)
- [X] T023 [P] [US2] Write failing tests in `tests/unit/session_spec.lua` for creating a session record and turning the tracker state into the record fields of `data-model.md` Session file (`id`, `project`, `is_repo`, `started_at`, `last_checkpoint`, `carried`), with `Session file.lines_added`, `Session file.lines_removed` and `Session file.commits` left `null` when unknown
- [X] T024 [P] [US2] Write failing integration tests in `tests/integration/git_root_spec.lua`: project root resolved asynchronously inside a repo, a sub-folder, a worktree; a file opened from another project does not change the session's project; falls back to the working directory outside a repo and when `git` is missing from `PATH` (FR-005, FR-007); `VimEnter` is not blocked
- [X] T025 [P] [US2] Write failing integration tests in `tests/integration/stats_command_spec.lua`: `:SessionStats` opens a read-only floating window, `q` and `<Esc>` close it, content matches the contract, no error when git is missing

### Implementation for User Story 2

- [X] T026 [P] [US2] Implement the stats part of `core/format.lua` to make T022 pass
- [X] T027 [P] [US2] Implement `core/session.lua` creation and record building to make T023 pass; the shell passes in `id`, `now`, the working directory and the pid, because the core cannot read the clock, the time zone or the process; fields per `data-model.md` `Session file.id`, `Session file.project`, `Session file.is_repo`, `Session file.started_at`, `Session file.last_checkpoint` and `Session file.carried`
- [X] T028 [P] [US2] Implement `shell/git.lua` project-root resolution (`vim.system`, async, timeout) to make T024 pass
- [X] T029 [US2] Implement `shell/ui.lua` (read-only floating window) and the real `:SessionStats` command in `plugin/session_tracker.lua` and `init.lua` to make T025 pass

**Checkpoint**: User Stories 1 and 2 both work; lines and commits show `unavailable` until User Story 4.

---

## Phase 5: User Story 3 - Never lose a session (Priority: P1)

**Goal**: sessions are checkpointed and stored safely, survive kills and crashes, and several instances never interfere.

**Independent Test**: run a child Neovim, kill it with `SIGKILL`, and verify the file holds the time up to the last checkpoint; run two instances and verify two intact files.

### Tests for User Story 3 (write first, confirm they FAIL)

- [X] T030 [P] [US3] Write failing tests in `tests/unit/session_validate_spec.lua` covering every rule in `data-model.md` Validation rules for `Session file.schema_version`, `Session file.id`, `Session file.started_at`, `Session file.ended_at`, `Session file.last_checkpoint`, `Session file.active_seconds`, `Session file.intervals`, `Session file.lines_added`, `Session file.lines_removed`, `Session file.commits` and `Session file.carried`; plus status derivation (`ended`, `running`, `ended abruptly`) per `data-model.md` Derived values
- [X] T031 [P] [US3] Write failing integration tests in `tests/integration/store_spec.lua`: atomic write leaves no partial file when the write is interrupted; reading a damaged file moves it to `corrupt/` untouched and starts fresh with one warning; unknown `schema_version` is treated the same; unwritable data folder produces one warning and the editor keeps working
- [X] T032 [P] [US3] Write failing integration tests in `tests/integration/crash_spec.lua`: normal exit writes `ended_at` and totals; `SIGKILL` leaves a file with `ended_at = null` and a checkpoint no older than one interval; two simultaneous instances produce two intact files; a typing-latency check that a checkpoint never blocks input (FR-015)

### Implementation for User Story 3

- [X] T033 [US3] Implement validation and status derivation in `core/session.lua` to make T030 pass, enforcing the validation rules for `Session file.schema_version`, `Session file.ended_at`, `Session file.commit_ids` and the other fields in `data-model.md` Validation rules
- [X] T034 [US3] Implement `shell/store.lua` (write to a temp file in the same folder then rename, read, set aside damaged files, create `sessions/` and `corrupt/`) in `Settings.data_dir` from `data-model.md`, to make T031 pass
- [X] T035 [US3] Add the checkpoint timer to `shell/events.lua` (every `checkpoint_interval`, asynchronous write) and a `VimLeavePre` handler that writes the final record with `Session file.ended_at` set to now and time (`Session file.intervals`, `Session file.active_seconds`) brought up to date by the core, while lines and commits keep the last refresh's values and no git call is made on exit (Principle II); make T032 pass
- [X] T036 [US3] Add integration cases to `tests/integration/time_spec.lua` for the system clock jumping backwards or forwards (stubbed clock) and sleep and wake, and fix `core/tracker.lua` if they fail; the unit-level cases are already in T015

**Checkpoint**: P1 stories complete. This is the MVP: a safe, time-tracking plugin with a summary command.

---

## Phase 6: User Story 4 - Count lines changed and commits (Priority: P2)

**Goal**: lines added and removed and commits match the repository, with the rules from the clarified spec.

**Independent Test**: in a temporary repository, add three lines, remove one, commit from outside Neovim, and check `:SessionStats` against `git`'s own numbers.

### Tests for User Story 4 (write first, confirm they FAIL)

- [X] T037 [P] [US4] Write failing tests in `tests/unit/lines_spec.lua`: parse `git diff-tree --numstat` output including binary files (`-`), sum added and removed, carry-over when the baseline is rebuilt, never negative (`data-model.md` `Session file.carried`, `Session file.lines_added`, `Session file.lines_removed`)
- [X] T038 [P] [US4] Write failing integration tests in `tests/integration/lines_spec.lua` using `tests/helpers/git_repo.lua`: tracked edits counted; changes that existed before the session excluded; a staged new file counted and an untracked file not; formatter-style whole-file rewrite counted as real change; branch switch keeps earlier lines and adds none; the user's real index and working tree are byte-identical before and after
- [X] T039 [P] [US4] Write failing integration tests in `tests/integration/commits_spec.lua`: commits by the configured author counted from any local branch since the start time; commits by others and commits before the start excluded; branch switch and rebase do not change the count; the session stores the counted hashes; empty `user.email`, a repository with no commits, a submodule and a detached HEAD give `unavailable` or the correct count (FR-009)
- [X] T040 [P] [US4] Write failing integration test in `tests/integration/nonblocking_spec.lua` using a fake slow `git` on `PATH` (sleeps 3 s): typing and `:SessionStats` stay responsive, and the numbers arrive when git finishes (FR-015, SC-004)

### Implementation for User Story 4

- [X] T041 [US4] Implement `core/lines.lua` to make T037 pass (carry-over per `data-model.md` `Session file.carried`)
- [X] T042 [US4] Extend `shell/git.lua` with baseline and current tree building through a temporary index in `stdpath("cache")` that is deleted after each use (stale ones removed at startup), `diff-tree --numstat`, current branch, `user.email` and `git log --branches` commit counting, all async with timeouts and under `pcall` (research R5 and R6); make T038 and T039 pass
- [X] T043 [US4] Run the git refresh on each checkpoint and on `FocusGained` and `:SessionStats`, detect branch changes, rebuild the baseline, store `Session file.lines_added`, `Session file.lines_removed`, `Session file.commits`, `Session file.commit_ids` (hashes only), `Session file.carried`; make T040 pass

**Checkpoint**: User Stories 1 to 4 work independently.

---

## Phase 7: User Story 5 - Review past sessions (Priority: P3)

**Goal**: `:SessionHistory` shows today and this week per project and recent sessions.

**Independent Test**: seed `sessions/` with files over several days and two projects (some overlapping, one across midnight) and check totals.

### Tests for User Story 5 (write first, confirm they FAIL)

- [X] T044 [P] [US5] Write failing tests in `tests/unit/aggregate_spec.lua`: day and week totals per project; overlapping intervals from simultaneous sessions counted once; a commit seen by two overlapping sessions counted once (via `Session file.commit_ids`); overlapping sessions of one project contribute the largest lines, not the sum, and overlap is transitive (A overlaps B, B overlaps C, A and C apart: one group); time across midnight split between the days; week starts Monday; sessions under `min_session_seconds` hidden from the list; running sessions marked; empty input yields the "no sessions yet" result; `nil` lines and commits stay `unavailable` in totals
- [X] T045 [P] [US5] Write failing tests for the history text in `tests/unit/format_spec.lua` per [contracts/user-interface.md](contracts/user-interface.md)
- [X] T046 [P] [US5] Write failing integration tests in `tests/integration/history_command_spec.lua`: `:SessionHistory` reads seeded files asynchronously, skips files by date prefix outside the week, handles damaged files (set aside), shows `No sessions yet` when empty

### Implementation for User Story 5

- [X] T047 [US5] Implement `core/aggregate.lua` (period boundaries passed in by the caller) to make T044 pass
- [X] T048 [P] [US5] Add the history text to `core/format.lua` to make T045 pass
- [X] T049 [US5] Add async listing of session files to `shell/store.lua` and the real `:SessionHistory` command in `plugin/session_tracker.lua` and `init.lua` to make T046 pass

**Checkpoint**: all five stories work.

---

## Phase 8: Polish & Cross-Cutting Concerns

- [X] T050 [P] Write `README.md`: install (lazy.nvim, local path), commands, options and defaults, metric definitions (active time, lines, commits), data location and format, tmux `focus-events on`, known limitations (research R5), privacy statement (FR-019, FR-016)
- [X] T051 [P] Write `scripts/startup-bench.sh` and make `make bench` fail if the added startup time is 5 ms or more (SC-004, FR-015)
- [X] T052 [P] Add `tests/unit/privacy_spec.lua`: a session record contains only the fields of `data-model.md` Session file and none of file contents, names or remotes; and a static check that no source file references network facilities (`vim.net`, `curl`, `wget`, sockets) (SC-007, FR-016)
- [ ] T053 Run every step of [quickstart.md](quickstart.md) by hand, including `kill -9`, two instances and tmux, and check SC-008 (find today's and this week's totals within 10 seconds); fix anything that does not match
- [ ] T054 Add `.github/workflows/ci.yml` running `make bootstrap lint test` on Linux and macOS (FR-018), run `make lint test bench` locally, fix remaining warnings, and tag `v0.1.0`

---

## Dependencies & Execution Order

### Phase Dependencies

- **Setup (Phase 1)**: no dependencies
- **Foundational (Phase 2)**: needs Setup; blocks all stories
- **US1 (Phase 3)**: needs Foundational
- **US2 (Phase 4)**: needs US1 (shows its time)
- **US3 (Phase 5)**: needs US2 (the session record); T036 refines US1 code
- **US4 (Phase 6)**: needs US2 (project root, record fields) and US3 (checkpoint timer and storage)
- **US5 (Phase 7)**: needs US3 (stored files); can run in parallel with US4
- **Polish (Phase 8)**: needs the stories you ship

### Within each story

1. Tests first, and confirm they fail
2. Pure core, then shell
3. Wire up, then run the independent test

### Parallel opportunities

- Setup: T002 to T006 together
- Foundational: the three test-and-code pairs (config, intervals, notify) in parallel
- US1: T015, T016, T017 together
- US2: T022 to T025 together, then T026 to T028 together
- US3: T030 to T032 together
- US4: T037 to T040 together
- US4 and US5 can proceed in parallel after US3
- Polish: T050 to T052 together

## Implementation Strategy

### MVP first

1. Phases 1 and 2
2. Phases 3 to 5 (US1 to US3, all P1)
3. **Stop and validate** with quickstart steps 1 to 3 and 5 to 7; use the plugin for a few days in the real config

### Incremental delivery

- Add US4 (lines and commits), validate with quickstart step 4
- Add US5 (history)
- Finish with Polish and tag `v0.1.0`

## Notes

- Commit after each task or small group; use the format `type: summary`
- Never let a `core/` file call `vim.*`; `make lint` enforces it
- If a task needs a decision the design documents do not cover, stop and update the spec or plan first
