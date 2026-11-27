local M = {}

-- Seconds rounded down to the minute; never rounded up.
function M.duration(seconds)
  local minutes = math.floor(seconds / 60)
  if minutes < 60 then
    return string.format("%dm", minutes)
  end
  return string.format("%dh %02dm", math.floor(minutes / 60), minutes % 60)
end

local function lines_text(added, removed)
  if added == nil or removed == nil then
    return "unavailable"
  end
  return string.format("+%d / -%d", added, removed)
end

-- s: { project, started (text), active_seconds, lines_added, lines_removed, commits }
function M.stats(s)
  return {
    "Session  " .. s.project,
    "Started  " .. s.started,
    "Active   " .. M.duration(s.active_seconds),
    "Lines    " .. lines_text(s.lines_added, s.lines_removed),
    "Commits  " .. (s.commits == nil and "unavailable" or tostring(s.commits)),
  }
end

return M
