local M = {}

local S = { starts = 0, setup_done = false, auto = false }

function M._state()
  return S
end

local function report_issues(issues)
  local notify = require("session_tracker.shell.notify")
  for _, i in ipairs(issues) do
    notify.once(
      "option:" .. i.option,
      string.format(
        "option '%s' = %s ignored (%s); using the default",
        i.option,
        vim.inspect(i.value),
        i.reason
      )
    )
  end
end

local function apply_config(opts)
  local cfg, issues = require("session_tracker.core.config").resolve(opts, vim.fn.stdpath("data"))
  report_issues(issues)
  S.cfg = cfg
  if S.tracker then
    S.tracker.idle_timeout = cfg.idle_timeout
  end
end

local function start()
  local tracker = require("session_tracker.core.tracker")
  local session = require("session_tracker.core.session")
  local uv = vim.uv

  -- Test hook: a shorter tick makes the time tests fast. Users never need it.
  local tick_ms = tonumber(vim.env.SESSION_TRACKER_TICK_MS) or 5000
  local wall, mono = os.time(), uv.hrtime() / 1e9
  local cwd = vim.fn.getcwd()

  S.meta = {
    id = os.date("%Y%m%d-%H%M%S", wall) .. "-" .. uv.os_getpid(),
    project = cwd,
    is_repo = false,
    started_at = wall,
  }
  S.tracker =
    tracker.new({ idle_timeout = S.cfg.idle_timeout, tick_interval = tick_ms / 1000 }, wall, mono)

  -- Brings the time up to date and builds the record that is stored or shown.
  S.snapshot = function(ended)
    local now = os.time()
    tracker.tick(S.tracker, now, uv.hrtime() / 1e9)
    local list, seconds = tracker.result(S.tracker)
    return session.build(S.meta, list, seconds, now, S.git, ended)
  end

  S.session = S.meta
  S.starts = S.starts + 1
  local events = require("session_tracker.shell.events")
  events.start(S, tick_ms)

  require("session_tracker.shell.git").project_root(cwd, function(root)
    if root then
      S.meta.project = root
      S.meta.is_repo = true
    end
    if root then
      require("session_tracker.shell.git").cleanup_stale()
    end
    events.checkpoint(S, false)
  end)
end

-- Safe to call any number of times. Without a call, the plugin starts with defaults at VimEnter.
function M.setup(opts, auto)
  if S.setup_done then
    -- A user's setup that arrives after the automatic start (lazy loading) still applies.
    if S.auto and not auto and opts then
      S.auto = false
      pcall(apply_config, opts)
    end
    return
  end
  S.setup_done = true
  S.auto = auto == true
  local ok, err = pcall(function()
    apply_config(opts)
    start()
  end)
  if not ok then
    require("session_tracker.shell.notify").once("setup", "could not start: " .. tostring(err))
  end
end

local function stats_lines()
  local rec = S.snapshot(false)
  return require("session_tracker.core.format").stats({
    project = vim.fn.fnamemodify(rec.project, ":~"),
    started = os.date("%Y-%m-%d %H:%M", rec.started_at),
    active_seconds = rec.active_seconds,
    lines_added = rec.lines_added,
    lines_removed = rec.lines_removed,
    commits = rec.commits,
  })
end

function M.stats()
  M.setup(nil, true)
  if not S.snapshot then
    return
  end
  local ui = require("session_tracker.shell.ui")
  ui.show(stats_lines(), "Session")
  require("session_tracker.shell.refresh").run(S, function()
    if ui.is_open() then
      ui.update(stats_lines())
    end
  end)
end

-- Test hook: runs a git refresh and calls cb when it is done.
function M._refresh(cb)
  require("session_tracker.shell.refresh").run(S, cb)
end

local function period_bounds(now)
  local t = os.date("*t", now)
  local function midnight(offset)
    return os.time({ year = t.year, month = t.month, day = t.day + offset, hour = 0 })
  end
  local since_monday = (t.wday + 5) % 7
  return { midnight(0), midnight(1) }, { midnight(-since_monday), midnight(7 - since_monday) }
end

function M.history()
  M.setup(nil, true)
  if not S.cfg then
    return
  end
  local now = os.time()
  local day, week = period_bounds(now)
  -- A session that began the evening before the week may run into it.
  local min_date = os.date("%Y%m%d", week[1] - 86400)
  require("session_tracker.shell.store").list(S.cfg.data_dir, min_date, function(records)
    local live = S.snapshot and S.snapshot(false)
    if live then
      for i = #records, 1, -1 do
        if records[i].id == live.id then
          table.remove(records, i)
        end
      end
      records[#records + 1] = live
    end
    local h = require("session_tracker.core.aggregate").build(records, {
      now = now,
      day = day,
      week = week,
      min_session_seconds = S.cfg.min_session_seconds,
      running_window = 2 * S.cfg.checkpoint_interval,
    })
    local text = require("session_tracker.core.format").history(h, function(t)
      return os.date("%Y-%m-%d %H:%M", t)
    end)
    require("session_tracker.shell.ui").show(text, "History")
  end)
end

return M
