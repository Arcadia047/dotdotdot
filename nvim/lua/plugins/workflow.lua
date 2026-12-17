return {
	{
		"stevearc/overseer.nvim",
		cmd = { "OverseerRun", "OverseerToggle", "OverseerOpen", "OverseerClose" },
		keys = {
			{
				"<leader>t",
				function()
					require("config.runner").test()
				end,
				desc = "Test Here",
			},
			{
				"<leader>T",
				function()
					require("config.runner").test(true)
				end,
				desc = "Repeat Test in This Checkout",
			},
			{
				"<leader>rr",
				function()
					require("config.runner").run()
				end,
				desc = "Run Current Context",
			},
			{ "<leader>rt", "<cmd>OverseerRun<cr>", desc = "Choose Project Task" },
			{
				"<leader>rl",
				function()
					require("config.runner").restart()
				end,
				desc = "Restart Last Finished Task in This Checkout",
			},
			{ "<leader>ro", "<cmd>OverseerToggle<cr>", desc = "Toggle Task Output" },
		},
		opts = {
			strategy = { "terminal", direction = "bottom", auto_scroll = true, quit_on_exit = "never" },
			task_list = {
				direction = "bottom",
				min_height = 8,
				max_height = 20,
				keymaps = {
					["<C-u>"] = "keymap.scroll_output_up",
					["<C-d>"] = "keymap.scroll_output_down",
					["<C-n>"] = "keymap.next_task",
					["<C-p>"] = "keymap.prev_task",
				},
			},
		},
	},
	{
		"MeanderingProgrammer/render-markdown.nvim",
		ft = { "markdown" },
		dependencies = { "nvim-treesitter/nvim-treesitter", "nvim-tree/nvim-web-devicons" },
		opts = {
			completions = { lsp = { enabled = true } },
			heading = { sign = false },
			code = { border = "thin", sign = false, width = "block" },
		},
	},
}
