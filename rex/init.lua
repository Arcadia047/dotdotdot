-- Hybrid Rex configuration: files stay in Neovim buffers (Ctrl-h/l),
-- tasks live in native Rex tabs (Ctrl-k/j, Shift-Left/Right, Cmd-T/W/1..9),
-- and Ctrl-a preserves tmux-style split/focus/resize/copy muscle memory.

-- Primary task switching (Ctrl-h/l remain unbound for Neovim and zsh).
rex.bind("ctrl+j", "client.tab.next")
rex.bind("ctrl+k", "client.tab.previous")
rex.bind("shift+left", "client.tab.previous")
rex.bind("shift+right", "client.tab.next")

-- Open a new tab in the current terminal's working directory.
rex.action({
	name = "new_task",
	title = "New Task in Current Session",
	run = function(ctx)
		local process = rex.block.call("com.superlogical.terminal", "process")
		local foreground = process and process.foreground
		local window = assert(rex.session.new_window({
			layout = rex.layout.block({
				flavor = "com.superlogical.terminal.shell",
				options = { cwd = foreground and foreground.cwd },
			}),
		}))
		rex.client.queue("session.select", { session_id = ctx.session_id, window_id = window.window_id })
	end,
})

-- Task/tab management under Ctrl-a (native Cmd-T/W/D/1..9 remain enabled).
rex.bind("ctrl+a>c", "new_task")
rex.bind("ctrl+a>tab", "client.navigate.back")
rex.bind("ctrl+a>w", "pane.go_to")
rex.bind("ctrl+a>s", "session.switch")
rex.bind("ctrl+a>x", "pane.close")
rex.bind("ctrl+a>shift+7", "client.tab.close") -- & on a US keyboard
for index = 1, 9 do
	rex.bind("ctrl+a>" .. index, "client.tab.goto", { index = index })
end

-- Splits, non-wrapping pane focus, pane moves, and zoom.
rex.bind("ctrl+a>shift+[Backslash]", "pane.split.right") -- | on a US keyboard
rex.bind("ctrl+a>-", "pane.split.down")
rex.bind("ctrl+a>h", "pane.focus", { direction = "left", wrap = false })
rex.bind("ctrl+a>j", "pane.focus", { direction = "down", wrap = false })
rex.bind("ctrl+a>k", "pane.focus", { direction = "up", wrap = false })
rex.bind("ctrl+a>l", "pane.focus", { direction = "right", wrap = false })
rex.bind("ctrl+a>shift+h", "pane.move", { direction = "left" })
rex.bind("ctrl+a>shift+j", "pane.move", { direction = "down" })
rex.bind("ctrl+a>shift+k", "pane.move", { direction = "up" })
rex.bind("ctrl+a>shift+l", "pane.move", { direction = "right" })
rex.bind("ctrl+a>z", "pane.zoom")

-- Copy mode, config reload, and literal shell keys.
rex.bind("ctrl+a>[", "pane.copy_mode.enter")
rex.bind("ctrl+a>shift+r", "client.config.reload")
rex.bind("ctrl+a>ctrl+a", "pane.send_key", { key = "ctrl+a" })
rex.bind("ctrl+a>ctrl+k", "pane.send_key", { key = "ctrl+k" })
rex.bind("ctrl+a>ctrl+l", "pane.send_key", { key = "ctrl+l" })

-- Exclusive resize mode: h/l width, k/j height; Escape/Enter/Ctrl-c exits.
rex.mode("resize", { exclusive = true })
rex.bind("ctrl+a>r", "client.mode.enter", { name = "resize" })
rex.bind("resize/h", "pane.resize", { direction = "left", amount = 5 })
rex.bind("resize/j", "pane.resize", { direction = "down", amount = 5 })
rex.bind("resize/k", "pane.resize", { direction = "up", amount = 5 })
rex.bind("resize/l", "pane.resize", { direction = "right", amount = 5 })
rex.bind("resize/escape", "client.mode.exit")
rex.bind("resize/enter", "client.mode.exit")
rex.bind("resize/ctrl+c", "client.mode.exit")

-- Trust Neovim OSC 7577 resume reports strictly inside persistence.nvim's session directory.
rex.set("resume.trust.nvim", {
	command = { "nvim", "-S", rex.match.under("~/.local/state/nvim/sessions") },
})
