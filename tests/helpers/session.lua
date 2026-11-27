local helper = require("tests.helpers.child")
local git_repo = require("tests.helpers.git_repo")
local eq = MiniTest.expect.equality

local M = {}

-- Starts a child Neovim whose working directory is `dir` and waits until the baseline exists.
function M.start(dir, extra_env, wait_ms)
  local env = helper.new(extra_env)
  env.start({ "-c", "cd " .. vim.fn.fnameescape(dir) })
  local child = env.child
  child.lua(
    string.format(
      [[vim.wait(%d, function() local g = require("session_tracker")._state().git; return g ~= nil and g.ready end, 50)]],
      wait_ms or 8000
    )
  )
  return env, child
end

function M.refresh(child)
  child.lua([[
    local done = false
    require("session_tracker")._refresh(function() done = true end)
    vim.wait(10000, function() return done end, 50)
  ]])
  return child.lua_get([[require("session_tracker")._state().snapshot(false)]])
end

M.git_repo = git_repo
M.eq = eq
return M
