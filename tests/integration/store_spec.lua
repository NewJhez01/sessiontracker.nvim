local store = require("session_tracker.shell.store")
local eq = MiniTest.expect.equality

local T = MiniTest.new_set()

local function rec(extra)
  return vim.tbl_extend("force", {
    schema_version = 1,
    id = "20261125-091200-4242",
    project = "/p",
    is_repo = true,
    started_at = 1000,
    last_checkpoint = 1100,
    active_seconds = 30,
    intervals = { { 1000, 1030 } },
    carried = { added = 0, removed = 0 },
  }, extra or {})
end

local function tmp()
  local d = vim.fn.tempname()
  vim.fn.mkdir(d, "p")
  return d
end

local function write(dir, r)
  local done, err = false, nil
  store.write(dir, r, function(e)
    done, err = true, e
  end)
  vim.wait(3000, function()
    return done
  end)
  assert(done)
  return err
end

local function warn_capture()
  local msgs = {}
  local old = vim.notify
  vim.notify = function(m)
    msgs[#msgs + 1] = m
  end
  return msgs,
    function()
      vim.wait(100, function()
        return false
      end)
      vim.notify = old
    end
end

T["write then read round-trips, with explicit nulls on disk"] = function()
  local dir = tmp()
  eq(write(dir, rec()), nil)
  local path = dir .. "/sessions/20261125-091200-4242.json"
  local raw = table.concat(vim.fn.readfile(path), "")
  eq(raw:match('"ended_at":null') ~= nil, true)
  eq(raw:match('"lines_added":null') ~= nil, true)
  local r = store.read(dir, path)
  eq(r.id, "20261125-091200-4242")
  eq(r.ended_at, nil)
  eq(r.commit_ids, nil)
  eq(vim.fn.glob(dir .. "/sessions/*.tmp"), "")
end

T["a failed rename leaves the previous file intact"] = function()
  require("session_tracker.shell.notify").reset()
  local dir = tmp()
  write(dir, rec())
  local path = dir .. "/sessions/20261125-091200-4242.json"
  local before = table.concat(vim.fn.readfile(path), "")
  local real = vim.uv.fs_rename
  vim.uv.fs_rename = function(_, _, cb)
    cb("EIO")
  end
  local msgs, restore = warn_capture()
  write(dir, rec({ active_seconds = 31, intervals = { { 1000, 1031 } } }))
  vim.uv.fs_rename = real
  restore()
  eq(table.concat(vim.fn.readfile(path), ""), before)
  eq(#msgs, 1)
end

T["a damaged file is set aside untouched with one warning"] = function()
  require("session_tracker.shell.notify").reset()
  local dir = tmp()
  vim.fn.mkdir(dir .. "/sessions", "p")
  local path = dir .. "/sessions/20261125-091200-1.json"
  vim.fn.writefile({ "{ not json" }, path)
  local msgs, restore = warn_capture()
  eq(store.read(dir, path), nil)
  restore()
  eq(vim.fn.filereadable(path), 0)
  local moved = vim.fn.glob(dir .. "/corrupt/*", false, true)
  eq(#moved, 1)
  eq(vim.fn.readfile(moved[1]), { "{ not json" })
  eq(#msgs, 1)
end

T["an unknown schema version is set aside the same way"] = function()
  require("session_tracker.shell.notify").reset()
  local dir = tmp()
  vim.fn.mkdir(dir .. "/sessions", "p")
  local path = dir .. "/sessions/20261125-091200-2.json"
  vim.fn.writefile({ vim.json.encode(rec({ schema_version = 2 })) }, path)
  local _, restore = warn_capture()
  eq(store.read(dir, path), nil)
  restore()
  eq(#vim.fn.glob(dir .. "/corrupt/*", false, true), 1)
end

T["an unwritable folder warns once and does not throw"] = function()
  require("session_tracker.shell.notify").reset()
  local file = vim.fn.tempname()
  vim.fn.writefile({ "x" }, file)
  local msgs, restore = warn_capture()
  local err = write(file .. "/sub", rec())
  write(file .. "/sub", rec())
  restore()
  eq(err ~= nil, true)
  eq(#msgs, 1)
end

return T
