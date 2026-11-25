# Quickstart: Validating Session Tracking

Runnable checks that prove the feature works end to end. Details of each interface are in [contracts/user-interface.md](contracts/user-interface.md) and [data-model.md](data-model.md).

## Prerequisites

- Neovim 0.12+, `git` 2.30+, `make`
- `stylua` and `luacheck` for lint (`brew install stylua luacheck`)
- Optional: `tmux` for the focus check

## 1. Automated checks

```sh
make bootstrap      # fetch mini.nvim into .deps/
make test           # unit + integration tests
make lint           # stylua --check, luacheck, pure-core check
```

Expected: all tests pass; lint reports no errors; `check-pure-core.sh` reports that `core/` contains no `vim.` reference.

## 2. Try it in a throwaway Neovim

```sh
nvim --cmd "set rtp+=$PWD" -c "lua require('session_tracker').setup({ data_dir = '/tmp/st-demo' })" some_file.lua
```

1. Type for a minute, then run `:SessionStats`. Expect the project, a start time, an active time near one minute, and `+N / -M` lines.
2. Switch to another application for a minute and come back. Expect the active time not to include that minute.
3. Leave the window focused and do nothing for longer than `idle_timeout`. Expect the idle period not to be counted.
4. Run `ls /tmp/st-demo/sessions`. Expect one file for this session, updated roughly every checkpoint.

## 3. Crash safety

```sh
kill -9 <nvim pid>
```

Start Neovim again and run `:SessionHistory`. Expect the killed session with its time up to the last checkpoint, marked as ended abruptly.

Damaged file: write garbage into a session file and start Neovim. Expect a single warning, the file moved to `/tmp/st-demo/corrupt/`, and a normal start.

## 4. Lines and commits

In a git repository: edit a tracked file (add 3 lines, remove 1), run `:SessionStats` (expect `+3 / -1`), commit from another terminal, run it again (expect `Commits 1`). Switch branch and check that the lines already counted stay and the commit count does not change. In a folder that is not a repository, expect `unavailable` for both.

## 5. Several instances

Open two Neovim instances (same project) for a few minutes. Run `:SessionHistory`. Expect two stored sessions and a project total no larger than the real elapsed time.

## 6. Startup cost

```sh
scripts/startup-bench.sh
```

Expected: the difference with and without the plugin is under 5 ms.

## 7. tmux

Inside tmux with `focus-events off`, start Neovim. Expect one warning about focus events. Set `set -g focus-events on`, restart, and expect no warning and correct pause when switching panes.

## Success criteria mapping

| Check | Spec items |
|-------|-----------|
| 2 | SC-001, SC-002, FR-003, FR-004 |
| 3 | SC-003, FR-010, FR-011, FR-013 |
| 4 | SC-005, FR-008, FR-009, FR-007 |
| 5 | SC-006, FR-012, FR-014 |
| 6 | SC-004, FR-015 |
| 1 | SC-007, FR-016 (no network calls in code; checked by test), FR-018 |
