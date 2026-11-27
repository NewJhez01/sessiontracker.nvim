local T = MiniTest.new_set()
local eq = MiniTest.expect.equality
local iv = function()
  return require("session_tracker.core.intervals")
end

T["merge joins touching and overlapping intervals only"] = function()
  eq(iv().merge({ { 10, 20 }, { 0, 5 }, { 20, 30 }, { 25, 40 } }), { { 0, 5 }, { 10, 40 } })
end

T["merge never closes a gap"] = function()
  eq(iv().merge({ { 0, 5 }, { 6, 10 } }), { { 0, 5 }, { 6, 10 } })
end

T["total adds up merged lengths"] = function()
  eq(iv().total({ { 0, 5 }, { 3, 10 }, { 20, 25 } }), 15)
  eq(iv().total({}), 0)
end

T["clip keeps only the part inside the period"] = function()
  eq(iv().clip({ { 0, 10 }, { 20, 30 }, { 40, 50 } }, 5, 25), { { 5, 10 }, { 20, 25 } })
end

T["union merges across lists"] = function()
  eq(iv().union({ { { 0, 10 } }, { { 5, 15 }, { 30, 40 } } }), { { 0, 15 }, { 30, 40 } })
end

T["negative or reversed input is rejected"] = function()
  local ok = pcall(iv().merge, { { 10, 5 } })
  eq(ok, false)
  ok = pcall(iv().merge, { { -1, 5 } })
  eq(ok, false)
end

return T
