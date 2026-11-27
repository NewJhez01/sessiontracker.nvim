local M = {}

-- Runs git without blocking. cb(stdout|nil) is always called, on the main loop.
-- A missing git, a timeout or a non-zero exit all give nil.
local function git(args, cwd, cb)
  local cmd = vim.list_extend({ "git", "-C", cwd }, args)
  local started = pcall(vim.system, cmd, { text = true, timeout = 5000 }, function(res)
    local out = res.code == 0 and vim.trim(res.stdout or "") or nil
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
    cb(out ~= "" and out or nil)
  end)
end

return M
