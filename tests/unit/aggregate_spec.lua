local T = MiniTest.new_set()
local eq = MiniTest.expect.equality
local aggregate = require("session_tracker.core.aggregate")

local H1, H2, H3 = string.rep("a", 40), string.rep("b", 40), string.rep("c", 40)
local DAY = 86400
-- A Monday 00:00 (epoch day 4 is a Thursday, so 1970-01-05 is the first Monday)
local MON = 4 * DAY
local TODAY = MON + 2 * DAY -- Wednesday

local function rec(id, project, ivs, extra)
  local last = ivs[#ivs] and ivs[#ivs][2] or 0
  local r = {
    id = id,
    project = project,
    started_at = ivs[1] and ivs[1][1] or 0,
    last_checkpoint = last,
    ended_at = last,
    intervals = ivs,
    active_seconds = 0,
    carried = { added = 0, removed = 0 },
  }
  for _, iv in ipairs(ivs) do
    r.active_seconds = r.active_seconds + iv[2] - iv[1]
  end
  for k, v in pairs(extra or {}) do
    r[k] = v
  end
  return r
end

local function opts(extra)
  return vim.tbl_extend("force", {
    now = TODAY + 3600,
    day = { TODAY, TODAY + DAY },
    week = { MON, MON + 7 * DAY },
    min_session_seconds = 60,
    running_window = 120,
  }, extra or {})
end

local function find(list, project)
  for _, e in ipairs(list) do
    if e.project == project then
      return e
    end
  end
end

T["empty input is flagged"] = function()
  eq(aggregate.build({}, opts()).empty, true)
end

T["day and week totals per project"] = function()
  local r = {
    rec("1", "p", { { TODAY + 100, TODAY + 700 } }, { lines_added = 5, lines_removed = 1 }),
    rec("2", "p", { { MON + 100, MON + 400 } }, { lines_added = 2, lines_removed = 0 }),
  }
  local h = aggregate.build(r, opts())
  eq(find(h.today, "p").seconds, 600)
  eq(find(h.week, "p").seconds, 900)
  eq(find(h.week, "p").lines_added, 7)
end

T["overlapping time from simultaneous sessions counts once"] = function()
  local r = {
    rec("1", "p", { { TODAY + 100, TODAY + 700 } }),
    rec("2", "p", { { TODAY + 400, TODAY + 1000 } }),
  }
  eq(find(aggregate.build(r, opts()).today, "p").seconds, 900)
end

T["a commit seen by two sessions counts once"] = function()
  local r = {
    rec("1", "p", { { TODAY + 100, TODAY + 700 } }, { commits = 2, commit_ids = { H1, H2 } }),
    rec("2", "p", { { TODAY + 400, TODAY + 1000 } }, { commits = 2, commit_ids = { H2, H3 } }),
  }
  eq(find(aggregate.build(r, opts()).today, "p").commits, 3)
end

T["overlapping sessions give the largest lines, transitively"] = function()
  local r = {
    rec("1", "p", { { TODAY + 100, TODAY + 500 } }, { lines_added = 10, lines_removed = 4 }),
    rec("2", "p", { { TODAY + 400, TODAY + 900 } }, { lines_added = 30, lines_removed = 2 }),
    rec("3", "p", { { TODAY + 800, TODAY + 1200 } }, { lines_added = 20, lines_removed = 8 }),
    rec("4", "p", { { TODAY + 5000, TODAY + 5500 } }, { lines_added = 1, lines_removed = 1 }),
  }
  local p = find(aggregate.build(r, opts()).today, "p")
  eq({ p.lines_added, p.lines_removed }, { 31, 9 })
end

T["time across midnight is split between the days"] = function()
  local r =
    { rec("1", "p", { { TODAY - 600, TODAY + 300 } }, { lines_added = 3, lines_removed = 0 }) }
  local h = aggregate.build(r, opts())
  eq(find(h.today, "p").seconds, 300)
  eq(find(h.today, "p") and find(h.today, "p").lines_added, nil)
  eq(find(h.week, "p").seconds, 900)
  eq(find(h.week, "p").lines_added, 3)
end

T["missing lines and commits stay unavailable"] = function()
  local r = { rec("1", "p", { { TODAY + 100, TODAY + 700 } }) }
  local p = find(aggregate.build(r, opts()).today, "p")
  eq(p.lines_added, nil)
  eq(p.commits, nil)
end

T["short sessions are hidden from the list but still counted"] = function()
  local r = {
    rec("1", "p", { { TODAY + 100, TODAY + 130 } }),
    rec("2", "p", { { TODAY + 200, TODAY + 900 } }),
  }
  local h = aggregate.build(r, opts())
  eq(#h.recent, 1)
  eq(h.recent[1].id, "2")
  eq(find(h.today, "p").seconds, 730)
end

T["running sessions are marked and the list is newest first"] = function()
  local live = rec("2", "p", { { TODAY + 3000, TODAY + 3500 } }, { ended_at = vim.NIL })
  live.ended_at = nil
  live.last_checkpoint = TODAY + 3550
  local h = aggregate.build({ rec("1", "p", { { TODAY + 100, TODAY + 700 } }), live }, opts())
  eq(h.recent[1].id, "2")
  eq(h.recent[1].running, true)
  eq(h.recent[2].running, false)
end

return T
