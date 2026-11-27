local intervals = require("session_tracker.core.intervals")

local M = {}

local function is_int(v)
  return type(v) == "number" and v == math.floor(v)
end

local function nonneg_or_nil(v)
  return v == nil or (is_int(v) and v >= 0)
end

-- meta: { id, project, is_repo, started_at }; git: nil or
-- { lines_added, lines_removed, commit_ids, carried }. Unknown git values stay nil, never 0.
function M.build(meta, list, seconds, now, git, ended)
  local rec = {
    schema_version = 1,
    id = meta.id,
    project = meta.project,
    is_repo = meta.is_repo,
    started_at = meta.started_at,
    ended_at = ended and now or nil,
    last_checkpoint = now,
    active_seconds = seconds,
    intervals = list,
    carried = { added = 0, removed = 0 },
  }
  if git then
    rec.lines_added = git.lines_added
    rec.lines_removed = git.lines_removed
    rec.commit_ids = git.commit_ids
    rec.commits = git.commit_ids and #git.commit_ids or nil
    rec.carried = git.carried or rec.carried
  end
  return rec
end

-- Returns true, or false and the reason (rules per data-model.md "Validation rules").
function M.validate(r)
  if type(r) ~= "table" then
    return false, "not an object"
  end
  if r.schema_version ~= 1 then
    return false, "unknown schema_version"
  end
  if type(r.id) ~= "string" or not r.id:match("^%d%d%d%d%d%d%d%d%-%d%d%d%d%d%d%-%d+$") then
    return false, "bad id"
  end
  if type(r.project) ~= "string" or r.project == "" then
    return false, "bad project"
  end
  if type(r.is_repo) ~= "boolean" then
    return false, "bad is_repo"
  end
  if not (is_int(r.started_at) and r.started_at >= 0) then
    return false, "bad started_at"
  end
  if not (is_int(r.last_checkpoint) and r.last_checkpoint >= r.started_at) then
    return false, "bad last_checkpoint"
  end
  if r.ended_at ~= nil and not (is_int(r.ended_at) and r.ended_at >= r.started_at) then
    return false, "bad ended_at"
  end
  if not (is_int(r.active_seconds) and r.active_seconds >= 0) then
    return false, "bad active_seconds"
  end
  if type(r.intervals) ~= "table" then
    return false, "bad intervals"
  end
  local prev_end = -1
  for _, iv in ipairs(r.intervals) do
    if
      type(iv) ~= "table"
      or not is_int(iv[1])
      or not is_int(iv[2])
      or iv[1] > iv[2]
      or iv[1] < prev_end
    then
      return false, "bad intervals"
    end
    prev_end = iv[2]
  end
  if intervals.total(r.intervals) ~= r.active_seconds then
    return false, "active_seconds does not match intervals"
  end
  for _, k in ipairs({ "lines_added", "lines_removed", "commits" }) do
    if not nonneg_or_nil(r[k]) then
      return false, "bad " .. k
    end
  end
  if r.commit_ids ~= nil then
    if type(r.commit_ids) ~= "table" then
      return false, "bad commit_ids"
    end
    for _, h in ipairs(r.commit_ids) do
      if type(h) ~= "string" or not h:match("^%x+$") or #h < 40 then
        return false, "bad commit_ids"
      end
    end
    if r.commits ~= #r.commit_ids then
      return false, "commits does not match commit_ids"
    end
  elseif r.commits ~= nil then
    return false, "commits without commit_ids"
  end
  local c = r.carried
  if type(c) ~= "table" or not (nonneg_or_nil(c.added) and c.added ~= nil) then
    return false, "bad carried"
  end
  if not (nonneg_or_nil(c.removed) and c.removed ~= nil) then
    return false, "bad carried"
  end
  return true
end

-- A running session whose checkpoint is older than 2 intervals is shown as ended abruptly.
function M.status(r, now, checkpoint_interval)
  if r.ended_at then
    return "ended"
  end
  if now - r.last_checkpoint < 2 * checkpoint_interval then
    return "running"
  end
  return "ended abruptly"
end

return M
