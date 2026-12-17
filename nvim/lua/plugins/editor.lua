return {
	{
		"nvim-tree/nvim-web-devicons",
		lazy = true,
		opts = {},
	},
	{
		"ibhagwan/fzf-lua",
		cmd = "FzfLua",
		opts = function()
			local actions = require("fzf-lua.actions")
			return {
				files = { hidden = true },
				git = {
					files = { cmd = "git -c core.quotepath=false ls-files --exclude-standard", git_icons = false },
				},
				keymap = {
					builtin = { true, ["<C-u>"] = "preview-half-page-up", ["<C-d>"] = "preview-half-page-down" },
				},
				actions = {
					files = {
						true,
						["ctrl-x"] = actions.file_split,
						["ctrl-q"] = { prefix = "select-all", fn = actions.file_sel_to_qf },
					},
				},
				-- The buffer picker otherwise uses Ctrl-X to delete a buffer.
				buffers = { actions = { ["ctrl-x"] = actions.file_split } },
				previewers = {
					codeaction = { diff_opts = { algorithm = "patience", ignore_whitespace = true } },
				},
				winopts = {
					on_create = function(win)
						-- Keep prompt editing in fzf instead of cycling editor buffers.
						for _, key in ipairs({ "<C-h>", "<C-l>" }) do
							vim.keymap.set("t", key, key, { buffer = win.bufnr })
						end
					end,
				},
			}
		end,
		keys = {
			{
				"<leader>/",
				function()
					local cwd = vim.fn.getcwd()
					require("fzf-lua").live_grep_native({
						cwd = vim.fs.root(0, ".git") or vim.fs.root(cwd, ".git") or cwd,
						exec_empty_query = false,
						rg_opts = "--column --line-number --no-heading --color=always --smart-case "
							.. "--fixed-strings --max-columns=4096 --max-columns-preview -e",
						-- Live search goes to rg. Ctrl-G switches to fzf, matching
						-- only the path in each path:line:column:text result.
						fzf_opts = { ["--delimiter"] = ":", ["--nth"] = "1", ["--wrap"] = true },
						actions = {
							["ctrl-g"] = {
								fn = require("fzf-lua.actions").grep_lgrep,
								header = function(opts)
									return opts.is_live and "Filter Paths" or "Search Literal Text"
								end,
							},
						},
					})
				end,
				desc = "Search Worktree (Literal)",
			},
			{ "<leader><space>", "<cmd>FzfLua files<cr>", desc = "Find Files" },
			{
				"<leader>fb",
				function()
					require("config.navigation").in_editor(function()
						require("fzf-lua").buffers()
					end)
				end,
				desc = "Buffers",
			},
			{ "<leader>fc", "<cmd>FzfLua commands<cr>", desc = "Commands" },
			{ "<leader>fg", "<cmd>FzfLua git_files<cr>", desc = "Git Files" },
			{ "<leader>fh", "<cmd>FzfLua helptags<cr>", desc = "Help Tags" },
			{ "<leader>fk", "<cmd>FzfLua keymaps<cr>", desc = "Keymaps" },
			{ "<leader>fr", "<cmd>FzfLua oldfiles<cr>", desc = "Recent Files" },
			{
				"<leader>ca",
				function()
					-- A fix belongs to the current selection. Close its temporary
					-- vim.ui.select handler on cancel as well as on acceptance.
					require("fzf-lua").lsp_code_actions({ jump1 = false, no_resume = true, silent = true })
				end,
				mode = { "n", "x" },
				desc = "Code Action (Preview)",
			},
		},
	},
	{
		"akinsho/bufferline.nvim",
		event = "VeryLazy",
		dependencies = { "nvim-tree/nvim-web-devicons", "rose-pine/neovim" },
		keys = {
			{
				"[b",
				function()
					require("config.navigation").buffer("BufferLineCyclePrev")
				end,
				desc = "Previous Buffer",
			},
			{
				"]b",
				function()
					require("config.navigation").buffer("BufferLineCycleNext")
				end,
				desc = "Next Buffer",
			},
			{
				"<leader>bp",
				function()
					require("config.navigation").buffer("BufferLineTogglePin")
				end,
				desc = "Pin Buffer",
			},
			{
				"<leader>bc",
				function()
					require("config.navigation").buffer("BufferLineCloseOthers")
				end,
				desc = "Close Other Buffers",
			},
			{
				"<leader>bd",
				function()
					require("config.navigation").buffer("confirm bdelete")
				end,
				desc = "Close Current Buffer",
			},
			-- Visible buffer ordinals match Rex tab numbers.
			{
				"<leader>1",
				function()
					require("config.navigation").buffer_number(1)
				end,
				desc = "Buffer 1",
			},
			{
				"<leader>2",
				function()
					require("config.navigation").buffer_number(2)
				end,
				desc = "Buffer 2",
			},
			{
				"<leader>3",
				function()
					require("config.navigation").buffer_number(3)
				end,
				desc = "Buffer 3",
			},
			{
				"<leader>4",
				function()
					require("config.navigation").buffer_number(4)
				end,
				desc = "Buffer 4",
			},
			{
				"<leader>5",
				function()
					require("config.navigation").buffer_number(5)
				end,
				desc = "Buffer 5",
			},
			{
				"<leader>6",
				function()
					require("config.navigation").buffer_number(6)
				end,
				desc = "Buffer 6",
			},
			{
				"<leader>7",
				function()
					require("config.navigation").buffer_number(7)
				end,
				desc = "Buffer 7",
			},
			{
				"<leader>8",
				function()
					require("config.navigation").buffer_number(8)
				end,
				desc = "Buffer 8",
			},
			{
				"<leader>9",
				function()
					require("config.navigation").buffer_number(9)
				end,
				desc = "Buffer 9",
			},
		},
		opts = function()
			return {
				options = {
					numbers = "ordinal",
					diagnostics = "nvim_lsp",
					always_show_bufferline = false,
					separator_style = "thin",
				},
			}
		end,
	},
	{
		"folke/which-key.nvim",
		event = "VeryLazy",
		opts = { preset = "classic" },
		config = function(_, opts)
			local wk = require("which-key")
			wk.setup(opts)
			wk.add({
				{ "<leader>b", group = "Buffers" },
				{ "<leader>bd", desc = "Close Current Buffer" },
				{ "<leader>c", group = "Code" },
				{ "<leader>f", group = "Find" },
				{ "<leader>g", group = "Git" },
				{ "<leader>h", group = "Git Hunk" },
				{ "<leader>r", group = "Run" },
				{ "<leader>s", group = "Session" },
				{ "<leader>u", group = "UI" },
				{ "<leader>v", group = "Vim Training" },
				{ "<leader>w", group = "Windows" },
				{ "<leader>x", group = "Diagnostics" },
			})
		end,
	},
	{
		"m4xshen/hardtime.nvim",
		version = "1.*",
		lazy = false,
		dependencies = { "MunifTanjim/nui.nvim" },
		keys = {
			{ "<leader>vt", "<cmd>Hardtime toggle<cr>", desc = "Toggle Vim Training" },
			{ "<leader>vr", "<cmd>Hardtime report<cr>", desc = "Vim Habit Report" },
		},
		opts = {
			enabled = true,
			hint = true,
			notification = true,
			timeout = 2500,
			restriction_mode = "block",
			-- Keep list navigation free in the bundled directory and undo views.
			disabled_filetypes = { directory = true, ["nvim%-undotree"] = true },
			disable_mouse = false,
			disabled_keys = {
				["<Up>"] = false,
				["<Down>"] = false,
				["<Left>"] = false,
				["<Right>"] = false,
			},
		},
	},
	{
		"folke/persistence.nvim",
		lazy = false,
		opts = {},
		keys = {
			{
				"<leader>sl",
				function()
					require("persistence").load()
				end,
				desc = "Restore Session",
			},
			{
				"<leader>ss",
				function()
					require("persistence").select()
				end,
				desc = "Select Session",
			},
			{
				"<leader>sd",
				function()
					require("config.rex_resume").stop()
					require("persistence").stop()
				end,
				desc = "Stop Session Saving",
			},
		},
		config = function(_, opts)
			local persistence = require("persistence")
			persistence.setup(opts)
			require("config.rex_resume").attach_persistence(persistence)
			vim.api.nvim_create_autocmd("VimEnter", {
				once = true,
				callback = function()
					-- An explicit -S (including Rex replay) has already restored its session.
					if vim.v.this_session ~= "" then
						return
					end
					local argc = vim.fn.argc()
					local restore = argc == 0
					if argc == 1 then
						local arg = vim.fn.argv(0)
						restore = vim.fn.isdirectory(arg) == 1
					end
					if restore then
						vim.schedule(function()
							pcall(persistence.load)
						end)
					end
				end,
			})
		end,
	},
	{
		"lewis6991/gitsigns.nvim",
		event = { "BufReadPre", "BufNewFile" },
		opts = {
			current_line_blame = false,
			on_attach = function(bufnr)
				local gs = require("gitsigns")
				local function map(mode, lhs, rhs, desc)
					vim.keymap.set(mode, lhs, rhs, { buffer = bufnr, desc = desc })
				end

				map("n", "]h", function()
					if vim.wo.diff then
						vim.cmd.normal({ "]h", bang = true })
						return
					end
					vim.schedule(gs.next_hunk)
				end, "Next Hunk")
				map("n", "[h", function()
					if vim.wo.diff then
						vim.cmd.normal({ "[h", bang = true })
						return
					end
					vim.schedule(gs.prev_hunk)
				end, "Previous Hunk")
				map("n", "<leader>hs", gs.stage_hunk, "Stage Hunk")
				map("n", "<leader>hr", gs.reset_hunk, "Reset Hunk")
				map("n", "<leader>hS", gs.stage_buffer, "Stage Buffer")
				map("n", "<leader>hu", gs.undo_stage_hunk, "Undo Stage Hunk")
				map("n", "<leader>hR", gs.reset_buffer, "Reset Buffer")
				map("n", "<leader>hp", gs.preview_hunk, "Preview Hunk")
				map("n", "<leader>hb", gs.blame_line, "Blame Line")
				map("n", "<leader>hB", gs.toggle_current_line_blame, "Toggle Line Blame")
				map("n", "<leader>hd", gs.diffthis, "Diff This")
				map({ "o", "x" }, "ih", gs.select_hunk, "Select Hunk")
			end,
		},
	},
	{
		"folke/trouble.nvim",
		cmd = "Trouble",
		keys = {
			{ "<leader>xx", "<cmd>Trouble diagnostics toggle<cr>", desc = "Diagnostics" },
			{ "<leader>xX", "<cmd>Trouble diagnostics toggle filter.buf=0<cr>", desc = "Buffer Diagnostics" },
			{ "<leader>xq", "<cmd>Trouble qflist toggle<cr>", desc = "Quickfix List" },
			{ "<leader>xl", "<cmd>Trouble loclist toggle<cr>", desc = "Location List" },
		},
		opts = { auto_preview = false, focus = false, follow = true },
	},
}
