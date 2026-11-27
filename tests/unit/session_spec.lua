local T = MiniTest.new_set()
local eq = MiniTest.expect.equality
local session = require("session_tracker.core.session")

local meta = { id = "20261125-091200-4242", project = "/p", is_repo = true, started_at = 1000 }

T["new record has the identity fields and unknown git values stay nil"] = function()
  local rec = session.build(meta, {}, 0, 1000, nil, false)
  eq(rec.schema_version, 1)
  eq(rec.id, meta.id)
  eq(rec.project, "/p")
  eq(rec.is_repo, true)
  eq(rec.started_at, 1000)
  eq(rec.last_checkpoint, 1000)
  eq(rec.ended_at, nil)
  eq(rec.lines_added, nil)
  eq(rec.lines_removed, nil)
  eq(rec.commits, nil)
  eq(rec.commit_ids, nil)
  eq(rec.carried, { added = 0, removed = 0 })
  eq(rec.active_seconds, 0)
end

T["tracker state is copied into the record"] = function()
  local rec = session.build(meta, { { 1000, 1030 } }, 30, 1040, nil, false)
  eq(rec.intervals, { { 1000, 1030 } })
  eq(rec.active_seconds, 30)
  eq(rec.last_checkpoint, 1040)
end

T["ending sets ended_at"] = function()
  local rec = session.build(meta, {}, 0, 1500, nil, true)
  eq(rec.ended_at, 1500)
end

T["git values are stored when known"] = function()
  local git = {
    lines_added = 3,
    lines_removed = 1,
    commit_ids = { string.rep("a", 40) },
    carried = { added = 2, removed = 0 },
  }
  local rec = session.build(meta, {}, 0, 1100, git, false)
  eq(rec.lines_added, 3)
  eq(rec.lines_removed, 1)
  eq(rec.commits, 1)
  eq(rec.commit_ids, git.commit_ids)
  eq(rec.carried, { added = 2, removed = 0 })
end

return T
