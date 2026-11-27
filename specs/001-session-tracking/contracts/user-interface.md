# Contract: User-Facing Interface

What the plugin exposes to the user. Tests assert against this document.

## Commands

| Command | Behaviour |
|---------|-----------|
| `:SessionStats` | Opens a read-only floating window with the current session: project, start time, active time, lines added, lines removed, commits. Values that cannot be determined show `unavailable`. Refreshes the git numbers asynchronously, then updates the window. |
| `:SessionHistory` | Opens a read-only floating window with totals for today and this week per project (time, lines, commits), and the list of recent sessions (newest first, sessions shorter than `min_session_seconds` hidden, running sessions marked `running`). With no sessions it shows `No sessions yet`. |

Both windows close with `q` or `<Esc>`. Neither command blocks the editor. Neither writes to the session files.

### `:SessionStats` output

```text
Session  my-project
Started  2026-11-25 09:12
Active   1h 42m
Lines    +312 / -87
Commits  3
```

For a project outside git: `Lines    unavailable` and `Commits  unavailable`.

### `:SessionHistory` output

```text
Today
  my-project        3h 05m   +510 / -120   5 commits
  dotfiles          0h 20m   unavailable   unavailable
This week
  my-project       12h 40m   +2210 / -870  21 commits
Recent sessions
  2026-11-25 09:12  my-project  1h 42m  running
  2026-11-24 14:03  my-project  2h 10m
```

Exact spacing is not part of the contract; the fields, their order and the `unavailable` wording are.

## Lua API

```lua
require("session_tracker").setup(opts)   -- optional; defaults work without it
```

`setup` is idempotent. Calling the plugin without `setup` starts it with defaults at `VimEnter`.

### Options

| Option | Type | Default |
|--------|------|---------|
| `idle_timeout` | number, seconds, `>= 10` | `300` |
| `checkpoint_interval` | number, seconds, `>= 10` | `60` |
| `min_session_seconds` | number, seconds, `>= 0` | `60` |
| `data_dir` | string, path | `vim.fn.stdpath("data") .. "/session-tracker"` |

## Messages to the user

Each of these is shown at most once per Neovim run, at `WARN` level, through `vim.notify`:

| Situation | Message gist |
|-----------|--------------|
| Data file damaged or unknown version | File moved to `corrupt/`, starting fresh. |
| Data folder not writable or disk full | History will not be saved this run. |
| tmux `focus-events` is off | Time may be over-counted while the pane is in the background; set `focus-events on`. |
| Invalid option value | Option name, value ignored, default used. |

## Files and directories

```text
<data_dir>/
├── sessions/   # one JSON file per session (see session-file.schema.json)
└── corrupt/    # files that failed validation, never modified
```

## External commands used

All leave the working tree and the real index untouched (`git write-tree` can add unreferenced objects to the repository, which git removes later), always asynchronous, with a timeout.

| Purpose | Command |
|---------|---------|
| Project root | `git rev-parse --show-toplevel` |
| Current branch | `git rev-parse --abbrev-ref HEAD` |
| Author | `git config user.email` |
| Build a tree of tracked files | a temporary index (in `stdpath("cache")`, deleted after use), `git add -u`, `git write-tree` |
| Count lines | `git diff-tree --numstat <baseline> <current>` |
| Count commits | `git log --branches --author=<email> --since=<epoch> --format=%H` |
| tmux check | `tmux show-options -gv focus-events` (only when `$TMUX` is set) |

No network access of any kind.
