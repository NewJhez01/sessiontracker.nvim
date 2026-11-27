# Research: Editor Session Tracking

Each entry: what was decided, why, and what else was considered.

## R1. Test framework

- **Decision**: `mini.test` (from `mini.nvim`), run headless, for both pure-core and integration tests. It is fetched into a git-ignored `.deps/` folder by a bootstrap script, so nothing is vendored.
- **Rationale**: one runner, no external binaries, works with `nvim --headless`, supports child Neovim processes for integration tests. The pure core needs no Neovim API, so its tests stay fast and deterministic.
- **Alternatives**: `plenary.nvim` busted (heavier, extra dependency, less actively developed for new work); `busted` plus LuaRocks (needs a second Lua toolchain, cannot test the Neovim shell).

## R2. Where files live: one file per session

- **Decision**: each session is its own JSON file in `<data_dir>/sessions/`, named `YYYYMMDD-HHMMSS-<pid>.json`. A write goes to a temp file in the same folder and is then renamed over the target (atomic on macOS and Linux).
- **Rationale**: several Neovim instances never write the same file, so no locks and no merge logic are needed (FR-012). A crash mid-write leaves the old file intact (FR-011). The date prefix lets history skip old files without reading them. A damaged file affects only that session (FR-013).
- **Alternatives**: one shared JSON/SQLite file (needs locking or a native dependency); append-only log (needs compaction and handles partial lines).

## R3. Measuring active time without slowing typing

- **Decision**: event handlers only store the current monotonic timestamp in a variable (`last_activity`). A single repeating timer (every 5 s) does all arithmetic: it adds the elapsed time since the previous tick when the window is focused and `now - last_activity <= idle_timeout`.
- **Rationale**: the typing path costs one clock read and one assignment (Principle II). Using the monotonic clock excludes sleep on macOS and avoids clock-change errors. If a tick arrives much later than expected (sleep, suspend), the gap is discarded.
- **Events counted as interaction**: `InsertCharPre`, `TextChanged`, `TextChangedI`, `CursorMoved`, `CursorMovedI`, `ModeChanged`, `CmdlineEnter`, `FocusGained`. Cursor events are cheap because the handler is a single assignment.
- **Alternatives**: timestamp every event into a list (grows without bound); compute on every event (cost on typing path).

## R4. Focus inside tmux

- **Decision**: use `FocusGained` and `FocusLost`. Inside tmux these only arrive when tmux has `focus-events on`. At startup, when `$TMUX` is set, check once, asynchronously, with `tmux show-options -gv focus-events`, and warn once if it is `off`.
- **Rationale**: it is the only portable signal. Without it, a focused-looking window in a background tmux pane would be counted.
- **Alternatives**: polling tmux for the active pane (extra processes every few seconds, tmux-specific); ignoring the problem (silently wrong numbers, violates Principle III).

## R5. Counting lines without counting noise from before the session

- **Decision**: at session start, record a **baseline tree**: copy the repository index to a temporary index, update tracked files into it (`git add -u`), and `git write-tree`. At each tick, build the same kind of **current tree** and compute `git diff-tree --numstat <baseline> <current>`. Lines are the sum of the added and removed columns (binary files are skipped).
- **Rationale**: it ignores everything that existed before the session (spec FR-008) and never touches the user's real index or working tree. Tracked files only matches the clarified rule; files staged as new are already in the index copy, so they count.
- **Cost note**: the temporary index lives in `stdpath("cache")` (never inside the repository), is created per refresh and deleted afterwards, and stale ones are removed at startup. `write-tree` may add unreferenced tree/blob objects to the repository's object store; git's normal garbage collection removes them. This is the one write the plugin makes to a repository, and the README documents it.
- **Branch switch**: each checkpoint (and `FocusGained`) reads the current branch. When it changes, the lines measured at the last checkpoint are added to a carried-over total and the baseline is rebuilt, so the switch adds nothing (FR-008). Lines typed after the last checkpoint and before the switch can be missed (at most one checkpoint interval of edits); this is a documented limitation.
- **Frequency**: the git calls run on the checkpoint timer (60 s) and on `:SessionStats`, not every 5 s, and always asynchronously.
- **Alternatives**: `git diff <start_commit>` (counts pre-existing uncommitted work, breaks on commits and switches); counting edits in Neovim buffers (counts formatter and paste noise, misses external changes; spec requires repository-based numbers); `git stash create` (fails on a clean tree).

## R6. Counting commits

- **Decision**: `git log --branches --author=<user.email> --since=<session start epoch> --format=%H`, and count the lines. The user email comes from `git config user.email`.
- **Rationale**: matches the clarified rule (time window, any local branch). `git log` already de-duplicates commits reachable from several branches. Rebases create new commits and are counted by their new commit date, which is the accepted behaviour.
- **Alternatives**: counting HEAD movement (breaks on branch switch, which the user explicitly ruled out); including remote branches (counts other people's pulled work only if they share the author email, but also double counts pushes).
- **Edge**: if `user.email` is empty, commits are shown as unavailable.

## R7. Project and baseline resolution

- **Decision**: `git rev-parse --show-toplevel` from the starting directory, run asynchronously after startup. Until it returns, the session uses the working directory; when it returns, the project is updated. If git is missing or the directory is not a repository, project is the working directory and lines and commits are unavailable.
- **Rationale**: nothing blocks `VimEnter`; the data stays honest (FR-005, FR-007, FR-015).

## R8. Merging overlapping time across sessions

- **Decision**: each session file stores its active time as a list of `[start, end]` epoch intervals (merged only when they touch or overlap, so the total always equals the counted ticks and nothing is rounded up). Project totals for a day or week clip intervals to the period, take their union across all sessions of that project, and sum the result. The pure core owns this logic.
- **Rationale**: this is the only way to count each moment once (clarification) and to attribute time across midnight correctly. A day of work is a few hundred intervals at most.
- **Alternatives**: store only a total (cannot merge or split across days).

## R9. Startup cost

- **Decision**: `plugin/session_tracker.lua` only registers two user commands and one `VimEnter` autocmd that calls `vim.schedule` (or, if `vim.v.vim_did_enter` is already `1` because a plugin manager loaded the plugin late, schedules the start immediately). The `require` of the real modules, git probing, timers and file reads happen after the UI is drawn.
- **Rationale**: Principle II, under 5 ms measured with `--startuptime`. A small benchmark script is part of the quickstart.

## R10. Linting and formatting

- **Decision**: `stylua` for formatting and `luacheck` for linting, run through a `Makefile`. A custom check script fails the build if any file under `lua/session_tracker/core/` mentions `vim.`.
- **Rationale**: the "pure core" rule (Principle V) is enforced by a machine, not by review.
- **Alternatives**: `lua-language-server` diagnostics only (heavier to run in scripts).
- **Note**: neither tool is installed on this machine yet; installing them is a first task (`brew install stylua luacheck`).

## R11. Showing results

- **Decision**: results open in a small read-only floating window (`q` or `<Esc>` closes it). Text is produced by a pure formatter in the core and placed into the buffer by the shell.
- **Rationale**: works with any statusline and no extra dependency; the formatter is unit-testable. A statusline component is out of scope for v1.

## R12. Stale and running sessions

- **Decision**: a session file with no end time is shown as **running** if its last checkpoint is less than 2 checkpoint intervals old, otherwise as **ended abruptly** at its last checkpoint. No process inspection is needed.
- **Rationale**: simple, no PID reuse problems, honest about what is known.
