local helper = require("tests.helpers.child")
local eq = MiniTest.expect.equality

local T = MiniTest.new_set()
local env, child

T["hooks"] = MiniTest.new_set({
  hooks = {
    pre_case = function()
      env = helper.new()
      child = env.child
    end,
    post_case = function()
      child.stop()
    end,
  },
})

T["hooks"]["works without setup"] = function()
  env.start()
  eq(child.lua_get([[vim.fn.exists(":SessionStats")]]), 2)
  eq(child.lua_get([[vim.fn.exists(":SessionHistory")]]), 2)
end

T["hooks"]["setup twice does not start two trackers"] = function()
  env.start()
  child.lua([[
    local st = require("session_tracker")
    st.setup({}); st.setup({})
  ]])
  eq(child.lua_get([[require("session_tracker")._state().starts]]), 1)
end

T["hooks"]["invalid option is reported once"] = function()
  env.start({
    "--cmd",
    "lua _G.msgs = {}; vim.notify = function(m) table.insert(_G.msgs, m) end",
    "-c",
    "lua require('session_tracker').setup({ idle_timeout = 'x' })",
  })
  child.lua([[require("session_tracker").setup({ idle_timeout = "x" })]])
  child.lua([[vim.wait(300, function() return false end)]])
  eq(#child.lua_get("_G.msgs"), 1)
end

T["hooks"]["a user setup after the automatic start still applies"] = function()
  env.start()
  child.lua([[vim.wait(300, function() return false end)]])
  child.lua([[require("session_tracker").setup({ idle_timeout = 99 })]])
  eq(child.lua_get([[require("session_tracker")._state().cfg.idle_timeout]]), 99)
  eq(child.lua_get([[require("session_tracker")._state().starts]]), 1)
end

T["hooks"]["a session starts when loaded after VimEnter"] = function()
  env.start()
  child.lua([[
    for name in pairs(package.loaded) do
      if name:match("^session_tracker") then package.loaded[name] = nil end
    end
    vim.g.loaded_session_tracker = nil
    vim.cmd("runtime plugin/session_tracker.lua")
    assert(vim.v.vim_did_enter == 1)
    vim.wait(500, function() return require("session_tracker")._state().session ~= nil end)
  ]])
  eq(child.lua_get([[require("session_tracker")._state().session ~= nil]]), true)
end

return T
