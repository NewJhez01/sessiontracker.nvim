local T = MiniTest.new_set()
local eq = MiniTest.expect.equality
local lines = require("session_tracker.core.lines")

T["numstat is summed"] = function()
  eq(lines.parse_numstat("3\t1\ta.lua\n10\t0\tdir/b.lua\n"), { added = 13, removed = 1 })
end

T["binary files and blank output count nothing"] = function()
  eq(lines.parse_numstat("-\t-\timage.png\n2\t2\tc.lua\n"), { added = 2, removed = 2 })
  eq(lines.parse_numstat(""), { added = 0, removed = 0 })
  eq(lines.parse_numstat(nil), { added = 0, removed = 0 })
end

T["file names with spaces and tabs in the path are fine"] = function()
  eq(lines.parse_numstat("1\t2\tmy file.lua\n"), { added = 1, removed = 2 })
end

T["totals add the carried lines to the current diff"] = function()
  local added, removed = lines.totals({ added = 5, removed = 2 }, { added = 3, removed = 1 })
  eq({ added, removed }, { 8, 3 })
end

T["a baseline rebuild carries the last measured lines over"] = function()
  local carried = lines.carry({ added = 5, removed = 2 }, { added = 3, removed = 1 })
  eq(carried, { added = 8, removed = 3 })
  local added, removed = lines.totals(carried, { added = 0, removed = 0 })
  eq({ added, removed }, { 8, 3 })
end

T["totals are never negative"] = function()
  local added, removed = lines.totals({ added = 0, removed = 0 }, { added = -4, removed = -1 })
  eq({ added, removed }, { 0, 0 })
end

return T
