local T = MiniTest.new_set()
local eq = MiniTest.expect.equality

local FIELDS = {
  "schema_version",
  "id",
  "project",
  "is_repo",
  "started_at",
  "ended_at",
  "last_checkpoint",
  "active_seconds",
  "intervals",
  "lines_added",
  "lines_removed",
  "commits",
  "commit_ids",
  "carried",
}

T["a stored record has only the documented fields"] = function()
  local session = require("session_tracker.core.session")
  local rec = session.build(
    { id = "20260101-000000-1", project = "/tmp/p", is_repo = true, started_at = 100 },
    { { 100, 200 } },
    100,
    200,
    {
      lines_added = 1,
      lines_removed = 2,
      commit_ids = { string.rep("a", 40) },
      carried = { added = 0, removed = 0 },
    },
    true
  )
  local store = require("session_tracker.shell.store")
  local decoded = vim.json.decode(store.encode(rec))
  local allowed = {}
  for _, f in ipairs(FIELDS) do
    allowed[f] = true
  end
  for k in pairs(decoded) do
    eq(allowed[k], true)
  end
end

T["no source file uses network facilities"] = function()
  local files = vim.fn.globpath("lua", "**/*.lua", true, true)
  files = vim.list_extend(files, vim.fn.globpath("plugin", "*.lua", true, true))
  eq(#files > 0, true)
  local banned =
    { "vim%.net", "curl", "wget", "uv%.new_tcp", "uv%.new_udp", "uv%.tcp_connect", "socket" }
  for _, file in ipairs(files) do
    local text = table.concat(vim.fn.readfile(file), "\n")
    for _, word in ipairs(banned) do
      eq({ file, text:find(word) ~= nil }, { file, false })
    end
  end
end

return T
