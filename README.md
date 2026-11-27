# session-tracker.nvim

A small Neovim plugin that tracks your coding sessions: how long you were actively working, how many lines you added and removed, and how many commits you made. Everything stays on your machine.

## Install

lazy.nvim:

```lua
{ "your-name/session-tracker.nvim", opts = {} }
```

From a local checkout:

```lua
{ dir = "~/Projects/session-tracker.nvim", opts = {} }
```

`setup` is optional. Without it the plugin starts with defaults at `VimEnter`. Requires Neovim 0.12+ and, for lines and commits, git 2.30+.

## Commands

| Command | Shows |
|---------|-------|
| `:SessionStats` | The current session: project, start, active time, lines, commits. |
| `:SessionHistory` | Today and this week per project, and recent sessions. |

Both open a read-only floating window; close it with `q` or `<Esc>`. Neither blocks the editor.

## Options

| Option | Default | Meaning |
|--------|---------|---------|
| `idle_timeout` | `300` | Seconds without interaction before time stops counting (min 10). |
| `checkpoint_interval` | `60` | Seconds between saves (min 10). |
| `min_session_seconds` | `60` | Shorter sessions are hidden from the recent list (still counted in totals). |
| `data_dir` | `stdpath("data") .. "/session-tracker"` | Where sessions are stored. |

Invalid values are ignored with a single warning.

## What is measured

- **Active time**: time the Neovim window is focused and you interacted within `idle_timeout`. Works in tmux (see below). Sleep gaps are not counted. Durations are rounded down to the minute.
- **Lines**: added and removed in tracked files since the session started, measured against a snapshot taken at the start. Changes that existed before the session are excluded. New files count once staged or committed. A branch switch keeps the lines already counted.
- **Commits**: commits authored by your configured `user.email`, made since the session started, on any local branch. Amending or switching branches does not change the count.
- Outside a git repository, lines and commits show `unavailable`.
- Several windows: overlapping time is counted once in project and history totals; a commit is counted once; overlapping sessions of a project contribute the largest line count, not the sum. Weeks start on Monday (local time). Lines and commits belong to the day the session started; time is split across midnight.

## tmux

tmux only forwards focus changes with `set -g focus-events on`. Without it, time may be over-counted while the pane is in the background and the plugin warns once.

## Data

One JSON file per session in `<data_dir>/sessions/`, written atomically at every checkpoint and on exit, so a crash loses at most one checkpoint interval. The format is described in `specs/001-session-tracking/contracts/session-file.schema.json`. Unreadable files are moved untouched to `<data_dir>/corrupt/`.

## Privacy

Records hold only the project path, timestamps, counts and commit hashes. No file contents or names, no remotes, and no network access of any kind. Git is run asynchronously with a timeout; your index and working tree are never modified (a temporary copy of the index is used).

## Known limitations

- Untracked files are not counted until staged.
- Lines come from tracked-file diffs, so a rewrite of a whole file counts fully.
- Time is attributed to the focused Neovim only; it cannot tell what you are doing elsewhere.
- Windows is not supported yet.

## Development

```sh
make bootstrap   # fetch mini.nvim
make test        # unit + integration
make lint        # stylua, luacheck, pure-core check
make bench       # startup cost must stay under 5 ms
```

Developed spec-first with Spec Kit; see `specs/001-session-tracking/`.
