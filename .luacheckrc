std = "lua51"
max_line_length = false

-- `vim` is allowed only where the editor API is allowed (Principle V).
files["lua/session_tracker/shell"] = { globals = { "vim" } }
files["lua/session_tracker/init.lua"] = { globals = { "vim" } }
files["plugin"] = { globals = { "vim" } }
files["tests"] = { globals = { "vim", "MiniTest" } }
