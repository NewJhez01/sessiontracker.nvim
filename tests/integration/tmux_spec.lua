local helper = require("tests.helpers.child")
local eq = MiniTest.expect.equality

local T = MiniTest.new_set()

local function fake_tmux(value)
  local dir = vim.fn.tempname()
  vim.fn.mkdir(dir, "p")
  local path = dir .. "/tmux"
  vim.fn.writefile({ "#!/bin/sh", "echo " .. value }, path)
  vim.uv.fs_chmod(path, 493)
  return dir
end

local function warnings(env_extra)
  local env = helper.new(env_extra)
  env.start({
    "--cmd",
    "lua _G.msgs = {}; vim.notify = function(m) table.insert(_G.msgs, m) end",
  })
  vim.uv.sleep(1500)
  local msgs = env.child.lua_get("_G.msgs")
  env.child.stop()
  return msgs
end

T["off inside tmux warns once"] = function()
  local dir = fake_tmux("off")
  local msgs = warnings({ TMUX = "/tmp/x,1,0", PATH = dir .. ":" .. vim.env.PATH })
  eq(#msgs, 1)
  eq(msgs[1]:match("focus%-events") ~= nil, true)
end

T["on inside tmux is silent"] = function()
  local dir = fake_tmux("on")
  eq(#warnings({ TMUX = "/tmp/x,1,0", PATH = dir .. ":" .. vim.env.PATH }), 0)
end

T["outside tmux is silent"] = function()
  eq(#warnings({}), 0)
end

return T
