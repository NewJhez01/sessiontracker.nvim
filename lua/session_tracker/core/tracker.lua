-- Pure time accounting. Every time is passed in: `wall` (epoch seconds, for stamping intervals)
-- and `mono` (monotonic seconds, for all arithmetic).
local intervals = require("session_tracker.core.intervals")

local M = {}

function M.new(opts, wall, mono)
  return {
    idle_timeout = opts.idle_timeout,
    tick_interval = opts.tick_interval,
    focused = true,
    last_activity = mono,
    last_tick = mono,
    open_start = math.floor(wall),
    acc = 0,
    closed = {},
  }
end

local function close(s)
  if s.open_start then
    local len = math.floor(s.acc)
    if len > 0 then
      s.closed[#s.closed + 1] = { s.open_start, s.open_start + len }
    end
    s.open_start = nil
    s.acc = 0
  end
end

function M.tick(s, wall, mono)
  local elapsed = mono - s.last_tick
  -- Backwards or far too late: sleep or a clock jump. The gap is dropped, never counted.
  if elapsed < 0 or elapsed > 3 * s.tick_interval then
    close(s)
    s.last_tick = mono
    return
  end

  local from = s.open_start and s.last_tick or math.max(s.last_tick, s.last_activity)
  local to = math.min(mono, s.last_activity + s.idle_timeout)
  if s.focused and to > from then
    if not s.open_start then
      s.open_start = math.floor(wall - (mono - from))
      s.acc = 0
    end
    s.acc = s.acc + (to - from)
    if to < mono then
      close(s)
    end
  else
    close(s)
  end
  s.last_tick = mono
end

function M.set_focus(s, focused, wall, mono)
  M.tick(s, wall, mono)
  s.focused = focused
  if not focused then
    close(s)
  end
end

-- Returns the merged intervals and their total. The open interval is included, rounded down.
function M.result(s)
  local list = {}
  for _, iv in ipairs(s.closed) do
    list[#list + 1] = iv
  end
  if s.open_start and math.floor(s.acc) > 0 then
    list[#list + 1] = { s.open_start, s.open_start + math.floor(s.acc) }
  end
  local merged = intervals.merge(list)
  return merged, intervals.total(merged)
end

return M
