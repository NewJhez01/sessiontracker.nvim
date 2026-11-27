local helper = require("tests.helpers.child")
local eq = MiniTest.expect.equality

local T = MiniTest.new_set()

local OPTS = "lua require('session_tracker').setup({ checkpoint_interval = 10, idle_timeout = 60 })"

local function wait_for(fn, ms)
  vim.wait(ms or 5000, fn, 100)
end

local function pid_of(child)
  return child.lua_get("vim.uv.os_getpid()")
end

T["normal exit writes ended_at and totals"] = function()
  local env = helper.new()
  env.start({ "-c", OPTS })
  env.child.type_keys("ix<Esc>")
  vim.uv.sleep(1500)
  pcall(env.child.cmd, "qa!")
  wait_for(function()
    local s = env.sessions()
    return #s == 1 and s[1].ended_at ~= nil
  end)
  local s = env.sessions()[1]
  eq(type(s.ended_at), "number")
  eq(s.active_seconds >= 1, true)
  eq(s.ended_at >= s.started_at, true)
end

T["SIGKILL leaves a recent checkpoint and no end time"] = function()
  local env = helper.new()
  env.start({ "-c", OPTS })
  wait_for(function()
    return #env.sessions() == 1
  end)
  for _ = 1, 12 do
    env.child.type_keys("ix<Esc>")
    vim.uv.sleep(1000)
  end
  local pid = pid_of(env.child)
  vim.uv.kill(pid, "sigkill")
  vim.uv.sleep(300)
  local s = env.sessions()[1]
  eq(s.ended_at, vim.NIL)
  eq(os.time() - s.last_checkpoint <= 10 + 2, true)
  eq(s.active_seconds >= 5, true)
end

T["two instances produce two intact files"] = function()
  local a = helper.new()
  local b = helper.new(nil, a.base)
  a.start({ "-c", OPTS })
  b.start({ "-c", OPTS })
  wait_for(function()
    return #a.sessions() == 2
  end)
  local sessions = a.sessions()
  eq(#sessions, 2)
  eq(sessions[1].id ~= sessions[2].id, true)
  a.child.stop()
  b.child.stop()
end

T["a checkpoint never blocks input"] = function()
  local env = helper.new()
  env.start({ "-c", OPTS })
  local worst = 0
  local t0 = vim.uv.hrtime()
  while (vim.uv.hrtime() - t0) / 1e9 < 12 do
    local s = vim.uv.hrtime()
    env.child.type_keys("ix<Esc>")
    worst = math.max(worst, (vim.uv.hrtime() - s) / 1e6)
    vim.uv.sleep(50)
  end
  env.child.stop()
  eq(worst < 150, true)
end

return T
