local M = {}

local shown = {}

function M.reset()
  shown = {}
end

-- Shows a warning at most once per Neovim run for the same key.
function M.once(key, message)
  if shown[key] then
    return
  end
  shown[key] = true
  vim.schedule(function()
    pcall(vim.notify, "session-tracker: " .. message, vim.log.levels.WARN)
  end)
end

return M
