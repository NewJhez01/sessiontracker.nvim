local helper = require("tests.helpers.child")
local eq = MiniTest.expect.equality

local T = MiniTest.new_set()

local function seed(env, name, rec)
  local dir = env.data_dir .. "/sessions"
  vim.fn.mkdir(dir, "p")
  vim.fn.writefile({ rec }, dir .. "/" .. name .. ".json")
end

local function record(id, started, secs)
  return vim.json.encode({
    schema_version = 1,
    id = id,
    project = "/tmp/proj-" .. id:sub(-1),
    is_repo = false,
    started_at = started,
    ended_at = started + secs,
    last_checkpoint = started + secs,
    active_seconds = secs,
    intervals = { { started, started + secs } },
    carried = { added = 0, removed = 0 },
  })
end

local function history(env)
  env.child.cmd("SessionHistory")
  env.child.lua([[vim.wait(3000, function()
    return #vim.api.nvim_list_wins() > 1
  end, 20)]])
  return env.child.lua_get([[(function()
    for _, w in ipairs(vim.api.nvim_list_wins()) do
      if vim.api.nvim_win_get_config(w).relative ~= "" then
        return vim.api.nvim_buf_get_lines(vim.api.nvim_win_get_buf(w), 0, -1, false)
      end
    end
  end)()]])
end

T["shows no sessions yet when empty"] = function()
  local env = helper.new()
  env.start()
  local out = history(env)
  eq(vim.tbl_contains(out, "No sessions yet"), true)
  env.child.stop()
end

T["reads seeded files and ignores ones outside the week"] = function()
  local env = helper.new()
  local now = os.time()
  seed(
    env,
    os.date("%Y%m%d-%H%M%S", now - 3600) .. "-1",
    record(os.date("%Y%m%d-%H%M%S", now - 3600) .. "-1", now - 3600, 1800)
  )
  local old = now - 40 * 86400
  seed(
    env,
    os.date("%Y%m%d-%H%M%S", old) .. "-2",
    record(os.date("%Y%m%d-%H%M%S", old) .. "-2", old, 1800)
  )
  env.start()
  local out = history(env)
  local text = table.concat(out, "\n")
  eq(text:find("proj%-1") ~= nil, true)
  eq(text:find("proj%-2") == nil, true)
  env.child.stop()
end

T["a damaged file is set aside and the rest still shows"] = function()
  local env = helper.new()
  local now = os.time()
  local id = os.date("%Y%m%d-%H%M%S", now - 3600) .. "-1"
  seed(env, id, record(id, now - 3600, 1800))
  seed(env, os.date("%Y%m%d-%H%M%S", now - 1800) .. "-3", "{not json")
  env.start()
  local out = history(env)
  eq(table.concat(out, "\n"):find("proj%-1") ~= nil, true)
  env.child.lua([[vim.wait(1000, function() return false end)]])
  eq(#vim.fn.glob(env.data_dir .. "/corrupt/*", false, true), 1)
  env.child.stop()
end

return T
