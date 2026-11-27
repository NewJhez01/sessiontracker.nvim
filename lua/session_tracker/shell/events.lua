local tracker = require("session_tracker.core.tracker")
local notify = require("session_tracker.shell.notify")
local store = require("session_tracker.shell.store")

local M = {}

local ACTIVITY_EVENTS = {
  "InsertCharPre",
  "TextChanged",
  "TextChangedI",
  "CursorMoved",
  "CursorMovedI",
  "ModeChanged",
  "CmdlineEnter",
}

local function report(err)
  notify.once("error", "internal error: " .. tostring(err))
end

-- tmux only forwards FocusGained/FocusLost when focus-events is on (research R4).
local function check_tmux()
  if not vim.env.TMUX then
    return
  end
  pcall(
    vim.system,
    { "tmux", "show-options", "-gv", "focus-events" },
    { text = true, timeout = 2000 },
    function(res)
      if res.code == 0 and vim.trim(res.stdout or "") == "off" then
        notify.once(
          "tmux",
          "tmux focus-events is off, so time may be over-counted while this pane is in the background; set `focus-events on`"
        )
      end
    end
  )
end

function M.checkpoint(S, ended, skip_refresh)
  local ok, err = pcall(function()
    local rec = S.snapshot(ended)
    if ended then
      store.write_sync(S.cfg.data_dir, rec)
    else
      store.write(S.cfg.data_dir, rec)
    end
  end)
  if not ok then
    report(err)
  end
  if not ended and not skip_refresh and S.meta.is_repo then
    require("session_tracker.shell.refresh").run(S, function()
      M.checkpoint(S, false, true)
    end)
  end
end

function M.start(S, tick_ms)
  local uv = vim.uv
  local hr = uv.hrtime

  -- Handlers only store a timestamp (Principle II); the closures are built once, here.
  local function touch()
    S.tracker.last_activity = hr() / 1e9
  end
  local function lost()
    tracker.set_focus(S.tracker, false, os.time(), hr() / 1e9)
  end
  local function gained()
    S.tracker.last_activity = hr() / 1e9
    tracker.set_focus(S.tracker, true, os.time(), hr() / 1e9)
    vim.schedule(function()
      require("session_tracker.shell.refresh").on_focus(S)
    end)
  end

  local group = vim.api.nvim_create_augroup("SessionTracker", { clear = true })
  vim.api.nvim_create_autocmd(ACTIVITY_EVENTS, {
    group = group,
    callback = function()
      local ok, err = pcall(touch)
      if not ok then
        report(err)
      end
    end,
  })
  vim.api.nvim_create_autocmd("FocusLost", {
    group = group,
    callback = function()
      local ok, err = pcall(lost)
      if not ok then
        report(err)
      end
    end,
  })
  vim.api.nvim_create_autocmd("FocusGained", {
    group = group,
    callback = function()
      local ok, err = pcall(gained)
      if not ok then
        report(err)
      end
    end,
  })
  vim.api.nvim_create_autocmd("VimLeavePre", {
    group = group,
    callback = function()
      pcall(function()
        S.timer:stop()
      end)
      M.checkpoint(S, true)
    end,
  })

  S.last_checkpoint_mono = hr() / 1e9
  S.timer = uv.new_timer()
  S.timer:start(tick_ms, tick_ms, function()
    local ok, err = pcall(function()
      local mono = hr() / 1e9
      tracker.tick(S.tracker, os.time(), mono)
      if mono - S.last_checkpoint_mono >= S.cfg.checkpoint_interval then
        S.last_checkpoint_mono = mono
        vim.schedule(function()
          M.checkpoint(S, false)
        end)
      end
    end)
    if not ok then
      report(err)
    end
  end)

  check_tmux()
end

return M
