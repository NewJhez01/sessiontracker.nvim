local git_repo = require("tests.helpers.git_repo")
local git = require("session_tracker.shell.git")
local eq = MiniTest.expect.equality

local T = MiniTest.new_set()

local function root_of(dir)
  local got, done = nil, false
  git.project_root(dir, function(root)
    got, done = root, true
  end)
  vim.wait(5000, function()
    return done
  end)
  assert(done, "callback not called")
  return got
end

T["resolves the root from the root and from a sub-folder"] = function()
  local repo = git_repo.new()
  repo.write("a/b/file.txt", { "x" })
  eq(root_of(repo.dir), repo.dir)
  eq(root_of(repo.dir .. "/a/b"), repo.dir)
  repo.cleanup()
end

T["resolves the root of a worktree"] = function()
  local repo = git_repo.new()
  repo.write("f.txt", { "x" })
  repo.commit("init")
  local wt = vim.fn.tempname()
  repo.git("worktree", "add", "-q", wt, "-b", "other")
  eq(root_of(wt), vim.uv.fs_realpath(wt))
  repo.cleanup()
end

T["returns nil outside a repository"] = function()
  local dir = vim.fn.tempname()
  vim.fn.mkdir(dir, "p")
  eq(root_of(vim.uv.fs_realpath(dir)), nil)
end

T["returns nil when git is not on PATH"] = function()
  local old = vim.env.PATH
  vim.env.PATH = "/nonexistent"
  local root = root_of(vim.fn.getcwd())
  vim.env.PATH = old
  eq(root, nil)
end

return T
