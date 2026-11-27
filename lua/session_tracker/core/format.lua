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

local function commits_text(n)
  if n == nil then
    return "unavailable"
  end
  return n .. (n == 1 and " commit" or " commits")
end

local function hours_minutes(seconds)
  local minutes = math.floor(seconds / 60)
  return string.format("%dh %02dm", math.floor(minutes / 60), minutes % 60)
end

local function history_row(e)
  return string.format(
    "  %s  %s  %s  %s",
    e.project,
    hours_minutes(e.seconds),
    lines_text(e.lines_added, e.lines_removed),
    commits_text(e.commits)
  )
end

-- h: result of aggregate.build; date(epoch) -> text. Exact spacing is not part of the contract.
function M.history(h, date)
  if h.empty then
    return { "No sessions yet" }
  end
  local out = { "Today" }
  for _, e in ipairs(h.today) do
    out[#out + 1] = history_row(e)
  end
  out[#out + 1] = "This week"
  for _, e in ipairs(h.week) do
    out[#out + 1] = history_row(e)
  end
  out[#out + 1] = "Recent sessions"
  for _, r in ipairs(h.recent) do
    out[#out + 1] = string.format(
      "  %s  %s  %s%s",
      date(r.started_at),
      r.project,
      M.duration(r.active_seconds),
      r.running and "  running" or ""
    )
  end
  return out
end

return M
