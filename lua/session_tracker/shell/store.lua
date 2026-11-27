local session = require("session_tracker.core.session")
local notify = require("session_tracker.shell.notify")

local M = {}

local NULLABLE = { "ended_at", "lines_added", "lines_removed", "commits", "commit_ids" }

-- The schema requires explicit nulls; Lua tables cannot hold nil, so add them on the way out.
function M.encode(rec)
  local out = {}
  for k, v in pairs(rec) do
    out[k] = v
  end
  for _, k in ipairs(NULLABLE) do
    if out[k] == nil then
      out[k] = vim.NIL
    end
  end
  return vim.json.encode(out)
end

local function sessions_dir(data_dir)
  return data_dir .. "/sessions"
end

local function fail(err, cb)
  notify.once("write", "history will not be saved this run (" .. tostring(err) .. ")")
  cb(err)
end

-- Writes to a temp file in the same folder and renames it over the target, so a crash
-- mid-write can never damage an earlier file. Asynchronous; cb(err) runs in a fast context.
function M.write(data_dir, rec, cb)
  cb = cb or function() end
  local dir = sessions_dir(data_dir)
  local ok = pcall(vim.fn.mkdir, dir, "p")
  if not ok or vim.fn.isdirectory(dir) == 0 then
    return fail("cannot create " .. dir, cb)
  end
  local path = dir .. "/" .. rec.id .. ".json"
  local tmp = path .. ".tmp"
  local data = M.encode(rec)
  vim.uv.fs_open(tmp, "w", 420, function(e1, fd)
    if e1 then
      return fail(e1, cb)
    end
    vim.uv.fs_write(fd, data, 0, function(e2)
      vim.uv.fs_close(fd, function()
        if e2 then
          return fail(e2, cb)
        end
        vim.uv.fs_rename(tmp, path, function(e3)
          if e3 then
            return fail(e3, cb)
          end
          cb(nil)
        end)
      end)
    end)
  end)
end

-- Same write, synchronous: used once on exit, where an async callback would never run.
function M.write_sync(data_dir, rec)
  local dir = sessions_dir(data_dir)
  local ok = pcall(vim.fn.mkdir, dir, "p")
  if not ok then
    return fail("cannot create " .. dir, function() end)
  end
  local path = dir .. "/" .. rec.id .. ".json"
  local tmp = path .. ".tmp"
  local fd, err = vim.uv.fs_open(tmp, "w", 420)
  if not fd then
    return fail(err, function() end)
  end
  vim.uv.fs_write(fd, M.encode(rec), 0)
  vim.uv.fs_close(fd)
  local renamed, rerr = vim.uv.fs_rename(tmp, path)
  if not renamed then
    fail(rerr, function() end)
  end
end

-- Moves a bad file into corrupt/ untouched and tells the user once.
function M.set_aside(data_dir, path, reason)
  local dir = data_dir .. "/corrupt"
  pcall(vim.fn.mkdir, dir, "p")
  local target = dir .. "/" .. vim.fn.fnamemodify(path, ":t") .. "." .. os.time()
  vim.uv.fs_rename(path, target)
  notify.once("corrupt", "a session file was unreadable (" .. reason .. "); moved to corrupt/")
end

-- Returns the record, or nil (and sets a damaged or unknown-version file aside).
function M.read(data_dir, path)
  local ok, lines = pcall(vim.fn.readfile, path)
  if not ok then
    return nil, "unreadable"
  end
  local decoded, rec = pcall(vim.json.decode, table.concat(lines, "\n"), {
    luanil = { object = true, array = true },
  })
  if not decoded then
    M.set_aside(data_dir, path, "invalid JSON")
    return nil, "invalid JSON"
  end
  local valid, reason = session.validate(rec)
  if not valid then
    M.set_aside(data_dir, path, reason)
    return nil, reason
  end
  return rec
end

local function read_async(path, cb)
  vim.uv.fs_open(path, "r", 438, function(e1, fd)
    if e1 then
      return cb(nil)
    end
    vim.uv.fs_fstat(fd, function(e2, stat)
      if e2 then
        vim.uv.fs_close(fd)
        return cb(nil)
      end
      vim.uv.fs_read(fd, stat.size, 0, function(e3, data)
        vim.uv.fs_close(fd)
        cb(not e3 and data or nil)
      end)
    end)
  end)
end

-- Reads every session file whose date prefix (YYYYMMDD in the name) is >= min_date, without
-- blocking. cb(records) runs on the main loop. Damaged files are set aside, never modified.
function M.list(data_dir, min_date, cb)
  local dir = sessions_dir(data_dir)
  vim.uv.fs_scandir(dir, function(err, handle)
    if err or not handle then
      return vim.schedule(function()
        cb({})
      end)
    end
    local paths = {}
    while true do
      local name = vim.uv.fs_scandir_next(handle)
      if not name then
        break
      end
      local date = name:match("^(%d%d%d%d%d%d%d%d)%-%d%d%d%d%d%d%-%d+%.json$")
      if date and date >= min_date then
        paths[#paths + 1] = dir .. "/" .. name
      end
    end
    local records, i = {}, 0
    local function nxt()
      i = i + 1
      if i > #paths then
        return vim.schedule(function()
          cb(records)
        end)
      end
      local path = paths[i]
      read_async(path, function(data)
        if not data then
          return nxt()
        end
        local ok, rec = pcall(vim.json.decode, data, { luanil = { object = true, array = true } })
        local valid, reason = false, "invalid JSON"
        if ok then
          valid, reason = session.validate(rec)
        end
        if valid then
          records[#records + 1] = rec
        else
          vim.schedule(function()
            M.set_aside(data_dir, path, reason)
          end)
        end
        nxt()
      end)
    end
    nxt()
  end)
end

return M
