-- Bootstrap provisions the default tools. Opening a file only starts available servers.
-- Project configuration still decides which formatter/linter is allowed to run.
local M = {}
local servers = {}
local jobs = {}
local registry = require("mason-registry")
local registry_waiters
local extra = {
	python = { "ruff" },
	javascript = { "prettier", "biome" },
	javascriptreact = { "prettier", "biome" },
	typescript = { "prettier", "biome" },
	typescriptreact = { "prettier", "biome" },
	json = { "prettier" },
	jsonc = { "prettier" },
	html = { "prettier" },
	css = { "prettier" },
	scss = { "prettier" },
	yaml = { "prettier", "yamllint" },
	markdown = { "prettier", "markdownlint-cli2" },
	lua = { "stylua" },
	sh = { "shfmt" },
	bash = { "shfmt" },
	zsh = { "shfmt" },
	c = { "clang-format" },
	cpp = { "clang-format" },
	objc = { "clang-format" },
	objcpp = { "clang-format" },
	cuda = { "clang-format" },
	java = { "checkstyle", "google-java-format" },
	kotlin = { "ktlint", "detekt" },
	sql = { "sqlfluff" },
	toml = { "taplo" },
	terraform = { "tflint" },
	["terraform-vars"] = { "tflint" },
}

local function notify(message, level)
	vim.schedule(function()
		vim.notify(message, level or vim.log.levels.INFO, { title = "Language tools" })
	end)
end

local function refresh(callback)
	if registry_waiters then
		table.insert(registry_waiters, callback)
		return
	end
	registry_waiters = { callback }
	registry.refresh(function()
		vim.schedule(function()
			local callbacks = registry_waiters
			registry_waiters = nil
			-- An offline refresh can still leave a usable cached registry.
			for _, fn in ipairs(callbacks) do
				fn()
			end
		end)
	end)
end

function M.install(names, callback)
	callback = callback or function() end
	if #names == 0 then
		callback(true)
		return
	end
	local remaining, success = #names, true
	local function complete(ok)
		success = success and ok
		remaining = remaining - 1
		if remaining == 0 then
			callback(success)
		end
	end
	for _, name in ipairs(names) do
		if registry.is_installed(name) then
			complete(true)
		elseif jobs[name] and jobs[name].failed then
			complete(false)
		elseif jobs[name] then
			table.insert(jobs[name].callbacks, complete)
		else
			jobs[name] = { callbacks = { complete } }
			refresh(function()
				local function finish(ok)
					local job = jobs[name]
					if not job or job.failed then
						return
					end
					if ok then
						jobs[name] = nil
					else
						jobs[name] = { failed = true }
					end
					if not ok then
						notify(
							"Could not install " .. name .. ". See :MasonLog; :ToolingInstall retries.",
							vim.log.levels.ERROR
						)
					end
					for _, fn in ipairs(job.callbacks) do
						fn(ok)
					end
				end
				local ok, pkg = pcall(registry.get_package, name)
				if not ok then
					finish(false)
					return
				end
				if pkg:is_installed() then
					finish(true)
					return
				end
				local on_success, on_failure
				local function done(installed)
					pkg:off("install:success", on_success)
					pkg:off("install:failed", on_failure)
					vim.schedule(function()
						finish(installed)
					end)
				end
				on_success = function()
					done(true)
				end
				on_failure = function()
					done(false)
				end
				pkg:on("install:success", on_success)
				pkg:on("install:failed", on_failure)
				if not pkg:is_installing() then
					notify("Installing " .. name .. "…")
					local started = pcall(pkg.install, pkg)
					if not started then
						done(false)
					end
				end
			end)
		end
	end
end

-- Mason publishes the Neovim server name in each package spec. Build the
-- lookup once per registry revision, including optional language servers.
local server_packages
registry:on("update:success", function()
	server_packages = nil
end)

local function lsp_packages()
	if not server_packages then
		server_packages = {}
		for _, spec in ipairs(registry.get_all_package_specs()) do
			local name = vim.tbl_get(spec, "neovim", "lspconfig")
			if name then
				server_packages[name] = spec.name
			end
		end
	end
	return server_packages
end

local function server_ready(name, bufnr, mapping)
	local cmd = vim.lsp.config[name].cmd
	if type(cmd) == "table" then
		return vim.fn.executable(cmd[1]) == 1
	end
	if type(cmd) ~= "function" then
		return false
	end
	-- Native launchers choose a project-local binary at startup. Mason's package
	-- metadata supplies executable names without duplicating upstream commands.
	local package_name = mapping[name]
	if not package_name or registry.is_installed(package_name) then
		return true
	end
	local ok, pkg = pcall(registry.get_package, package_name)
	if not ok then
		return false
	end
	for binary in pairs((pkg.spec or {}).bin or {}) do
		if vim.fn.executable(binary) == 1 then
			return true
		end
		local file = vim.api.nvim_buf_get_name(bufnr)
		local directory = file ~= "" and vim.fs.dirname(file) or vim.fn.getcwd()
		for parent in vim.fs.parents(directory .. "/_") do
			if vim.fn.executable(parent .. "/node_modules/.bin/" .. binary) == 1 then
				return true
			end
		end
	end
	return false
end

function M.requirements(bufnr)
	local ft = vim.bo[bufnr].filetype
	local packages, names = {}, {}
	local mapping = lsp_packages()
	for name in pairs(servers) do
		local config = vim.lsp.config[name]
		if
			config
			and vim.tbl_contains(config.filetypes or {}, ft)
			and (name ~= "biome" or vim.fs.root(bufnr, { "biome.json", "biome.jsonc" }))
		then
			table.insert(names, name)
			if not server_ready(name, bufnr, mapping) and mapping[name] then
				packages[mapping[name]] = true
			end
		end
	end
	for _, name in ipairs(extra[ft] or {}) do
		-- Tools already provided by the machine or project need no second copy.
		if vim.fn.executable(name) == 0 and not registry.is_installed(name) then
			packages[name] = true
		end
	end
	local result = vim.tbl_keys(packages)
	table.sort(result)
	return result, names
end

function M.ensure(bufnr, install)
	if not vim.api.nvim_buf_is_valid(bufnr) or vim.bo[bufnr].buftype ~= "" or vim.bo[bufnr].filetype == "" then
		return
	end
	local ft = vim.bo[bufnr].filetype
	local supported = extra[ft] ~= nil
	for name in pairs(servers) do
		if vim.tbl_contains(vim.lsp.config[name].filetypes or {}, ft) then
			supported = true
			break
		end
	end
	if not supported then
		return
	end
	local function ensure()
		if not vim.api.nvim_buf_is_valid(bufnr) then
			return
		end
		local packages, names = M.requirements(bufnr)
		local mapping = lsp_packages()
		-- Enable each available server independently of unrelated tool failures.
		local function enable_ready()
			for _, name in ipairs(names) do
				if server_ready(name, bufnr, mapping) and not vim.lsp.is_enabled(name) then
					vim.lsp.enable(name)
				end
			end
		end
		enable_ready()
		if install then
			for _, package in ipairs(packages) do
				M.install({ package }, enable_ready)
			end
		end
	end
	if install and #registry.get_all_package_names() == 0 then
		refresh(ensure)
	else
		ensure()
	end
end

function M.setup(configured_servers)
	servers = configured_servers
	vim.api.nvim_create_autocmd({ "FileType", "BufEnter" }, {
		group = vim.api.nvim_create_augroup("UserLanguageTools", { clear = true }),
		callback = function(args)
			vim.schedule(function()
				M.ensure(args.buf)
			end)
		end,
	})
	vim.api.nvim_create_user_command("ToolingInstall", function()
		for name, job in pairs(jobs) do
			if job.failed then
				jobs[name] = nil
			end
		end
		M.ensure(vim.api.nvim_get_current_buf(), true)
		vim.api.nvim_exec_autocmds("User", { pattern = "LanguageToolsRetry" })
	end, { desc = "Install/retry language tools for the current filetype" })
	vim.api.nvim_create_user_command("ToolingInfo", function()
		local packages, names = M.requirements(0)
		if vim.bo.filetype == "java" then
			table.insert(names, "jdtls")
			if vim.fn.executable(require("config.toolchain").jdtls()) == 0 then
				table.insert(packages, "Homebrew jdtls")
			end
		elseif vim.bo.filetype == "sh" or vim.bo.filetype == "bash" then
			if vim.fn.executable(require("config.toolchain").shellcheck()) == 0 then
				table.insert(packages, "Homebrew ShellCheck")
			end
		end
		table.sort(names)
		local clients = vim.tbl_map(function(c)
			return c.name
		end, vim.lsp.get_clients({ bufnr = 0 }))
		vim.notify(table.concat({
			"Filetype: " .. vim.bo.filetype,
			"Configured LSP: " .. table.concat(names, ", "),
			"Attached LSP: " .. table.concat(clients, ", "),
			"Missing tools: " .. table.concat(packages, ", "),
			"Use :MasonLog, :LspInfo, or :ConformInfo for details.",
		}, "\n"))
	end, { desc = "Show language tooling for this buffer" })
	for _, bufnr in ipairs(vim.api.nvim_list_bufs()) do
		if vim.api.nvim_buf_is_loaded(bufnr) then
			vim.schedule(function()
				M.ensure(bufnr)
			end)
		end
	end
end

return M
