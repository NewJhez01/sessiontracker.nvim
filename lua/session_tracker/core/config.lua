local M = {}

local DEFAULTS = {
  idle_timeout = 300,
  checkpoint_interval = 60,
  min_session_seconds = 60,
}

local MINIMUMS = {
  idle_timeout = 10,
  checkpoint_interval = 10,
  min_session_seconds = 0,
}

-- opts: user table or nil; data_home: the base folder (stdpath("data")) passed in by the shell.
-- Returns the merged options and a list of { option, value, reason } issues.
function M.resolve(opts, data_home)
  local cfg = {}
  local issues = {}
  opts = opts or {}

  for name, default in pairs(DEFAULTS) do
    local v = opts[name]
    if v == nil then
      cfg[name] = default
    elseif type(v) == "number" and v >= MINIMUMS[name] then
      cfg[name] = v
    else
      cfg[name] = default
      issues[#issues + 1] =
        { option = name, value = v, reason = "expected a number >= " .. MINIMUMS[name] }
    end
  end

  local dir = opts.data_dir
  if dir == nil then
    cfg.data_dir = data_home .. "/session-tracker"
  elseif type(dir) == "string" and dir ~= "" then
    cfg.data_dir = dir
  else
    cfg.data_dir = data_home .. "/session-tracker"
    issues[#issues + 1] = { option = "data_dir", value = dir, reason = "expected a path string" }
  end

  for name, v in pairs(opts) do
    if DEFAULTS[name] == nil and name ~= "data_dir" then
      issues[#issues + 1] = { option = tostring(name), value = v, reason = "unknown option" }
    end
  end
  table.sort(issues, function(a, b)
    return a.option < b.option
  end)
  return cfg, issues
end

return M
