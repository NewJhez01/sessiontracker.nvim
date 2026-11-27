local gitlib = require("session_tracker.shell.git")
local lines = require("session_tracker.core.lines")

local M = {}

local running, waiters = false, {}

local function finish()
  running = false
  local list = waiters
  waiters = {}
  for _, cb in ipairs(list) do
    pcall(cb)
  end
end

local function measure(root, g, branch, tree, next_step)
  if g.baseline == nil then
    g.baseline, g.branch = tree, branch
    g.carried = { added = 0, removed = 0 }
    g.last_diff = { added = 0, removed = 0 }
    return next_step()
  end
  if g.branch ~= branch then
    g.carried = lines.carry(g.carried, g.last_diff)
    g.baseline, g.branch = tree, branch
    g.last_diff = { added = 0, removed = 0 }
    return next_step()
  end
  gitlib.numstat(root, g.baseline, tree, function(out)
    if out then
      g.last_diff = lines.parse_numstat(out)
    end
    next_step()
  end)
end

-- Coalesced: callers that arrive while a refresh runs are called when it ends.
function M.run(S, cb)
  if not S.meta.is_repo then
    return cb and cb()
  end
  if cb then
    waiters[#waiters + 1] = cb
  end
  if running then
    return
  end
  running = true
  local root = S.meta.project
  local g = S.git or {}
  S.git = g

  local function commits_step()
    gitlib.email(root, function(email)
      if not email then
        g.commit_ids = nil
        g.ready = true
        return finish()
      end
      gitlib.commits(root, email, S.meta.started_at, function(ids)
        g.commit_ids = ids
        g.ready = true
        finish()
      end)
    end)
  end

  gitlib.branch(root, function(branch)
    if not branch then
      g.ready = true
      return finish()
    end
    gitlib.tree(root, function(tree)
      if not tree then
        g.ready = g.ready or false
        return finish()
      end
      measure(root, g, branch, tree, function()
        g.lines_added, g.lines_removed = lines.totals(g.carried, g.last_diff)
        commits_step()
      end)
    end)
  end)
end

-- Debounced entry point for FocusGained.
local last_focus = 0
function M.on_focus(S)
  local now = vim.uv.hrtime() / 1e9
  if now - last_focus < 5 then
    return
  end
  last_focus = now
  M.run(S)
end

return M
