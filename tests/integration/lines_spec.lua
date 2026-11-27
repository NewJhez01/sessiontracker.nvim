local h = require("tests.helpers.session")
local eq = h.eq

local T = MiniTest.new_set()

local function repo_with_file()
  local repo = h.git_repo.new()
  repo.write("a.txt", { "1", "2", "3", "4", "5" })
  repo.commit("init")
  return repo
end

local function lines(rec)
  return { rec.lines_added, rec.lines_removed }
end

T["tracked edits are counted"] = function()
  local repo = repo_with_file()
  local env, child = h.start(repo.dir)
  repo.write("a.txt", { "1", "2", "3", "4", "n1", "n2", "n3" })
  eq(lines(h.refresh(child)), { 3, 1 })
  child.stop()
  repo.cleanup()
  local _ = env
end

T["changes that existed before the session are excluded"] = function()
  local repo = repo_with_file()
  repo.write("a.txt", { "1", "2", "3", "4", "5", "6", "7" })
  local _, child = h.start(repo.dir)
  eq(lines(h.refresh(child)), { 0, 0 })
  repo.write("a.txt", { "1", "2", "3", "4", "5", "6", "7", "8" })
  eq(lines(h.refresh(child)), { 1, 0 })
  child.stop()
  repo.cleanup()
end

T["a staged new file counts and an untracked one does not"] = function()
  local repo = repo_with_file()
  local _, child = h.start(repo.dir)
  repo.write("new.txt", { "a", "b", "c" })
  repo.git("add", "new.txt")
  repo.write("untracked.txt", { "w", "x", "y", "z" })
  eq(lines(h.refresh(child)), { 3, 0 })
  child.stop()
  repo.cleanup()
end

T["a formatter-style whole-file rewrite counts as a real change"] = function()
  local repo = repo_with_file()
  local _, child = h.start(repo.dir)
  repo.write("a.txt", { "a", "b", "c", "d", "e" })
  eq(lines(h.refresh(child)), { 5, 5 })
  child.stop()
  repo.cleanup()
end

T["a branch switch keeps earlier lines and adds none"] = function()
  local repo = repo_with_file()
  local _, child = h.start(repo.dir)
  repo.write("a.txt", { "1", "2", "3", "4", "n1", "n2", "n3" })
  eq(lines(h.refresh(child)), { 3, 1 })
  repo.git("checkout", "-q", "-b", "other")
  eq(lines(h.refresh(child)), { 3, 1 })
  repo.write("a.txt", { "1", "2", "3", "4", "n1", "n2", "n3", "n4", "n5" })
  eq(lines(h.refresh(child)), { 5, 1 })
  child.stop()
  repo.cleanup()
end

T["the real index and working tree are left byte-identical"] = function()
  local repo = repo_with_file()
  repo.write("a.txt", { "1", "2", "changed", "4", "5" })
  repo.write("untracked.txt", { "u" })
  local function snapshot()
    return {
      index = table.concat(vim.fn.readfile(repo.dir .. "/.git/index", "b"), "\n"),
      a = table.concat(vim.fn.readfile(repo.dir .. "/a.txt"), "\n"),
      status = repo.git("status", "--porcelain"),
    }
  end
  local before = snapshot()
  local _, child = h.start(repo.dir)
  h.refresh(child)
  eq(snapshot(), before)
  child.stop()
  repo.cleanup()
end

T["outside a repository the lines are unavailable"] = function()
  local dir = vim.uv.fs_realpath(vim.fn.tempname() .. "")
  dir = dir or vim.fn.tempname()
  vim.fn.mkdir(dir, "p")
  local env = require("tests.helpers.child").new()
  env.start({ "-c", "cd " .. vim.fn.fnameescape(dir) })
  env.child.lua([[vim.wait(500, function() return false end)]])
  local rec = h.refresh(env.child)
  eq(rec.lines_added, nil)
  eq(rec.commits, nil)
  env.child.stop()
end

return T
