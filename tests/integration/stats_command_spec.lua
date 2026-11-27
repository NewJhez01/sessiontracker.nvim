local helper = require("tests.helpers.child")
local eq = MiniTest.expect.equality

local T = MiniTest.new_set()
local env, child

T["hooks"] = MiniTest.new_set({
  hooks = {
    pre_case = function()
      env = helper.new()
      child = env.child
      env.start()
      child.lua(
        [[vim.wait(1000, function() return require("session_tracker")._state().session ~= nil end)]]
      )
    end,
    post_case = function()
      child.stop()
    end,
  },
})

local function float_lines()
  return child.lua_get([[(function()
    for _, w in ipairs(vim.api.nvim_list_wins()) do
      if vim.api.nvim_win_get_config(w).relative ~= "" then
        local b = vim.api.nvim_win_get_buf(w)
        return { lines = vim.api.nvim_buf_get_lines(b, 0, -1, false), modifiable = vim.bo[b].modifiable }
      end
    end
  end)()]])
end

T["hooks"][":SessionStats opens a read-only float with the contract fields"] = function()
  child.cmd("SessionStats")
  local w = float_lines()
  eq(w.modifiable, false)
  eq(w.lines[1]:match("^Session  ") ~= nil, true)
  eq(w.lines[2]:match("^Started  %d%d%d%d%-%d%d%-%d%d %d%d:%d%d$") ~= nil, true)
  eq(w.lines[3]:match("^Active   %d+m$") ~= nil or w.lines[3]:match("^Active   %d+h") ~= nil, true)
  eq(w.lines[4]:match("^Lines    ") ~= nil, true)
  eq(w.lines[5]:match("^Commits  ") ~= nil, true)
end

T["hooks"]["q and Esc close the window"] = function()
  child.cmd("SessionStats")
  child.type_keys("q")
  eq(float_lines(), vim.NIL)
  child.cmd("SessionStats")
  child.type_keys("<Esc>")
  eq(float_lines(), vim.NIL)
end

T["no error when git is missing"] = function()
  local bin = vim.fn.tempname()
  vim.fn.mkdir(bin, "p")
  vim.uv.fs_symlink(vim.fn.exepath("nvim"), bin .. "/nvim")
  local e = helper.new({ PATH = bin })
  e.start()
  e.child.lua(
    [[vim.wait(1000, function() return require("session_tracker")._state().session ~= nil end)]]
  )
  eq(pcall(e.child.cmd, "SessionStats"), true)
  eq(e.child.lua_get([[vim.fn.executable("git")]]), 0)
  e.child.stop()
end

return T
