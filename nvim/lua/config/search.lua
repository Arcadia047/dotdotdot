local M = {}
local flags = "--no-config --smart-case --fixed-strings --no-heading"

function M.files()
	local fzf = require("fzf-lua")
	local actions = require("fzf-lua.actions")
	local cwd = vim.fn.getcwd()
	local root = vim.fs.root(0, ".git") or vim.fs.root(cwd, ".git") or cwd

	-- Keep the existing rg stream when switching to a path filter. Only the
	-- literal text needs to survive the switch, never the result set.
	local saved = vim.fn.tempname()
	local file = vim.fn.shellescape(saved)
	local literal
	local restore = "disable-search+change-prompt(Text> )+change-header(Ctrl-G Filter Paths   Ctrl-O Matches)"
		.. "+transform-query(cat "
		.. file
		.. " && rm -f "
		.. file
		.. ")+rebind(change)"
	local toggle = ([=[transform:if test -f %s; then
		echo %s
	elif test -n "$FZF_QUERY"; then
		printf '%%s' "$FZF_QUERY" > %s
		echo "unbind(change)+enable-search+clear-query+change-prompt(Paths> )+change-header(Ctrl-G Search Literal Text   Ctrl-O Matches)"
	fi]=]):format(file, vim.fn.shellescape(restore), file)

	local function paths(selected)
		return vim.tbl_map(function(entry)
			return (entry:gsub(":%d+$", ""))
		end, selected)
	end

	local function open(action)
		return function(selected, opts)
			if not selected[1] then
				return
			end
			local query = literal or opts.last_query
			action(paths(selected), opts)
			if #selected == 1 and query and query ~= "" and vim.bo.buftype == "" then
				local case = query == vim.fn.tolower(query) and "\\c" or "\\C"
				local pattern = "\\V" .. case .. vim.fn.escape(query, "\\")
				vim.fn.setreg("/", pattern)
				vim.v.searchforward = 1
				vim.api.nvim_win_set_cursor(0, { 1, 0 })
				vim.fn.search(pattern, "cW")
				vim.cmd("normal! zvzz")
			end
		end
	end

	-- rg counts occurrences (including repeats on the same line). Let fzf
	-- render path:count directly without starting Neovim for each query.
	local command = [[q=<query>; test -n "$q" || exit 0; if test "${#q}" -lt 3; then sleep 0.09; fi; exec rg ]]
		.. flags
		.. [[ --line-buffered --color=never --with-filename --count-matches -e "$q" .]]
	fzf.fzf_live(command, {
		cwd = root,
		prompt = "Text> ",
		exec_empty_query = false,
		multiprocess = 1,
		stderr_to_stdout = false,
		preview = "test -n {..-2} || exit 0; q={q}; if test -f "
			.. file
			.. "; then q=$(cat "
			.. file
			.. "); fi; rg "
			.. flags
			.. ' -n -C1 -m200 --no-filename --max-columns=240 --max-columns-preview --color=always -e "$q" -- {..-2}',
		keymap = {
			fzf = {
				["ctrl-g"] = toggle,
				["ctrl-u"] = "preview-half-page-up",
				["ctrl-d"] = "preview-half-page-down",
			},
		},
		fzf_opts = {
			["--header"] = "Ctrl-G Filter Paths   Ctrl-O Matches",
			["--delimiter"] = "[/:]",
			["--with-nth"] = "{..-2}: ×{-1}",
			["--nth"] = "..-2",
			["--keep-right"] = true,
			["--freeze-right"] = "2",
			["--multi"] = true,
		},
		winopts = {
			on_close = function()
				if vim.fn.filereadable(saved) == 1 then
					literal = vim.fn.readfile(saved)[1]
					vim.fn.delete(saved)
				end
			end,
		},
		actions = {
			["enter"] = open(actions.file_edit_or_qf),
			["ctrl-x"] = open(actions.file_split),
			["ctrl-v"] = open(actions.file_vsplit),
			["ctrl-t"] = open(actions.file_tabedit),
			["ctrl-q"] = {
				prefix = "select-all",
				fn = function(selected, opts)
					actions.file_sel_to_qf(paths(selected), opts)
				end,
			},
			["ctrl-o"] = function(selected, opts)
				if selected[1] then
					fzf.grep({
						cwd = root,
						search = literal or opts.last_query,
						search_paths = { paths(selected)[1] },
						rg_opts = flags
							.. " --column --line-number --with-filename --max-columns=4096 --max-columns-preview --color=always -e",
						no_esc = true,
						rg_glob = false,
					})
				end
			end,
		},
	})
end

return M
