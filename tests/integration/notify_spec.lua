local T = MiniTest.new_set()
local eq = MiniTest.expect.equality

T["a message key is shown once, at WARN"] = function()
  local calls = {}
  vim.notify = function(msg, level)
    calls[#calls + 1] = { msg, level }
  end
  local notify = require("session_tracker.shell.notify")
  notify.reset()
  notify.once("a", "first")
  notify.once("a", "again")
  notify.once("b", "other")
  vim.wait(200, function()
    return #calls >= 2
  end)
  eq(#calls, 2)
  eq(calls[1], { "session-tracker: first", vim.log.levels.WARN })
end

return T
