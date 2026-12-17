local repo = assert(vim.env.DOTDOTDOT_TEST_REPO)
local registry, packages, installed, installing = {}, {}, {}, {}
local refreshes, installs, notices = 0, 0, {}
local enabled, executable = {}, {}
local original_notify, original_executable = vim.notify, vim.fn.executable
local original_enable, original_is_enabled = vim.lsp.enable, vim.lsp.is_enabled
vim.notify = function(message)
	table.insert(notices, message)
end
vim.fn.executable = function(command)
	return executable[command] and 1 or 0
end
vim.lsp.enable = function(name)
	enabled[name] = true
end
vim.lsp.is_enabled = function(name)
	return enabled[name] or false
end
registry.is_installed = function(name)
	return installed[name] or false
end
registry.get_all_package_names = function()
	return { "clangd", "clang-format" }
end
registry.refresh = function(callback)
	refreshes = refreshes + 1
	vim.schedule(callback)
end
registry.get_package = function(name)
	if packages[name] then
		return packages[name]
	end
	local pkg = { handlers = {} }
	function pkg:is_installed()
		return installed[name] or false
	end
	function pkg:is_installing()
		return installing[name] or false
	end
	function pkg:on(event, callback)
		self.handlers[event] = callback
	end
	function pkg:off(event)
		self.handlers[event] = nil
	end
	function pkg:install()
		installs = installs + 1
		installing[name] = true
	end
	packages[name] = pkg
	return pkg
end
package.loaded["mason-registry"] = registry
function registry:on(event, callback)
	assert(event == "update:success")
	self.updated = callback
end
function registry.get_all_package_specs()
	return {
		{ name = "clangd", neovim = { lspconfig = "clangd" } },
		{ name = "html-lsp", neovim = { lspconfig = "html" } },
		{ name = "clang-format" },
	}
end
local function pump()
	vim.wait(30, function()
		return false
	end, 1)
end
local function fresh()
	packages, installed, installing = {}, {}, {}
	refreshes, installs, notices, enabled, executable = 0, 0, {}, {}, {}
	return dofile(repo .. "/nvim/lua/config/tools.lua")
end
local function emit(name, success)
	installed[name], installing[name] = success, false
	if success then
		executable[name] = true
	end
	packages[name].handlers[success and "install:success" or "install:failed"]()
	pump()
end
local count = 0
local function check(name, fn)
	fn()
	count = count + 1
	print("PASS " .. name)
end
check("concurrent file requests share one installation and all callbacks complete", function()
	local tools, completed = fresh(), 0
	tools.install({ "clangd" }, function(ok)
		assert(ok)
		completed = completed + 1
	end)
	tools.install({ "clangd" }, function(ok)
		assert(ok)
		completed = completed + 1
	end)
	pump()
	assert(installs == 1 and refreshes == 1 and completed == 0)
	emit("clangd", true)
	assert(completed == 2 and packages.clangd.handlers["install:failed"] == nil)
end)
check("installed tools do not refresh or reinstall", function()
	local tools, completed = fresh(), false
	installed.clangd = true
	tools.install({ "clangd" }, function(ok)
		completed = ok
	end)
	assert(completed and installs == 0 and refreshes == 0)
end)
check("an installation already started by Mason is adopted", function()
	local tools, completed = fresh(), false
	installing.clangd = true
	tools.install({ "clangd" }, function(ok)
		completed = ok
	end)
	pump()
	assert(installs == 0)
	emit("clangd", true)
	assert(completed)
end)
check("failed installations report once without a retry loop", function()
	local tools, completed = fresh(), 0
	tools.install({ "clangd" }, function(ok)
		assert(not ok)
		completed = completed + 1
	end)
	pump()
	emit("clangd", false)
	tools.install({ "clangd" }, function(ok)
		assert(not ok)
		completed = completed + 1
	end)
	pump()
	assert(installs == 1 and completed == 2)
	assert(#vim.tbl_filter(function(s)
		return s:find("Could not install", 1, true)
	end, notices) == 1)
	assert(packages.clangd.handlers["install:success"] == nil)
end)
check("CUDA requests its server and formatter; server enables as soon as ready", function()
	local tools = fresh()
	vim.lsp.config("clangd", { cmd = { "clangd" }, filetypes = { "cuda" } })
	vim.api.nvim_buf_set_name(0, "/tmp/dotdotdot-tooling-fixture.cu")
	vim.bo.filetype = "cuda"
	tools.setup({ clangd = {} })
	pump()
	assert(installs == 0 and refreshes == 0 and not enabled.clangd, "opening a buffer downloaded tools")
	vim.cmd.ToolingInstall()
	pump()
	assert(installs == 2 and not enabled.clangd)
	emit("clangd", true)
	assert(enabled.clangd and not installed["clang-format"])
	emit("clang-format", false)
	vim.cmd.ToolingInstall()
	pump()
	assert(installs == 3, "manual retry did not restart the failed formatter")
	emit("clang-format", true)
end)
check("server package names follow Mason registry updates without a refresh on file open", function()
	local tools = fresh()
	vim.lsp.config("clangd", { cmd = { "clangd" }, filetypes = { "cuda" } })
	vim.bo.filetype = "cuda"
	installed["clang-format"] = true
	tools.setup({ clangd = {} })
	assert(vim.deep_equal(tools.requirements(0), { "clangd" }))
	local original = registry.get_all_package_specs
	registry.get_all_package_specs = function()
		return { { name = "renamed-server", neovim = { lspconfig = "clangd" } } }
	end
	assert(vim.deep_equal(tools.requirements(0), { "clangd" }))
	registry.updated()
	assert(vim.deep_equal(tools.requirements(0), { "renamed-server" }))
	registry.get_all_package_specs = original
	assert(refreshes == 0 and installs == 0)
end)
check("manual Shell tooling repair leaves ShellCheck to Homebrew", function()
	local tools = fresh()
	vim.bo.filetype = "sh"
	tools.setup({})
	assert(vim.deep_equal(tools.requirements(0), { "shfmt" }))
end)
check("installed native command-function servers enable without reinstalling", function()
	local tools = fresh()
	installed["html-lsp"] = true
	vim.lsp.config("html", { cmd = function() end, filetypes = { "html" } })
	vim.bo.filetype = "html"
	tools.setup({ html = {} })
	pump()
	assert(enabled.html, "native launcher was skipped")
	assert(installs == 0, "opening HTML installed a formatter")
end)
check("native launchers reuse executables from the system", function()
	local tools = fresh()
	installed.prettier = true
	executable["vscode-html-language-server"] = true
	registry.get_package("html-lsp").spec = { bin = { ["vscode-html-language-server"] = "node:server" } }
	tools.setup({ html = {} })
	pump()
	assert(enabled.html and installs == 0)
end)
check("native launchers reuse executables from the project", function()
	local tools = fresh()
	installed.prettier = true
	vim.api.nvim_buf_set_name(0, "/tmp/dotdotdot-native/project/index.html")
	executable["/tmp/dotdotdot-native/node_modules/.bin/vscode-html-language-server"] = true
	registry.get_package("html-lsp").spec = { bin = { ["vscode-html-language-server"] = "node:server" } }
	tools.setup({ html = {} })
	pump()
	assert(enabled.html and installs == 0)
end)
check("missing native launcher installs once and enables after completion", function()
	local tools = fresh()
	installed.prettier = true
	registry.get_package("html-lsp").spec = { bin = { ["vscode-html-language-server"] = "node:server" } }
	tools.setup({ html = {} })
	pump()
	assert(installs == 0 and not enabled.html, "reading HTML installed a language server")
	vim.cmd.ToolingInstall()
	pump()
	assert(installs == 1 and not enabled.html)
	emit("html-lsp", true)
	assert(enabled.html)
end)
vim.notify, vim.fn.executable = original_notify, original_executable
vim.lsp.enable, vim.lsp.is_enabled = original_enable, original_is_enabled
check("frontend settings stay within the worktree and only explicit config enables format-on-save", function()
	local web = dofile(repo .. "/nvim/lua/config/web.lua")
	local root = vim.fn.tempname()
	local project = root .. "/work"
	local ui = project .. "/ui"
	vim.fn.mkdir(ui, "p")
	vim.fn.writefile({ "{}" }, root .. "/.prettierrc")
	vim.fn.writefile({ "gitdir: ../other" }, project .. "/.git")
	vim.fn.writefile({ '{"devDependencies":{"prettier":"3"}}' }, ui .. "/package.json")
	local buf = vim.api.nvim_create_buf(true, false)
	vim.api.nvim_buf_set_name(buf, ui .. "/app.tsx")
	vim.bo[buf].filetype = "typescriptreact"
	assert(not web.formatter(buf) and web.formatters(buf)[1] == "prettier")
	local ctx = { buf = buf, dirname = ui }
	assert(web.prettier.prepend_args(nil, ctx)[1] == "--config")
	vim.fn.writefile({ "*.tsx" }, root .. "/.prettierignore")
	assert(web.prettier.cwd(nil, ctx) == vim.uv.fs_realpath(project))
	web.tailwind_root(buf, function()
		error("Tailwind enabled for plain TypeScript")
	end)
	vim.fn.writefile({ '{"devDependencies":{"tailwindcss":"4"}}' }, project .. "/package.json")
	local tailwind
	web.tailwind_root(buf, function(path)
		tailwind = path
	end)
	assert(tailwind == vim.uv.fs_realpath(project), "Tailwind workspace dependency missed")
	vim.fn.writefile({ "{}" }, project .. "/biome.jsonc")
	assert(web.formatter(buf) == "biome")
	vim.fn.writefile({ "export default {}" }, ui .. "/prettier.config.mts")
	assert(web.formatter(buf) == "prettier")
	vim.bo[buf].filetype = "yaml"
	assert(web.formatter(buf) == "prettier" and #web.prettier.prepend_args(nil, { buf = buf }) == 0)
	vim.api.nvim_buf_delete(buf, { force = true })
end)
check("formatting requires explicit settings inside this worktree", function()
	vim.opt.runtimepath:prepend(repo .. "/nvim")
	local opts = dofile(repo .. "/nvim/lua/plugins/formatting.lua")[1].opts
	local root = vim.fn.tempname()
	local project = root .. "/nested"
	vim.fn.mkdir(project .. "/module", "p")
	vim.fn.writefile({ "gitdir: ../other" }, project .. "/.git")
	vim.fn.writefile({ "[tool.ruff.format]" }, root .. "/pyproject.toml")
	vim.fn.writefile({ "BasedOnStyle: LLVM" }, root .. "/.clang-format")
	vim.fn.writefile({ "[*]", "indent_size = 2" }, project .. "/.editorconfig")
	vim.fn.writefile({ "go 1.24" }, project .. "/go.work")
	vim.fn.writefile({ "module demo" }, project .. "/module/go.mod")
	vim.fn.writefile({ "plugins { java }", "// googleJavaFormat()" }, project .. "/build.gradle.kts")
	local buf = vim.api.nvim_create_buf(true, false)
	vim.api.nvim_buf_set_name(buf, project .. "/module/sample")
	local function on_save(ft)
		vim.bo[buf].filetype = ft
		return opts.format_on_save(buf)
	end
	for _, ft in ipairs({ "python", "cpp", "go", "java", "kotlin", "sh", "zsh", "terraform", "scala" }) do
		assert(not on_save(ft), "Unexpected formatting for " .. ft)
	end
	vim.fn.writefile({ "[tool.ruff.format]" }, project .. "/pyproject.toml")
	assert(on_save("python").lsp_format == "never")
	vim.fn.writefile({ "[tool.ruff.lint]", 'select = ["F"]' }, project .. "/module/pyproject.toml")
	assert(not on_save("python"), "Ruff lint-only subproject inherited parent format")
	vim.fn.writefile({ "[format]" }, project .. "/module/ruff.toml")
	assert(on_save("python"))
	vim.fn.writefile({ "[lint]" }, project .. "/module/.ruff.toml")
	assert(not on_save("python"), "Ignored .ruff.toml precedence")
	vim.fn.writefile({ "spotless { java { googleJavaFormat() } }" }, project .. "/build.gradle.kts")
	assert(on_save("java"))
	vim.fn.writefile({ "spotless { java { googleJavaFormat().aosp() } }" }, project .. "/build.gradle.kts")
	assert(not on_save("java"), "AOSP is a different style")
	vim.fn.writefile({ 'println("googleJavaFormat()")' }, project .. "/build.gradle.kts")
	assert(not on_save("java"), "A Gradle string triggered formatting")
	vim.fn.writefile({ "<project><!-- <java><googleJavaFormat/></java> --></project>" }, project .. "/module/pom.xml")
	assert(not on_save("java"), "Commented-out declaration enabled Java formatting")
	vim.fn.writefile(
		{ "<properties><googleJavaFormat>true</googleJavaFormat></properties>" },
		project .. "/module/pom.xml"
	)
	assert(not on_save("java"), "Maven property enabled Java formatting")
	local java = opts.formatters_by_ft.java
	local prefs = project .. "/module/.settings"
	vim.fn.mkdir(prefs, "p")
	vim.fn.writefile({ "org.eclipse.jdt.core.compiler.source=17" }, prefs .. "/org.eclipse.jdt.core.prefs")
	assert(java(buf)[1] == "google-java-format")
	vim.fn.writefile({ "org.eclipse.jdt.core.formatter.tabulation.size=4" }, prefs .. "/org.eclipse.jdt.core.prefs")
	assert(#java(buf) == 0 and not on_save("java"), "Project JDT formatting lost")
	vim.api.nvim_buf_delete(buf, { force = true })
end)
check("failed parser batch cannot report a successful bootstrap", function()
	local old = package.loaded["nvim-treesitter"]
	local fail = function()
		return {
			wait = function()
				return false
			end,
		}
	end
	package.loaded["nvim-treesitter"] = { setup = function() end, install = fail, update = fail }
	dofile(repo .. "/nvim/lua/plugins/treesitter.lua")[1].config()
	assert(not pcall(vim.cmd, "TSInstallConfigured"))
	assert(not pcall(vim.cmd, "TSUpdateConfigured"))
	package.loaded["nvim-treesitter"] = old
end)
print(count .. " tooling checks passed")
