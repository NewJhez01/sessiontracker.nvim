local T = MiniTest.new_set()
local eq = MiniTest.expect.equality
local tracker = require("session_tracker.core.tracker")

-- wall = 1000 + mono unless a test says otherwise
local function new()
  return tracker.new({ idle_timeout = 10, tick_interval = 5 }, 1000, 0)
end

local function tick(s, mono, wall)
  tracker.tick(s, wall or (1000 + mono), mono)
end

T["counts while focused and active"] = function()
  local s = new()
  for t = 5, 30, 5 do
    s.last_activity = t
    tick(s, t)
  end
  local intervals, seconds = tracker.result(s)
  eq(seconds, 30)
  eq(intervals, { { 1000, 1030 } })
end

T["stops after the idle limit, which itself is counted"] = function()
  local s = new()
  for t = 5, 40, 5 do
    tick(s, t)
  end
  local _, seconds = tracker.result(s)
  eq(seconds, 10)
end

T["pauses on focus lost and resumes on activity"] = function()
  local s = new()
  s.last_activity = 5
  tick(s, 5)
  s.last_activity = 12
  tracker.set_focus(s, false, 1012, 12)
  tick(s, 20)
  s.last_activity = 30
  tracker.set_focus(s, true, 1030, 30)
  tick(s, 35)
  local intervals, seconds = tracker.result(s)
  eq(seconds, 12 + 5)
  eq(#intervals, 2)
end

T["resumes counting after idle when activity returns"] = function()
  local s = new()
  for t = 5, 50, 5 do
    tick(s, t)
  end
  s.last_activity = 50
  tick(s, 55)
  local _, seconds = tracker.result(s)
  eq(seconds, 10 + 5)
end

T["a late tick is treated as sleep and the gap is dropped"] = function()
  local s = new()
  s.last_activity = 5
  tick(s, 5)
  s.last_activity = 1000
  tick(s, 1000)
  local _, seconds = tracker.result(s)
  eq(seconds, 5)
end

T["a wall clock that goes backwards never yields negative time"] = function()
  local s = new()
  s.last_activity = 5
  tick(s, 5, 1005)
  s.last_activity = 10
  tick(s, 10, 100)
  s.last_activity = 15
  tick(s, 15, 105)
  local intervals, seconds = tracker.result(s)
  eq(seconds >= 0, true)
  for _, iv in ipairs(intervals) do
    eq(iv[2] >= iv[1], true)
  end
  eq(seconds, require("session_tracker.core.intervals").total(intervals))
end

T["active seconds equal the sum of the intervals"] = function()
  local s = new()
  for t = 5, 100, 5 do
    if t % 40 == 0 then
      s.last_activity = t
    end
    tick(s, t)
  end
  local intervals, seconds = tracker.result(s)
  eq(seconds, require("session_tracker.core.intervals").total(intervals))
end

return T
