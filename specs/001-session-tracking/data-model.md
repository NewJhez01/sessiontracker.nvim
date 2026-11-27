# Data Model: Editor Session Tracking

Times are Unix epoch seconds (integers) unless stated. A value that cannot be determined is stored as `null`, never `0` (FR-007).

## Session file

One file per session: `<data_dir>/sessions/YYYYMMDD-HHMMSS-<pid>.json`. The full contract is in [contracts/session-file.schema.json](contracts/session-file.schema.json).

| Field | Type | Meaning |
|-------|------|---------|
| `schema_version` | integer | `1`. Any other value makes the file "unknown version" (set aside, FR-013). |
| `id` | string | The file name without extension. Unique per start time and process. |
| `project` | string | Repository root, or working directory outside a repository. |
| `is_repo` | boolean | Whether `project` is a git repository (explains `null` lines/commits). |
| `started_at` | integer | Session start. |
| `ended_at` | integer or null | Set on normal exit. `null` while running or after an abrupt end. |
| `last_checkpoint` | integer | Time of the most recent write. |
| `active_seconds` | integer | Total active time (sum of `intervals`). |
| `intervals` | array of `[start, end]` | Active periods, used for merging and day splitting. |
| `lines_added` | integer or null | Lines added, carried-over plus current. |
| `lines_removed` | integer or null | Lines removed, carried-over plus current. |
| `commits` | integer or null | Number of commits in the time window (equals the length of `commit_ids`). |
| `commit_ids` | array of strings or null | Full hashes of the counted commits, used only to de-duplicate project totals. `null` when `commits` is `null`. |
| `carried` | object | `{added, removed}` kept across branch switches. Lines already counted before the last baseline rebuild. |

Not stored: file contents, file names, typed text, remote URLs, branch names (FR-016). Commit hashes are stored, and nothing else about a commit.

## Derived values (computed, not stored)

- **Session status**: `ended` (has `ended_at`), `running` (no `ended_at`, checkpoint younger than 2 checkpoint intervals), `ended abruptly` (otherwise; shown ended at `last_checkpoint`).
- **Project day/week totals**: union of `intervals` of all sessions with the same `project`, clipped to the day or week, then summed. Lines and commits are attributed to the session's start day (a session is not split across days for lines and commits). Commits are de-duplicated across sessions by `commit_ids`. Sessions of the same project whose `intervals` overlap form a group (overlap is transitive: groups are connected components); the group's lines are the largest `lines_added` and the largest `lines_removed` among its members.
- **Week**: calendar week starting Monday, in local time. Period boundaries are passed into the pure core by the shell so the core never reads the clock or time zone.

## In-memory state (running session)

Owned by the pure core as plain tables:

| Field | Meaning |
|-------|---------|
| `focused` | Whether the window has focus. |
| `last_activity` | Monotonic time of the last interaction. |
| `last_tick` | Monotonic time of the last tick. |
| `open_interval_start` | Wall-clock start of the interval currently being counted, or `nil`. |
| `intervals`, `active_seconds` | As stored. |
| `baseline_tree`, `branch` | Shell-owned git handles; opaque strings to the core. |
| `last_diff` | Lines measured at the last checkpoint (`{added, removed}`), used when the branch changes. |

## State transitions

```text
                 focus + interaction within idle limit
   [idle/paused] ───────────────────────────────────────▶ [counting]
        ▲                                                    │
        └──── idle limit exceeded, FocusLost, or gap ────────┘
              (sleep) detected at a tick
```

- Counting adds `tick_elapsed` seconds per tick, but only while `focused` and `now - last_activity <= idle_timeout`.
- The idle timeout itself is counted (Assumptions in the spec): when the limit is first exceeded, the interval is closed at `last_activity + idle_timeout`.
- A tick that arrives later than `3 × tick interval` after the previous one is treated as sleep: the gap is discarded and counting restarts from the new tick.
- Writing: a checkpoint serialises the state to the session file atomically; `VimLeavePre` writes once more with `ended_at` set.

## Validation rules

- `schema_version == 1`; all required fields present with the right types.
- `intervals` are ordered, non-overlapping, `start <= end`, and `active_seconds` equals their total (a mismatch makes the file damaged).
- `lines_added`, `lines_removed`, `commits`, when not `null`, are integers `>= 0`.
- `started_at <= last_checkpoint`; `ended_at`, when present, is `>= started_at`.
- A file failing any rule is moved to `<data_dir>/corrupt/` with a timestamp suffix; it is never edited or deleted (FR-013).

## Settings

| Option | Default | Notes |
|--------|---------|-------|
| `idle_timeout` | `300` seconds | FR-003/FR-004. |
| `checkpoint_interval` | `60` seconds | FR-010. |
| `min_session_seconds` | `60` | Shorter sessions are stored but hidden from the history list. |
| `data_dir` | `stdpath("data") .. "/session-tracker"` | FR-017. |

Invalid values (wrong type, below a minimum) fall back to the default and are reported once.
