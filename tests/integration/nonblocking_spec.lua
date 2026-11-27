local h = require("tests.helpers.session")
local eq = h.eq

local T = MiniTest.new_set()

-- A git wrapper that is slow only for write-tree, so one refresh takes about 3 s.
local function slow_git_dir()
  local dir = vim.fn.tempname()
  vim.fn.mkdir(dir, "p")
  local real = vim.fn.exepath("git")
  vim.fn.writefile({
    "#!/bin/sh",
    'for a in "$@"; do [ "$a" = write-tree ] && sleep 3; done',
    'exec "' .. real .. '" "$@"',
  }, dir .. "/git")
  vim.uv.fs_chmod(dir .. "/git", 493)
  return dir
end

T["typing and :SessionStats stay responsive while git is slow"] = function()
  local repo = h.git_repo.new()
  repo.write("a.txt", { "1", "2" })
  repo.commit("init")
  local env = require("tests.helpers.child").new({ PATH = slow_git_dir() .. ":" .. vim.env.PATH })
  env.start({ "-c", "cd " .. vim.fn.fnameescape(repo.dir) })
  local child = env.child

  local worst = 0
  local function timed(fn)
    local t = vim.uv.hrtime()
    fn()
    worst = math.max(worst, (vim.uv.hrtime() - t) / 1e6)
  end
  for _ = 1, 10 do
    timed(function()
      child.type_keys("ix<Esc>")
    end)
    vim.uv.sleep(100)
  end
  timed(function()
    child.cmd("SessionStats")
  end)
  eq(worst < 300, true)

  -- the numbers arrive once git finishes
  child.lua(
    [[vim.wait(15000, function() local g = require("session_tracker")._state().git; return g ~= nil and g.ready end, 50)]]
  )
  eq(child.lua_get([[require("session_tracker")._state().git.ready]]), true)
  child.stop()
  repo.cleanup()
end

return T
