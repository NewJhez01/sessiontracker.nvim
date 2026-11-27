local intervals = require("session_tracker.core.intervals")

local M = {}

local RECENT_LIMIT = 20

local function span(r)
  return r.started_at, r.ended_at or r.last_checkpoint
end

-- Sessions of one project that overlap, directly or through a chain, form a group.
local function groups(list)
  table.sort(list, function(a, b)
    return a.started_at < b.started_at
  end)
  local out, cur, cur_end = {}, nil, nil
  for _, r in ipairs(list) do
    local s, e = span(r)
    if cur and s <= cur_end then
      cur[#cur + 1] = r
      cur_end = math.max(cur_end, e)
    else
      cur, cur_end = { r }, e
      out[#out + 1] = cur
    end
  end
  return out
end

-- Totals for the sessions of one project within [from, to).
local function project_totals(project, list, from, to)
  local clipped, started = {}, {}
  for _, r in ipairs(list) do
    clipped[#clipped + 1] = intervals.clip(r.intervals, from, to)
    if r.started_at >= from and r.started_at < to then
      started[#started + 1] = r
    end
  end
  local entry = { project = project, seconds = intervals.total(intervals.union(clipped)) }

  local seen, count, any_ids = {}, 0, false
  for _, r in ipairs(started) do
    if r.commit_ids then
      any_ids = true
      for _, id in ipairs(r.commit_ids) do
        if not seen[id] then
          seen[id] = true
          count = count + 1
        end
      end
    end
  end
  if any_ids then
    entry.commits = count
  end

  local added, removed, any_lines = 0, 0, false
  for _, g in ipairs(groups(started)) do
    local ga, gr, known = 0, 0, false
    for _, r in ipairs(g) do
      if r.lines_added ~= nil and r.lines_removed ~= nil then
        known = true
        ga, gr = math.max(ga, r.lines_added), math.max(gr, r.lines_removed)
      end
    end
    if known then
      any_lines = true
      added, removed = added + ga, removed + gr
    end
  end
  if any_lines then
    entry.lines_added, entry.lines_removed = added, removed
  end
  return entry
end

local function period(by_project, from, to)
  local out = {}
  for project, list in pairs(by_project) do
    local entry = project_totals(project, list, from, to)
    local started = false
    for _, r in ipairs(list) do
      started = started or (r.started_at >= from and r.started_at < to)
    end
    if entry.seconds > 0 or started then
      out[#out + 1] = entry
    end
  end
  table.sort(out, function(a, b)
    if a.seconds ~= b.seconds then
      return a.seconds > b.seconds
    end
    return a.project < b.project
  end)
  return out
end

-- records: validated session records. o: { now, day = {from, to}, week = {from, to},
-- min_session_seconds, running_window } with the period bounds in epoch seconds.
function M.build(records, o)
  local by_project = {}
  for _, r in ipairs(records) do
    by_project[r.project] = by_project[r.project] or {}
    table.insert(by_project[r.project], r)
  end

  local recent = {}
  for _, r in ipairs(records) do
    if r.active_seconds >= o.min_session_seconds then
      recent[#recent + 1] = {
        id = r.id,
        project = r.project,
        started_at = r.started_at,
        active_seconds = r.active_seconds,
        running = r.ended_at == nil and o.now - r.last_checkpoint <= o.running_window,
      }
    end
  end
  table.sort(recent, function(a, b)
    if a.started_at ~= b.started_at then
      return a.started_at > b.started_at
    end
    return a.id > b.id
  end)
  for i = #recent, RECENT_LIMIT + 1, -1 do
    recent[i] = nil
  end

  return {
    empty = #recent == 0,
    today = period(by_project, o.day[1], o.day[2]),
    week = period(by_project, o.week[1], o.week[2]),
    recent = recent,
  }
end

return M
