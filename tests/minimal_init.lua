-- Loaded with `nvim --headless -u tests/minimal_init.lua`.
local root = vim.fn.fnamemodify(debug.getinfo(1, "S").source:sub(2), ":p:h:h")
vim.opt.runtimepath:prepend(root)
package.path = root .. "/?.lua;" .. package.path
vim.opt.runtimepath:append(root .. "/.deps/mini.nvim")
vim.o.swapfile = false
vim.o.shadafile = "NONE"
require("mini.test").setup()
