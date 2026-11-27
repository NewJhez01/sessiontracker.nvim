local T = MiniTest.new_set()
local eq = MiniTest.expect.equality
local session = require("session_tracker.core.session")

local function good()
  return {
    schema_version = 1,
    id = "20261125-091200-4242",
    project = "/p",
    is_repo = true,
    started_at = 1000,
    last_checkpoint = 1100,
    active_seconds = 40,
    intervals = { { 1000, 1030 }, { 1050, 1060 } },
    lines_added = 3,
    lines_removed = 1,
    commits = 1,
    commit_ids = { string.rep("a", 40) },
    carried = { added = 0, removed = 0 },
  }
end

T["a good record is valid, with nulls allowed"] = function()
  eq(session.validate(good()), true)
  local r = good()
  r.lines_added, r.lines_removed, r.commits, r.commit_ids, r.ended_at = nil, nil, nil, nil, nil
  eq(session.validate(r), true)
end

local bad = {
  schema_version = 2,
  id = "nope",
  started_at = "x",
  ended_at = 10,
  last_checkpoint = 900,
  active_seconds = 41,
  intervals = { { 1050, 1060 }, { 1000, 1030 } },
  lines_added = -1,
  lines_removed = 1.5,
  commits = 2,
  carried = { added = -1, removed = 0 },
  project = "",
  is_repo = "yes",
  commit_ids = { "zz" },
}

for field, value in pairs(bad) do
  T["rejects bad " .. field] = function()
    local r = good()
    r[field] = value
    local ok, err = session.validate(r)
    eq(ok, false)
    eq(type(err), "string")
  end
end

T["rejects reversed intervals"] = function()
  local r = good()
  r.intervals = { { 1030, 1000 } }
  r.active_seconds = 0
  eq((session.validate(r)), false)
end

T["rejects a non-table"] = function()
  eq((session.validate("x")), false)
end

T["status is derived from end time and checkpoint age"] = function()
  local r = good()
  eq(session.status(r, 1110, 60), "running")
  eq(session.status(r, 1100 + 121, 60), "ended abruptly")
  r.ended_at = 1100
  eq(session.status(r, 99999, 60), "ended")
end

return T
