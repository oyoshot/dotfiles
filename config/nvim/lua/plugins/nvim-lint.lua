local function parse_textlint_json(output, _)
	if not output or output == "" then
		return {}
	end
	local ok, decoded = pcall(vim.json.decode, output)
	if not ok or type(decoded) ~= "table" then
		return {}
	end

	local diags = {}
	for _, fileRes in ipairs(decoded) do
		for _, m in ipairs(fileRes.messages or {}) do
			local sline = m.line or (m.loc and m.loc.start and m.loc.start.line) or 1
			local scol = m.column or (m.loc and m.loc.start and m.loc.start.column) or 1
			local eline = m.endLine or (m.loc and m.loc["end"] and m.loc["end"].line) or sline
			local ecol = m.endColumn or (m.loc and m.loc["end"] and m.loc["end"].column) or scol

			diags[#diags + 1] = {
				lnum = math.max(sline - 1, 0),
				col = math.max(scol - 1, 0),
				end_lnum = math.max(eline - 1, 0),

				end_col = math.max(ecol - 1, 0),
				message = m.message or "",
				code = m.ruleId,
				source = "textlint",
				severity = (m.severity == 2) and vim.diagnostic.severity.ERROR or vim.diagnostic.severity.WARN,
			}
		end
	end
	return diags
end

-- tlasany (SANY) has no machine-readable output, so parse its text report.
local function parse_sany(output, bufnr)
	local diags = {}
	local seen = {}
	local module = vim.fn.fnamemodify(vim.api.nvim_buf_get_name(bufnr), ":t:r")
	local lines = vim.split(output, "\n", { plain = true })

	-- Positions are 1-based; opts may hold end_lnum, end_col, severity, and the
	-- reporting module (errors from other modules are pinned to the first line).
	local function add(message, lnum, col, opts)
		opts = opts or {}
		local end_lnum, end_col = opts.end_lnum or lnum, opts.end_col or col
		message = vim.trim(message)
		if opts.module and opts.module ~= module then
			message = ("module %s: %s"):format(opts.module, message)
			lnum, col, end_lnum, end_col = 1, 1, 1, 1
		end
		local key = table.concat({ lnum, col, message }, ":")
		if message == "" or seen[key] then
			return
		end
		seen[key] = true
		diags[#diags + 1] = {
			lnum = math.max(lnum - 1, 0),
			col = math.max(col - 1, 0),
			end_lnum = math.max(end_lnum - 1, 0),
			end_col = math.max(end_col, 0),
			message = message,
			source = "tlasany",
			severity = opts.severity or vim.diagnostic.severity.ERROR,
		}
	end

	-- Message text runs from the next non-empty line up to the next blank line.
	local function message_after(i)
		local j = i + 1
		while lines[j] and vim.trim(lines[j]) == "" do
			j = j + 1
		end
		local msg = {}
		while lines[j] and vim.trim(lines[j]) ~= "" do
			msg[#msg + 1] = vim.trim(lines[j])
			j = j + 1
		end
		return table.concat(msg, " "), j
	end

	local severity = vim.diagnostic.severity.ERROR
	-- Parse/lexical errors don't name their module; it's the file SANY is parsing.
	local parsing = module
	local i = 1
	while i <= #lines do
		local line = lines[i]
		local parsing_file = line:match("^Parsing file (.+)$")
		if parsing_file then
			parsing = vim.fn.fnamemodify(parsing_file, ":t:r")
		end
		if line:match("^Semantic warnings:") or line:match("^%*%*%* Warnings:") then
			severity = vim.diagnostic.severity.WARN
		elseif line:match("^Semantic errors:") or line:match("^%*%*%* Errors:") then
			severity = vim.diagnostic.severity.ERROR
		end

		local sl, sc, el, ec, from = line:match("^line (%d+), col (%d+) to line (%d+), col (%d+) of module (%S+)")
		local lex_l, lex_c, lex_msg = line:match("^Lexical error at line (%d+), column (%d+)%.%s*(.*)")
		if sl then
			local msg
			msg, i = message_after(i)
			add(msg, tonumber(sl), tonumber(sc), {
				end_lnum = tonumber(el),
				end_col = tonumber(ec),
				severity = severity,
				module = from,
			})
		elseif lex_l then
			add("Lexical error: " .. lex_msg, tonumber(lex_l), tonumber(lex_c), { module = parsing })
			i = i + 1
		elseif line:match("^%*%*%*Parse Error%*%*%*") then
			local msg
			msg, i = message_after(i - 1)
			msg = msg:gsub("^%*%*%*Parse Error%*%*%*%s*", "")
			local pl, pc = msg:match("at line (%d+), column (%d+)")
			add("Parse error: " .. msg, tonumber(pl) or 1, tonumber(pc) or 1, { module = parsing })
		elseif line:match("^%*%*%* Abort messages:") then
			-- Skip the "In module ..." / "Unknown location" header.
			local _, j = message_after(i)
			if #diags == 0 then
				add((message_after(j - 1)), 1, 1)
			end
			i = j
		else
			i = i + 1
		end
	end

	if #diags == 0 and output:match("Fatal errors") then
		add("tlasany failed; run :!tlasany % for details", 1, 1)
	end
	return diags
end

return {
	"mfussenegger/nvim-lint",
	event = { "BufReadPre", "BufNewFile" },
	config = function()
		local lint = require("lint")

		lint.linters.cspell = require("lint").linters.cspell
		lint.linters.cspell.args = {
			"lint",
			"--no-color",
			"--no-progress",
			"--no-summary",
			"--config",
			vim.fn.expand("~/.config/cspell/cspell.json"),
			function()
				return "stdin://" .. vim.api.nvim_buf_get_name(0)
			end,
		}

		lint.linters.textlint = {
			cmd = "textlint",
			prefer_local = "node_modules/.bin",
			stdin = true,
			append_fname = false,
			args = {
				"--format",
				"json",
				"--stdin",
				"--stdin-filename",
				function()
					return vim.api.nvim_buf_get_name(0)
				end,
			},
			stream = "stdout",
			ignore_exitcode = true,
			parser = parse_textlint_json,
		}

		-- SANY resolves EXTENDS/INSTANCE from the spec's directory and the file
		-- name must match the module, so lint the saved file from its directory.
		-- A function linter is re-evaluated per run, giving a per-buffer cwd.
		lint.linters.tlasany = function()
			return {
				cmd = "tlasany",
				cwd = vim.fs.dirname(vim.api.nvim_buf_get_name(0)),
				ignore_exitcode = true,
				parser = parse_sany,
			}
		end

		lint.linters_by_ft = {
			dockerfile = { "hadolint" },
			-- textlint only has the text and markdown plugins; any other extension
			-- fails with "Not found available plugin" and yields no diagnostics.
			markdown = { "textlint" },
			nix = { "statix", "deadnix" },
			text = { "textlint" },
			terraform = { "tflint" },
			yaml = { "yamllint" },
			zsh = { "zsh" },
		}

		local aug = vim.api.nvim_create_augroup("UserNvimLint", { clear = true })
		vim.api.nvim_create_autocmd({ "BufWritePost", "InsertLeave", "BufReadPost" }, {
			group = aug,
			callback = function(args)
				local max = 1024 * 1024
				local ok, stats = pcall(vim.uv.fs_stat, vim.api.nvim_buf_get_name(0))
				if ok and stats and stats.size > max then
					return
				end

				lint.try_lint()
				lint.try_lint("cspell")
				-- tlasany reads the file on disk (and starts a JVM), so run it only
				-- when that file was just read or written.
				if vim.bo.filetype == "tla" and args.event ~= "InsertLeave" then
					lint.try_lint("tlasany")
				end
			end,
		})
	end,
}
