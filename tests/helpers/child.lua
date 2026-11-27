-- Starts a headless child Neovim whose data and cache folders are isolated in a temp dir.
local M = {}

function M.new(extra_env, shared_base)
  local child = MiniTest.new_child_neovim()
  local base = shared_base or vim.fn.tempname()
  vim.fn.mkdir(base, "p")
  local env = vim.tbl_extend("force", {
    XDG_DATA_HOME = base .. "/data",
    XDG_CACHE_HOME = base .. "/cache",
    XDG_STATE_HOME = base .. "/state",
    SESSION_TRACKER_TICK_MS = "500",
  }, extra_env or {})

  local api = { child = child, base = base, data_dir = base .. "/data/nvim/session-tracker" }

  -- The child inherits this process's environment, so set it for the spawn and restore it after.
  function api.start(args)
    local saved = {}
    local function set(k, v)
      if saved[k] == nil then
        saved[k] = vim.uv.os_getenv(k) or false
      end
      if v == nil then
        vim.uv.os_unsetenv(k)
      else
        vim.uv.os_setenv(k, v)
      end
    end
    set("TMUX", env.TMUX)
    for k, v in pairs(env) do
      set(k, v)
    end
    child.restart(vim.list_extend({ "-u", "tests/minimal_init.lua" }, args or {}))
    for k, v in pairs(saved) do
      if v == false then
        vim.uv.os_unsetenv(k)
      else
        vim.uv.os_setenv(k, v)
      end
    end
  end

  function api.sessions()
    local files = vim.fn.globpath(api.data_dir .. "/sessions", "*.json", true, true)
    local out = {}
    for _, f in ipairs(files) do
      out[#out + 1] = vim.json.decode(table.concat(vim.fn.readfile(f), "\n"))
    end
    return out
  end

  return api
end

return M
