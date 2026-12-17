-- Project formatting is opt-in. Personal preferences only apply to explicit
-- formatting of JS/TS without a project style.
local M = {}

local scripts = { javascript = true, javascriptreact = true, typescript = true, typescriptreact = true }
local biome_types = { css = true, html = true, json = true, jsonc = true }
local prettier_types = { scss = true, yaml = true, markdown = true }
local prettier_files = {
	".prettierrc",
	".prettierrc.json",
	".prettierrc.json5",
	".prettierrc.toml",
	".prettierrc.yml",
	".prettierrc.yaml",
}
for _, ext in ipairs({ "js", "cjs", "mjs", "ts", "cts", "mts" }) do
	table.insert(prettier_files, ".prettierrc." .. ext)
	table.insert(prettier_files, "prettier.config." .. ext)
end

local function package_at(dir)
	local path = dir .. "/package.json"
	if vim.fn.filereadable(path) == 1 then
		local ok, pkg = pcall(vim.json.decode, table.concat(vim.fn.readfile(path), "\n"))
		if ok and type(pkg) == "table" then
			return pkg
		end
	end
	return {}
end

local function has_file(dir, names)
	for _, name in ipairs(names) do
		if vim.uv.fs_stat(dir .. "/" .. name) then
			return true
		end
	end
end

-- Use the bundled Biome linter on save when the project has no lint setup.
-- An ESLint or Biome project owns its own diagnostics, even during startup.
function M.fallback_lint(bufnr)
	if not scripts[vim.bo[bufnr].filetype] then
		return false
	end
	for _, client in ipairs(vim.lsp.get_clients({ bufnr = bufnr, _uninitialized = true })) do
		if client.name == "eslint" or client.name == "biome" then
			return false
		end
	end
	return not vim.fs.root(
		bufnr,
		{ "biome.json", "biome.jsonc", "deno.json", "deno.jsonc", "oxlint.json", ".oxlintrc.json" }
	)
end

-- Never let a user-wide config opt an unversioned project into reformatting.
local function project_dirs(bufnr)
	local file = vim.api.nvim_buf_get_name(bufnr)
	local home = vim.uv.os_homedir()
	local dir = vim.fs.dirname(file)
	return function()
		if not dir or dir == home then
			return
		end
		local current = dir
		local parent = vim.fs.dirname(current)
		if parent == current or vim.uv.fs_stat(current .. "/.git") then
			dir = nil
		else
			dir = parent
		end
		return current
	end
end

-- Find the closest explicit policy, including a workspace setting above
-- a subpackage with its own package.json. Stop at the worktree boundary.
function M.formatter(bufnr)
	local ft = vim.bo[bufnr].filetype
	local biome = scripts[ft] or biome_types[ft]
	if not biome and not prettier_types[ft] then
		return nil
	end
	for dir in project_dirs(bufnr) do
		if biome and has_file(dir, { "biome.json", "biome.jsonc" }) then
			return "biome", dir
		end
		if has_file(dir, prettier_files) or package_at(dir).prettier ~= nil then
			return "prettier", dir
		end
	end
end

function M.formatters(bufnr)
	return { M.formatter(bufnr) or "prettier" }
end

-- Conform already resolves the project's node_modules binary and supplies
-- the input filename for parser selection, overrides and ignore handling.
M.prettier = {
	prepend_args = function(_, ctx)
		if M.formatter(ctx.buf) then
			return {}
		end
		-- Limit config discovery without disabling per-file EditorConfig settings.
		return { "--config", vim.fn.stdpath("config") .. "/prettier-defaults.json" }
	end,
	cwd = function(_, ctx)
		local _, root = M.formatter(ctx.buf)
		for dir in project_dirs(ctx.buf) do
			if has_file(dir, { ".prettierignore" }) then
				return dir
			end
		end
		return root or vim.fs.root(ctx.buf, ".git") or ctx.dirname
	end,
}

-- A .git directory alone should not launch Tailwind in every web project.
function M.tailwind_root(bufnr, on_dir)
	for dir in project_dirs(bufnr) do
		local pkg = package_at(dir)
		if
			(pkg.dependencies or {}).tailwindcss
			or (pkg.devDependencies or {}).tailwindcss
			or has_file(
				dir,
				{ "tailwind.config.js", "tailwind.config.cjs", "tailwind.config.mjs", "tailwind.config.ts" }
			)
		then
			on_dir(dir)
			return
		end
	end
end

return M
