if vim.g.loaded_session_tracker then
  return
end
vim.g.loaded_session_tracker = 1

vim.api.nvim_create_user_command("SessionStats", function()
  require("session_tracker").stats()
end, { desc = "Show the current coding session" })

vim.api.nvim_create_user_command("SessionHistory", function()
  require("session_tracker").history()
end, { desc = "Show today's and this week's coding totals per project" })

-- Nothing else happens at startup: the real work is deferred until the UI is drawn.
local function start()
  vim.schedule(function()
    require("session_tracker").setup(nil, true)
  end)
end

if vim.v.vim_did_enter == 1 then
  start()
else
  vim.api.nvim_create_autocmd("VimEnter", { once = true, callback = start })
end
