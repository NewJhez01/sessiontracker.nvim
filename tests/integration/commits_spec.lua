local h = require("tests.helpers.session")
local eq = h.eq

local T = MiniTest.new_set()

local OTHER = { GIT_AUTHOR_EMAIL = "other@example.com", GIT_AUTHOR_NAME = "Other" }

local function repo_with_commit()
  local repo = h.git_repo.new()
  repo.write("a.txt", { "1" })
  repo.commit("before the session")
  -- commits in the same second as the session start would count; keep them apart
  vim.uv.sleep(1100)
  return repo
end

local function edit(repo, n, env)
  repo.write("a.txt", { tostring(n) })
  return repo.commit("c" .. n, env)
end

T["own commits on any branch are counted, others and earlier ones are not"] = function()
  local repo = repo_with_commit()
  local _, child = h.start(repo.dir)
  edit(repo, 2)
  edit(repo, 3, OTHER)
  repo.git("checkout", "-q", "-b", "feature")
  local own = edit(repo, 4)
  repo.git("checkout", "-q", "main")
  local rec = h.refresh(child)
  eq(rec.commits, 2)
  eq(vim.tbl_contains(rec.commit_ids, own), true)
  child.stop()
  repo.cleanup()
end

T["a branch switch and an amended commit do not change the count"] = function()
  local repo = repo_with_commit()
  local _, child = h.start(repo.dir)
  edit(repo, 2)
  eq(h.refresh(child).commits, 1)
  repo.git("commit", "-q", "--amend", "--no-edit", "--allow-empty")
  repo.git("checkout", "-q", "-b", "other")
  local rec = h.refresh(child)
  eq(rec.commits, 1)
  eq(#rec.commit_ids, 1)
  child.stop()
  repo.cleanup()
end

T["a detached HEAD still counts commits"] = function()
  local repo = repo_with_commit()
  local _, child = h.start(repo.dir)
  repo.git("checkout", "-q", "--detach")
  edit(repo, 2)
  repo.git("branch", "-q", "keep")
  eq(h.refresh(child).commits, 1)
  child.stop()
  repo.cleanup()
end

T["an empty user.email makes commits unavailable"] = function()
  local repo = h.git_repo.new()
  repo.write("a.txt", { "1" })
  repo.commit("init")
  repo.git("config", "user.email", "")
  local _, child = h.start(repo.dir)
  local rec = h.refresh(child)
  eq(rec.commits, nil)
  eq(rec.lines_added, 0)
  child.stop()
  repo.cleanup()
end

T["a repository with no commits is unavailable, not zero"] = function()
  local repo = h.git_repo.new()
  local env = require("tests.helpers.child").new()
  env.start({ "-c", "cd " .. vim.fn.fnameescape(repo.dir) })
  env.child.lua([[vim.wait(1000, function() return false end)]])
  local rec = h.refresh(env.child)
  eq(rec.commits, nil)
  eq(rec.lines_added, nil)
  env.child.stop()
  repo.cleanup()
end

T["a session started inside a submodule works on that repository"] = function()
  local sub = h.git_repo.new()
  sub.write("s.txt", { "1", "2" })
  sub.commit("sub init")
  local repo = h.git_repo.new()
  repo.write("a.txt", { "1" })
  repo.commit("init")
  repo.git("-c", "protocol.file.allow=always", "submodule", "add", "-q", sub.dir, "vendor/sub")
  repo.commit("add submodule")
  vim.uv.sleep(1100)
  local subdir = repo.dir .. "/vendor/sub"
  local _, child = h.start(subdir)
  vim.fn.writefile({ "1", "2", "3" }, subdir .. "/s.txt")
  local rec = h.refresh(child)
  eq(rec.lines_added, 1)
  eq(rec.lines_removed, 0)
  child.stop()
  repo.cleanup()
  sub.cleanup()
end

return T
