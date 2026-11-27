-- Builds throw-away git repositories for integration tests.
local M = {}

local function run(dir, args)
  local res = vim.system(vim.list_extend({ "git", "-C", dir }, args), { text = true }):wait()
  assert(res.code == 0, table.concat(args, " ") .. ": " .. (res.stderr or ""))
  return vim.trim(res.stdout or "")
end

function M.new(opts)
  opts = opts or {}
  local dir = vim.uv.fs_realpath(vim.fn.tempname() .. "") or vim.fn.tempname()
  vim.fn.mkdir(dir, "p")
  dir = vim.uv.fs_realpath(dir)
  local repo = { dir = dir }
  run(dir, { "init", "-q", "-b", "main" })
  run(dir, { "config", "user.email", opts.email or "me@example.com" })
  run(dir, { "config", "user.name", "Me" })
  run(dir, { "config", "commit.gpgsign", "false" })

  function repo.git(...)
    return run(dir, { ... })
  end

  function repo.write(name, lines)
    local path = dir .. "/" .. name
    vim.fn.mkdir(vim.fn.fnamemodify(path, ":h"), "p")
    vim.fn.writefile(lines, path)
    return path
  end

  function repo.commit(message, env)
    run(dir, { "add", "-A" })
    local cmd = { "git", "-C", dir, "commit", "-q", "-m", message }
    local res = vim.system(cmd, { text = true, env = env }):wait()
    assert(res.code == 0, res.stderr)
    return run(dir, { "rev-parse", "HEAD" })
  end

  function repo.cleanup()
    vim.fn.delete(dir, "rf")
  end

  return repo
end

return M
