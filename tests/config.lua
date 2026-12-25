local repo = assert(vim.env.DOTDOTDOT_TEST_REPO)
local failures, checks = 0, 0
local function check(name, fn)
	checks = checks + 1
	local ok, err = pcall(fn)
	if ok then
		print("PASS " .. name)
	else
		failures = failures + 1
		print("FAIL " .. name .. ": " .. tostring(err))
	end
end
local function equal(actual, expected)
	assert(vim.deep_equal(actual, expected), vim.inspect(actual) .. " != " .. vim.inspect(expected))
end
package.path = repo .. "/nvim/lua/?.lua;" .. package.path

check("Rex uses Shift arrows for tabs and passes Ctrl-h/j/k/l through", function()
	local bindings, modes, actions_registered, settings = {}, {}, {}, {}
	_G.rex = {
		bind = function(key_spec, action, args)
			bindings[key_spec] = { action = action, args = args }
		end,
		mode = function(name, opts)
			modes[name] = opts
		end,
		action = function(spec)
			actions_registered[spec.name] = spec
		end,
		set = function(name, value)
			settings[name] = value
		end,
		match = {
			under = function(dir)
				return { kind = "under", dir = dir }
			end,
		},
	}
	dofile(repo .. "/rex/init.lua")
	_G.rex = nil
	equal(bindings["ctrl+h"], nil)
	equal(bindings["ctrl+l"], nil)
	equal(bindings["ctrl+j"], nil)
	equal(bindings["ctrl+k"], nil)
	equal(bindings["shift+left"].action, "client.tab.previous")
	equal(bindings["shift+right"].action, "client.tab.next")
	equal(bindings["ctrl+a>c"].action, "new_task")
	assert(actions_registered.new_task)
	equal(bindings["ctrl+a>h"], { action = "pane.focus", args = { direction = "left", wrap = false } })
	equal(bindings["ctrl+a>j"], { action = "pane.focus", args = { direction = "down", wrap = false } })
	equal(bindings["ctrl+a>k"], { action = "pane.focus", args = { direction = "up", wrap = false } })
	equal(bindings["ctrl+a>l"], { action = "pane.focus", args = { direction = "right", wrap = false } })
	equal(bindings["ctrl+a>["].action, "pane.copy_mode.enter")
	equal(bindings["ctrl+a>shift+r"].action, "client.config.reload")
	equal(bindings["ctrl+a>r"], { action = "client.mode.enter", args = { name = "resize" } })
	equal(modes.resize, { exclusive = true })
	equal(bindings["resize/h"], { action = "pane.resize", args = { direction = "left", amount = 5 } })
	equal(bindings["resize/escape"].action, "client.mode.exit")
	equal(bindings["resize/enter"].action, "client.mode.exit")
	for index = 1, 9 do
		equal(bindings["ctrl+a>" .. index], { action = "client.tab.goto", args = { index = index } })
	end
	equal(settings["resume.trust.nvim"], {
		command = { "nvim", "-S", { kind = "under", dir = "~/.local/state/nvim/sessions" } },
	})
end)
check("neovim osc7577 resume clears env token and signs session report", function()
	vim.env.OSC7577_TOKEN = "secret-test-token"
	local resume = dofile(repo .. "/nvim/lua/config/rex_resume.lua")
	resume.setup()
	equal(vim.env.OSC7577_TOKEN, nil)
	equal(resume.has_token(), true)
	local session_path = "/tmp/sessions/project.vim"
	local report = resume.format_report(session_path, "secret-test-token", 4242, 1700000000)
	local expected_argv = table.concat({
		vim.base64.encode("nvim"),
		vim.base64.encode("-S"),
		vim.base64.encode(session_path),
	}, ",")
	local body = "pid=4242:time=1700000000:argv=" .. expected_argv
	local mac = vim.fn.sha256(body .. ":secret-test-token")
	equal(report, "\27]7577;" .. body .. ":mac=" .. mac .. "\27\\")
	local saves = 0
	local attached = resume.attach_persistence({
		save = function()
			saves = saves + 1
		end,
	})
	equal(attached, true)
	local buf = vim.api.nvim_create_buf(true, false)
	vim.api.nvim_buf_set_name(buf, "/tmp/rex-resume-test.txt")
	vim.api.nvim_exec_autocmds("BufWritePost", { buffer = buf })
	vim.api.nvim_exec_autocmds("BufWritePost", { buffer = buf })
	equal(saves, 1) -- Debounced second write within window.
	vim.api.nvim_exec_autocmds("FocusLost", {})
	equal(saves, 2) -- FocusLost forces save.
	resume.stop()
	vim.api.nvim_exec_autocmds("FocusLost", {})
	equal(saves, 2) -- stop() halts automatic persistence saves.
	vim.api.nvim_buf_delete(buf, { force = true })
end)
check("editor theme follows forced mode and maps to rose-pine variants", function()
	vim.env.DOTFILES_THEME_FORCE = "dark"
	local spec = dofile(repo .. "/nvim/lua/plugins/theme.lua")
	local theme = require("config.theme")
	equal(theme.mode(), "dark")
	equal(theme.variant(theme.mode()), "main")
	equal(spec[1].name, "rose-pine")
	vim.env.DOTFILES_THEME_FORCE = "light"
	equal(theme.mode(), "light")
	equal(theme.variant(theme.mode()), "dawn")
	vim.env.DOTFILES_THEME_FORCE = nil
end)
check("unversioned JDK retains discovered path", function()
	local java = dofile(repo .. "/nvim/lua/config/java.lua")
	local runtime = java.runtimes()[1]
	assert(runtime)
	equal(runtime.path, vim.env.HOMEBREW_PREFIX .. "/opt/openjdk/libexec/openjdk.jdk/Contents/Home")
end)
check("missing requested JDK is rejected", function()
	vim.env.DOTDOTDOT_JAVA_VERSION = "17"
	local java = dofile(repo .. "/nvim/lua/config/java.lua")
	local ok = pcall(java.runtimes)
	vim.env.DOTDOTDOT_JAVA_VERSION = nil
	assert(not ok, "silently selected a different runtime")
end)

local function fixture_jdk(directory, version)
	local home = vim.env.HOMEBREW_PREFIX .. "/" .. directory
	vim.fn.mkdir(home .. "/bin", "p")
	vim.fn.writefile({ "#!/bin/sh", "exit 0" }, home .. "/bin/java")
	vim.uv.fs_chmod(home .. "/bin/java", 493)
	vim.fn.writefile({ 'JAVA_VERSION="' .. version .. '.0.1"' }, home .. "/release")
	return home
end
check("Java 17 project runs with independent Java 25 launcher", function()
	local java = dofile(repo .. "/nvim/lua/config/java.lua")
	fixture_jdk("opt/openjdk@17/libexec/openjdk.jdk/Contents/Home", "17")
	vim.env.DOTDOTDOT_JAVA_VERSION = "17"
	equal(java.project().version, "17")
	equal(java.launcher().version, "25")
	vim.env.DOTDOTDOT_JDTLS_JAVA_VERSION = "17"
	assert(not pcall(java.launcher), "accepted Java 17 for jdtls")
	vim.env.DOTDOTDOT_JAVA_VERSION = nil
	vim.env.DOTDOTDOT_JDTLS_JAVA_VERSION = nil
end)
check("custom JAVA_HOME is used verbatim", function()
	local java = dofile(repo .. "/nvim/lua/config/java.lua")
	local home = fixture_jdk("custom JDK/Contents/Home", "21")
	vim.env.JAVA_HOME = home
	equal(java.project().path, home)
	equal(java.project().version, "21")
	equal(java.launcher().version, "25")
	vim.env.JAVA_HOME = nil
end)
check("invalid explicit JAVA_HOME is rejected", function()
	vim.env.JAVA_HOME = "/no-such-jdk"
	assert(not pcall(dofile(repo .. "/nvim/lua/config/java.lua").runtimes))
	vim.env.JAVA_HOME = nil
end)
check("editor palette colors match theme/palette.tsv in both modes", function()
	local theme = require("config.theme")
	equal(theme.colors("dark").base, "#191724")
	equal(theme.colors("dark").text, "#e0def4")
	equal(theme.colors("light").base, "#faf4ed")
	equal(theme.colors("light").text, "#464261")
end)
check("terminal Neovim keeps the 55-column typography grid and single-cell icons", function()
	require("config.options")
	equal(vim.g.have_nerd_font, true)
	equal(vim.o.ambiwidth, "single")
	local rows = vim.fn.readfile(repo .. "/terminal/grid.txt")
	equal(#rows, 5)
	for _, row in ipairs(rows) do
		equal(vim.fn.strdisplaywidth(row), 55)
		local cells, column = {}, 1
		for _, ch in ipairs(vim.fn.split(row, "\\zs")) do
			cells[column] = ch
			column = column + vim.fn.strdisplaywidth(ch)
		end
		for col = 1, 55, 9 do
			equal(cells[col], "|")
		end
	end
	for _, icon in ipairs(vim.fn.split("󰈙", "\\zs")) do
		equal(vim.fn.strdisplaywidth(icon), 1)
	end
end)
print(string.format("%d checks, %d failures", checks, failures))
if failures > 0 then
	vim.cmd("cquit")
end
