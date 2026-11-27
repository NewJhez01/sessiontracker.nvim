local M = {}

-- Runs git without blocking. cb(stdout|nil) is always called, on the main loop.
-- A missing git, a timeout or a non-zero exit all give nil.
local function git(args, cwd, cb, env)
  local cmd = vim.list_extend({ "git", "-C", cwd }, args)
  local started = pcall(vim.system, cmd, { text = true, timeout = 5000, env = env }, function(res)
    local out = res.code == 0 and (res.stdout or "") or nil
    vim.schedule(function()
      cb(out)
    end)
  end)
  if not started then
    vim.schedule(function()
      cb(nil)
    end)
  end
end

M.run = git

function M.project_root(cwd, cb)
  git({ "rev-parse", "--show-toplevel" }, cwd, function(out)
    out = out and vim.trim(out) or nil
    cb(out ~= "" and out or nil)
  end)
end

local function trimmed(args, root, cb, env)
  git(args, root, function(out)
    out = out and vim.trim(out) or nil
    cb(out ~= "" and out or nil)
  end, env)
end

function M.branch(root, cb)
  trimmed({ "rev-parse", "--abbrev-ref", "HEAD" }, root, cb)
end

function M.email(root, cb)
  trimmed({ "config", "user.email" }, root, cb)
end

local counter = 0

local function cache_dir()
  return vim.fn.stdpath("cache") .. "/session-tracker"
end

-- Removes temporary index copies left by a crashed session.
function M.cleanup_stale()
  local dir = cache_dir()
  local handle = vim.uv.fs_scandir(dir)
  if not handle then
    return
  end
  local limit = os.time() - 3600
  while true do
    local name = vim.uv.fs_scandir_next(handle)
    if not name then
      break
    end
    local stat = name:match("^index%-") and vim.uv.fs_stat(dir .. "/" .. name)
    if stat and stat.mtime.sec < limit then
      vim.uv.fs_unlink(dir .. "/" .. name)
    end
  end
end

-- Writes the tree of the working tree's tracked files (plus staged additions) using a
-- throw-away copy of the index, so the user's index is never touched.
function M.tree(root, cb)
  git({ "rev-parse", "--git-path", "index" }, root, function(path)
    path = path and vim.trim(path) or ""
    if path == "" then
      return cb(nil)
    end
    if not path:match("^/") then
      path = root .. "/" .. path
    end
    counter = counter + 1
    vim.fn.mkdir(cache_dir(), "p")
    local tmp = string.format("%s/index-%d-%d", cache_dir(), vim.uv.os_getpid(), counter)
    local function done(result)
      vim.uv.fs_unlink(tmp, function() end)
      cb(result)
    end
    vim.uv.fs_copyfile(path, tmp, function(err)
      vim.schedule(function()
        if err then
          return done(nil)
        end
        local env = { GIT_INDEX_FILE = tmp, GIT_OPTIONAL_LOCKS = "0" }
        git({ "add", "-u" }, root, function(ok)
          if not ok then
            return done(nil)
          end
          trimmed({ "write-tree" }, root, done, env)
        end, env)
      end)
    end)
  end)
end

function M.numstat(root, a, b, cb)
  git({ "diff-tree", "-r", "--numstat", a, b }, root, cb)
end

-- Own commits since `since` (epoch seconds), on any local branch.
function M.commits(root, email, since, cb)
  git(
    {
      "log",
      "--branches",
      "-F",
      "--author=" .. email,
      "--since=" .. tostring(since),
      "--format=%H",
    },
    root,
    function(out)
      if not out then
        return cb(nil)
      end
      local ids = {}
      for id in out:gmatch("%x+") do
        ids[#ids + 1] = id
      end
      cb(ids)
    end
  )
end

return M
