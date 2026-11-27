local T = MiniTest.new_set()
local eq = MiniTest.expect.equality
local format = require("session_tracker.core.format")

T["durations are rounded down to the minute"] = function()
  eq(format.duration(0), "0m")
  eq(format.duration(59), "0m")
  eq(format.duration(119), "1m")
  eq(format.duration(59 * 60 + 59), "59m")
  eq(format.duration(3600), "1h 00m")
  eq(format.duration(1 * 3600 + 42 * 60 + 59), "1h 42m")
end

T["stats text follows the contract order"] = function()
  local lines = format.stats({
    project = "my-project",
    started = "2026-11-25 09:12",
    active_seconds = 1 * 3600 + 42 * 60,
    lines_added = 312,
    lines_removed = 87,
    commits = 3,
  })
  eq(lines, {
    "Session  my-project",
    "Started  2026-11-25 09:12",
    "Active   1h 42m",
    "Lines    +312 / -87",
    "Commits  3",
  })
end

T["unknown values read unavailable, never zero"] = function()
  local lines = format.stats({
    project = "p",
    started = "x",
    active_seconds = 0,
  })
  eq(lines[4], "Lines    unavailable")
  eq(lines[5], "Commits  unavailable")
end

T["zero is shown as zero when it is known"] = function()
  local lines = format.stats({
    project = "p",
    started = "x",
    active_seconds = 0,
    lines_added = 0,
    lines_removed = 0,
    commits = 0,
  })
  eq(lines[4], "Lines    +0 / -0")
  eq(lines[5], "Commits  0")
end

T["history text follows the contract"] = function()
  local out = format.history({
    today = {
      {
        project = "my-project",
        seconds = 3 * 3600 + 5 * 60,
        lines_added = 510,
        lines_removed = 120,
        commits = 5,
      },
      { project = "dotfiles", seconds = 20 * 60 },
    },
    week = {
      {
        project = "my-project",
        seconds = 12 * 3600 + 40 * 60,
        lines_added = 2210,
        lines_removed = 870,
        commits = 21,
      },
    },
    recent = {
      { started_at = 1, project = "my-project", active_seconds = 6120, running = true },
      { started_at = 2, project = "my-project", active_seconds = 7800, running = false },
    },
  }, function(t)
    return "date" .. t
  end)
  eq(out[1], "Today")
  eq(out[2], "  my-project  3h 05m  +510 / -120  5 commits")
  eq(out[3], "  dotfiles  0h 20m  unavailable  unavailable")
  eq(out[4], "This week")
  eq(out[5], "  my-project  12h 40m  +2210 / -870  21 commits")
  eq(out[6], "Recent sessions")
  eq(out[7], "  date1  my-project  1h 42m  running")
  eq(out[8], "  date2  my-project  2h 10m")
end

T["history with no sessions says so"] = function()
  eq(format.history({ empty = true }), { "No sessions yet" })
end

return T
