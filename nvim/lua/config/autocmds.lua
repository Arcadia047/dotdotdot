local group = vim.api.nvim_create_augroup("UserConfig", { clear = true })

-- Keep the cursor inside the middle ~30% band of the window while moving
-- with j/k: scrolling starts once the cursor comes within 30% of the top
-- or bottom edge. Recomputed per window so splits scale independently.
local function rescale_scrolloff(args)
	if args.event ~= "VimResized" then
		local height = vim.api.nvim_win_get_height(0)
		if height > 0 then
			vim.wo.scrolloff = math.floor(height * 0.3)
		end
		return
	end
	-- On VimResized, rescale every window after the resize-equalize autocmd
	-- has run, since pre-resize heights are stale during the event itself.
	vim.schedule(function()
		for _, win in ipairs(vim.api.nvim_list_wins()) do
			if vim.api.nvim_win_is_valid(win) then
				local height = vim.api.nvim_win_get_height(win)
				if height > 0 then
					vim.wo[win].scrolloff = math.floor(height * 0.3)
				end
			end
		end
	end)
end

vim.api.nvim_create_autocmd({ "WinNew", "WinEnter", "VimResized", "BufWinEnter" }, {
	group = group,
	desc = "Keep cursor near the center of each window",
	callback = rescale_scrolloff,
})

vim.api.nvim_create_autocmd("TextYankPost", {
	group = group,
	desc = "Highlight yanked text",
	callback = function()
		local highlight = vim.hl.hl_op or vim.hl.on_yank
		highlight({ timeout = 150 })
	end,
})

vim.api.nvim_create_autocmd({ "FocusGained", "TermClose", "TermLeave" }, {
	group = group,
	desc = "Reload files changed outside Neovim",
	command = "checktime",
})

vim.api.nvim_create_autocmd("BufReadPost", {
	group = group,
	desc = "Return to the last edit position",
	callback = function(args)
		local mark = vim.api.nvim_buf_get_mark(args.buf, '"')
		local line_count = vim.api.nvim_buf_line_count(args.buf)
		if mark[1] > 0 and mark[1] <= line_count then
			pcall(vim.api.nvim_win_set_cursor, 0, mark)
		end
	end,
})

vim.api.nvim_create_autocmd("VimResized", {
	group = group,
	desc = "Keep splits evenly sized",
	command = "tabdo wincmd =",
})

vim.api.nvim_create_autocmd("FileType", {
	group = group,
	pattern = { "help", "qf", "checkhealth", "lspinfo", "man", "nvim-undotree" },
	desc = "Close utility windows with q",
	callback = function(args)
		vim.keymap.set("n", "q", "<cmd>close<cr>", { buffer = args.buf, silent = true, desc = "Close Window" })
	end,
})

-- nvim.dir marks the buffer listed on every render, including R. This event
-- runs while the listing is writable, before Neovim selects the entry.
vim.api.nvim_create_autocmd("User", {
	group = group,
	pattern = "DirReadPost",
	callback = function(args)
		local dir = vim.api.nvim_buf_get_name(args.buf)
		if vim.fn.isdirectory(dir) ~= 1 then
			return
		end
		vim.bo[args.buf].buflisted = false
		vim.bo[args.buf].bufhidden = "wipe"
		if dir ~= "/" then
			local empty = vim.api.nvim_buf_line_count(args.buf) == 1 and vim.fn.getline(1) == ""
			vim.api.nvim_buf_set_lines(args.buf, 0, empty and 1 or 0, false, { "../" })
		end
	end,
})

vim.api.nvim_create_autocmd("FileType", {
	group = group,
	pattern = "directory",
	callback = function(args)
		local dir = vim.api.nvim_buf_get_name(args.buf)
		if vim.fn.isdirectory(dir) ~= 1 then
			return
		end
		local function map(key, action, desc)
			vim.keymap.set("n", key, action, { buffer = args.buf, desc = desc })
		end
		vim.keymap.set("n", "<CR>", function()
			return vim.api.nvim_get_current_line() == "../" and "<Plug>(nvim-dir-up)" or "<Plug>(nvim-dir-open)"
		end, { buffer = args.buf, expr = true, desc = "Open directory entry" })
		map("<leader>e", function()
			local previous = vim.fn.bufnr("#")
			if previous > 0 then
				vim.api.nvim_set_current_buf(previous)
			else
				vim.cmd.enew()
			end
		end, "Return to File")
		map("U", function()
			vim.system({ "open", vim.fn.expand("~/.Trash") })
		end, "Open Trash in Finder")
		map("d", function()
			-- Only act on a single local entry. Never pass a shell command or
			-- a trailing slash that might dereference a directory symlink.
			local name = vim.api.nvim_get_current_line():gsub("/$", "")
			if name == "" or name == "." or name == ".." or name:find("[/%c]") then
				return
			end
			local path = vim.fs.joinpath(dir, name)
			if vim.fn.confirm("Move " .. path .. " to Trash?", "&Move\n&Cancel", 2) ~= 1 then
				return
			end
			local result = vim.system({ "/usr/bin/trash", path }, { text = true }):wait()
			if result.code ~= 0 then
				vim.notify(result.stderr, vim.log.levels.ERROR)
				return
			end
			vim.api.nvim_feedkeys(vim.keycode("<Plug>(nvim-dir-reload)"), "m", false)
		end, "Move to Trash")
	end,
})

vim.api.nvim_create_autocmd("FileType", {
	group = group,
	pattern = "*",
	desc = "Do not continue comments on a new line",
	callback = function()
		vim.opt_local.formatoptions:remove({ "c", "r", "o" })
	end,
})

vim.api.nvim_create_autocmd("FileType", {
	group = group,
	pattern = "go",
	desc = "Use Go indentation defaults",
	callback = function()
		vim.opt_local.expandtab = false
		vim.opt_local.tabstop = 4
		vim.opt_local.shiftwidth = 4
		vim.opt_local.softtabstop = 4
	end,
})

vim.api.nvim_create_autocmd("FileType", {
	group = group,
	pattern = "kotlin",
	desc = "Match ktlint's four-space default before project EditorConfig applies",
	callback = function()
		vim.opt_local.expandtab = true
		vim.opt_local.tabstop = 4
		vim.opt_local.shiftwidth = 4
		vim.opt_local.softtabstop = 4
	end,
})

vim.api.nvim_create_autocmd("FileType", {
	group = group,
	pattern = "make",
	desc = "Preserve tabs in Makefiles",
	callback = function()
		vim.opt_local.expandtab = false
	end,
})
