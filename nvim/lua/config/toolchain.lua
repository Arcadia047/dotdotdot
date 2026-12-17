-- Mason package -> executable. Keep bootstrap, :MasonToolsInstall and the
-- offline doctor on the same list. Homebrew supplies jdtls and ShellCheck.
local M = {}

local commands = {
	pyright = "pyright-langserver",
	ruff = "ruff",
	-- Go ships gofmt. gopls supplies the explicit organize-imports action.
	gopls = "gopls",
	checkstyle = "checkstyle",
	["google-java-format"] = "google-java-format",
	["kotlin-lsp"] = "intellij-server",
	ktlint = "ktlint",
	detekt = "detekt",
	clangd = "clangd",
	["clang-format"] = "clang-format",
	sqls = "sqls",
	sqlfluff = "sqlfluff",
	["bash-language-server"] = "bash-language-server",
	shfmt = "shfmt",
	vtsls = "vtsls",
	["eslint-lsp"] = "vscode-eslint-language-server",
	["html-lsp"] = "vscode-html-language-server",
	["css-lsp"] = "vscode-css-language-server",
	["emmet-language-server"] = "emmet-language-server",
	["tailwindcss-language-server"] = "tailwindcss-language-server",
	biome = "biome",
	["json-lsp"] = "vscode-json-language-server",
	["yaml-language-server"] = "yaml-language-server",
	yamllint = "yamllint",
	taplo = "taplo",
	marksman = "marksman",
	["markdownlint-cli2"] = "markdownlint-cli2",
	prettier = "prettier",
	-- Parser generation and this repo's own style checks.
	["tree-sitter-cli"] = "tree-sitter",
	stylua = "stylua",
}

function M.packages()
	local names = vim.tbl_keys(commands)
	table.sort(names)
	return names
end

function M.install_specs()
	local specs = M.packages()
	for i, name in ipairs(specs) do
		-- JetBrains preview builds can expire while the binary is still present.
		if name == "kotlin-lsp" then
			specs[i] = { name, auto_update = true }
		end
	end
	return specs
end

function M.install()
	-- nil honors per-package update flags. MasonToolsInstallSync passes false,
	-- which skips them. The second argument waits for the installation.
	require("mason-tool-installer").check_install(nil, true)
	local kotlin = require("mason-registry").get_package("kotlin-lsp")
	assert(kotlin:get_installed_version() == kotlin:get_latest_version(), "Kotlin LSP update failed. See :MasonLog")
end

function M.jdtls()
	return (vim.env.HOMEBREW_PREFIX or "/opt/homebrew") .. "/bin/jdtls"
end

function M.shellcheck()
	return (vim.env.HOMEBREW_PREFIX or "/opt/homebrew") .. "/bin/shellcheck"
end

function M.missing()
	local root = vim.fn.stdpath("data") .. "/mason"
	local missing = {}
	for _, name in ipairs(M.packages()) do
		local bin = root .. "/bin/" .. commands[name]
		local receipt = root .. "/packages/" .. name .. "/mason-receipt.json"
		if vim.fn.filereadable(receipt) == 0 or vim.fn.executable(bin) == 0 then
			table.insert(missing, name .. " (" .. commands[name] .. ")")
		end
	end
	if vim.fn.executable(M.jdtls()) == 0 then
		table.insert(missing, "Homebrew jdtls")
	end
	if vim.fn.executable(M.shellcheck()) == 0 then
		table.insert(missing, "Homebrew ShellCheck")
	end
	return missing
end

return M
