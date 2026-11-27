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

return T
