local T = MiniTest.new_set()
local eq = MiniTest.expect.equality

T["defaults"] = function()
  local cfg, issues = require("session_tracker.core.config").resolve(nil, "/data")
  eq(cfg, {
    idle_timeout = 300,
    checkpoint_interval = 60,
    min_session_seconds = 60,
    data_dir = "/data/session-tracker",
  })
  eq(issues, {})
end

T["overrides are applied"] = function()
  local cfg, issues = require("session_tracker.core.config").resolve(
    { idle_timeout = 120, checkpoint_interval = 30, min_session_seconds = 0, data_dir = "/x" },
    "/data"
  )
  eq(cfg.idle_timeout, 120)
  eq(cfg.checkpoint_interval, 30)
  eq(cfg.min_session_seconds, 0)
  eq(cfg.data_dir, "/x")
  eq(issues, {})
end

T["invalid values fall back and are reported as data"] = function()
  local cfg, issues = require("session_tracker.core.config").resolve({
    idle_timeout = "soon",
    checkpoint_interval = 5,
    min_session_seconds = -1,
    data_dir = 42,
  }, "/data")
  eq(cfg.idle_timeout, 300)
  eq(cfg.checkpoint_interval, 60)
  eq(cfg.min_session_seconds, 60)
  eq(cfg.data_dir, "/data/session-tracker")
  eq(#issues, 4)
  eq(issues[3].option, "idle_timeout")
  eq(issues[3].value, "soon")
end

T["unknown options are reported"] = function()
  local _, issues = require("session_tracker.core.config").resolve({ nope = 1 }, "/data")
  eq(#issues, 1)
  eq(issues[1].option, "nope")
end

return T
