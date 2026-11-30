-- Resolve bare program names before vim.uv.spawn() hands them to libuv.
--
-- Cause: libuv 1.53 emulates execvp() by calling posix_spawn() once per PATH
-- entry, and every failed attempt still creates and reaps a child process.
-- mise puts ~45 directories in front of the Nix profile, so each `git`, `nixd`
-- or linter spawn blocked Nvim for ~7 ms (0.3 ms by absolute path): ~35 ms
-- before the first screen when opening a Nix file, and ~25 ms on every
-- InsertLeave there, as nvim-lint spawns three linters.
--
-- Scope: Lua callers of vim.uv.spawn(), which includes vim.system() and thus
-- LSP clients, nvim-lint, gitsigns, conform and copilot. jobstart() and
-- system() already resolve the path in C and are not affected.
--
-- Remove this once a libuv release that skips missing PATH entries reaches
-- nixpkgs (proposed in libuv/libuv#5390, still open as of 2026-11-30); check
-- with `:lua print(vim.uv.version_string())`.

local uv = vim.uv
local spawn = uv.spawn

-- Mirror libuv's lookup: the child's PATH comes from options.env when given,
-- and libuv falls back to its built-in default when that env has no PATH.
local function search_path(env)
	if env == nil then
		return uv.os_getenv("PATH")
	end
	for _, entry in ipairs(env) do
		if type(entry) == "string" and entry:sub(1, 5) == "PATH=" then
			return entry:sub(6)
		end
	end
end

-- Return the first executable regular file on PATH, or nil to leave the lookup
-- to libuv. Only fast-event safe calls are used, as vim.system() may spawn from
-- libuv callbacks.
local function resolve(file, env)
	local path = search_path(env)
	if not path then
		return nil
	end
	for dir in (path .. ":"):gmatch("([^:]*):") do
		-- Relative and empty entries depend on the child's cwd.
		if dir:sub(1, 1) ~= "/" then
			return nil
		end
		local candidate = dir .. "/" .. file
		local stat = uv.fs_stat(candidate)
		if stat and stat.type == "file" and uv.fs_access(candidate, "X") then
			return candidate
		end
	end
end

---@diagnostic disable-next-line: duplicate-set-field
uv.spawn = function(file, options, ...)
	if type(file) == "string" and file ~= "" and not file:find("/", 1, true) and type(options) == "table" then
		file = resolve(file, options.env) or file
	end
	return spawn(file, options, ...)
end
