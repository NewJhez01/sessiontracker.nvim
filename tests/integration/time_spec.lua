local helper = require("tests.helpers.child")
local eq = MiniTest.expect.equality

local T = MiniTest.new_set()
local env, child

local function sleep(ms)
  vim.uv.sleep(ms)
end

local function active()
  return child.lua_get([[require("session_tracker")._state().snapshot().active_seconds]])
end

T["hooks"] = MiniTest.new_set({
  hooks = {
    pre_case = function()
      env = helper.new()
      child = env.child
      env.start({ "-c", "lua require('session_tracker').setup({ idle_timeout = 10 })" })
    end,
    post_case = function()
      child.stop()
    end,
  },
})

T["hooks"]["counts focused activity, skips unfocused and idle time"] = function()
  -- scenario 1: active and focused
  for _ = 1, 8 do
    child.type_keys("ix<Esc>")
    sleep(400)
  end
  local a1 = active()
  eq(a1 >= 2 and a1 <= 5, true)

  -- scenario 2: focus lost, nothing is counted
  child.lua([[vim.api.nvim_exec_autocmds("FocusLost", {})]])
  sleep(2500)
  local a2 = active()
  eq(a2 - a1 <= 1, true)

  -- scenario 3: focus back and typing resumes counting
  child.lua([[vim.api.nvim_exec_autocmds("FocusGained", {})]])
  for _ = 1, 6 do
    child.type_keys("ix<Esc>")
    sleep(400)
  end
  local a3 = active()
  eq(a3 - a2 >= 1, true)

  -- scenario 4: idle beyond the limit stops counting (the limit itself is counted)
  sleep(15000)
  local a4 = active()
  eq(a4 - a3 <= 12, true)
  sleep(2000)
  eq(active() - a4 <= 1, true)

  -- scenario 5: any interaction resumes
  child.type_keys("ix<Esc>")
  sleep(2000)
  eq(active() - a4 >= 1, true)
end

T["hooks"]["errors in handlers are reported once and never reach the user"] = function()
  child.lua([[
    _G.msgs = {}
    vim.notify = function(m) table.insert(_G.msgs, m) end
    require("session_tracker")._state().tracker = nil
  ]])
  local ok = pcall(child.type_keys, "ix<Esc>")
  eq(ok, true)
  child.type_keys("ix<Esc>")
  sleep(300)
  eq(#child.lua_get("_G.msgs"), 1)
end

T["hooks"]["clock jumps and sleep never produce negative or invalid time"] = function()
  local result = child.lua_get([[(function()
    local tracker = require("session_tracker.core.tracker")
    local session = require("session_tracker.core.session")
    local st = require("session_tracker")._state()
    local mono = vim.uv.hrtime() / 1e9
    st.tracker.last_tick = mono
    st.tracker.last_activity = mono
    -- wall clock jumps back an hour, then forward a day
    tracker.tick(st.tracker, os.time() - 3600, mono + 3)
    st.tracker.last_activity = mono + 3
    tracker.tick(st.tracker, os.time() + 86400, mono + 6)
    -- sleep: a long gap in monotonic time
    local before = select(2, tracker.result(st.tracker))
    tracker.tick(st.tracker, os.time(), mono + 3600)
    local after = select(2, tracker.result(st.tracker))
    local rec = st.snapshot(false)
    return { ok = session.validate(rec), gap_counted = after - before, secs = rec.active_seconds }
  end)()]])
  eq(result.ok, true)
  eq(result.gap_counted, 0)
  eq(result.secs >= 0, true)
end

return T
