local web = require("config.web")

-- A parent checkout (or a home-directory config) cannot opt this worktree in.
local function find_up(bufnr, names, accept)
	for dir in vim.fs.parents(vim.api.nvim_buf_get_name(bufnr)) do
		if dir == vim.uv.os_homedir() then
			break
		end
		for _, name in ipairs(names) do
			local path = dir .. "/" .. name
			if vim.fn.filereadable(path) == 1 and (not accept or accept(path)) then
				return path
			end
		end
		if vim.uv.fs_stat(dir .. "/.git") then
			break
		end
	end
	return nil
end

local function sql_config(bufnr)
	local config = find_up(bufnr, { ".sqlfluff" })
	if config then
		return config
	end
	for _, name in ipairs({ "pyproject.toml", "setup.cfg", "tox.ini", "pep8.ini" }) do
		local path = find_up(bufnr, { name })
		if path then
			for _, line in ipairs(vim.fn.readfile(path)) do
				if line:match("^%s*%[tool%.sqlfluff[%].]") or line:match("^%s*%[sqlfluff[%]:]") then
					return path
				end
			end
		end
	end
end

local function sql_args(bufnr, action)
	local args = { action }
	if action == "lint" then
		table.insert(args, "--format=json")
	end
	if not sql_config(bufnr) then
		vim.list_extend(args, { "--dialect", "ansi" })
	end
	return vim.list_extend(args, { "--stdin-filename", vim.api.nvim_buf_get_name(bufnr), "-" })
end

-- A bare macOS /usr/bin/java can be a stub. Only the tool process needs
-- this JDK. The project runtime and the user's terminal stay unchanged.
local function jvm_env()
	local home = require("config.java").launcher().path
	return { JAVA_HOME = home, PATH = home .. "/bin:" .. vim.env.PATH }
end

local function ruff_format_enabled(bufnr)
	-- A nested lint-only Ruff config supersedes the workspace config.
	local enabled = false
	find_up(bufnr, { ".ruff.toml", "ruff.toml", "pyproject.toml" }, function(path)
		local project = vim.fs.basename(path) == "pyproject.toml"
		local configured = not project
		for _, line in ipairs(vim.fn.readfile(path)) do
			local section = line:match("^%s*%[([^%]]+)%]")
			if section == (project and "tool.ruff.format" or "format") then
				enabled = true
				return true
			end
			if section == "tool.ruff" or (section and section:match("^tool%.ruff%.")) then
				configured = true
			end
		end
		return configured
	end)
	return enabled
end

-- Recognize explicit Google Java Format steps. A version property, dependency
-- or commented-out example is insufficient to authorize a save-time rewrite.
local function java_style(bufnr)
	local build = find_up(bufnr, { "pom.xml", "build.gradle", "build.gradle.kts" })
	if build then
		local text = table.concat(vim.fn.readfile(build), "\n")
		if vim.fs.basename(build) == "pom.xml" then
			text = text:gsub("<!%-%-.-%-%->", "")
			for java in text:gmatch("<java%s*>(.-)</java%s*>") do
				if java:match("<googleJavaFormat%s*/?>") and not java:match("<style>%s*AOSP%s*</style>") then
					return "google"
				end
			end
		else
			text = text:gsub("/%*.-%*/", ""):gsub("//[^\n]*", "")
			local spotless = text:match("%f[%w]spotless%s*%b{}") or ""
			local java = spotless:match("%f[%w]java%s*%b{}") or ""
			if java:match("[{%s;]googleJavaFormat%s*%(") and not java:match("%.aosp%s*%(") then
				return "google"
			end
		end
		if text:match("spotless") or text:match("spring%-javaformat") or text:match("formatter%-maven%-plugin") then
			return "jdt"
		end
	end
	local ec = vim.b[bufnr].editorconfig or {}
	-- JDT can create this file just to record compiler settings.
	local prefs = find_up(bufnr, { ".settings/org.eclipse.jdt.core.prefs" })
	if ec.indent_style or ec.indent_size then
		return "jdt"
	end
	if prefs then
		for _, setting in ipairs(vim.fn.readfile(prefs)) do
			if
				setting:match("^org%.eclipse%.jdt%.core%.formatter%.")
				or setting:match("^org%.eclipse%.jdt%.core%.javaFormatter=")
			then
				return "jdt"
			end
		end
	end
end

local function java_formatters(bufnr)
	-- Let JDT handle project indentation and Eclipse preferences. On a
	-- plain project Google style is available only through explicit format.
	if java_style(bufnr) == "jdt" then
		return {}
	end
	return { "google-java-format" }
end

local function detekt_config(bufnr)
	local root =
		vim.fs.root(bufnr, { "settings.gradle", "settings.gradle.kts", "build.gradle", "build.gradle.kts", "pom.xml" })
	if not root then
		return nil, nil
	end
	for _, relative in ipairs({ "detekt.yml", "detekt.yaml", "config/detekt/detekt.yml", "config/detekt/detekt.yaml" }) do
		local path = root .. "/" .. relative
		if vim.fn.filereadable(path) == 1 then
			return path, root
		end
	end
	return nil, root
end

local function autoformat_allowed(bufnr)
	local ft = vim.bo[bufnr].filetype
	if web.formatter(bufnr) then
		return true
	elseif vim.tbl_contains({ "c", "cpp", "objc", "objcpp", "cuda" }, ft) then
		return find_up(bufnr, { ".clang-format", "_clang-format" }) ~= nil
	elseif ft == "lua" then
		return find_up(bufnr, { ".stylua.toml", "stylua.toml" }) ~= nil
	elseif ft == "sql" then
		return sql_config(bufnr) ~= nil
	elseif ft == "python" then
		return ruff_format_enabled(bufnr)
	elseif ft == "java" then
		return java_style(bufnr) == "google"
	elseif ft == "scala" or ft == "sbt" then
		return find_up(bufnr, { ".scalafmt.conf" }) ~= nil
	elseif ft == "toml" then
		return find_up(bufnr, { ".taplo.toml", "taplo.toml" }) ~= nil
	end
	return false
end

return {
	{
		"stevearc/conform.nvim",
		event = { "BufWritePre" },
		cmd = { "ConformInfo" },
		keys = {
			{
				"<leader>cf",
				function()
					require("conform").format({ async = true, lsp_format = "fallback" })
				end,
				desc = "Format Buffer",
			},
		},
		opts = {
			notify_on_error = true,
			formatters = {
				prettier = web.prettier,
				["google-java-format"] = {
					env = jvm_env,
					prepend_args = { "--skip-sorting-imports", "--skip-removing-unused-imports" },
				},
				["clang-format"] = {
					prepend_args = function(_, ctx)
						local ft = vim.bo[ctx.buf].filetype
						return (ft == "c" or ft == "cpp") and { "--fallback-style=Google" } or {}
					end,
				},
				-- Ktlint reads stdin. The virtual path lets it find the
				-- module's .editorconfig even when Neovim started at repo root.
				ktlint = { env = jvm_env, append_args = { "--stdin-path", "$FILENAME" } },
				zshfmt = { command = "shfmt", args = { "-ln", "zsh", "-filename", "$FILENAME" } },
				sqlfluff = {
					require_cwd = false,
					cwd = function(_, ctx)
						return ctx.dirname
					end,
					args = function(_, ctx)
						return sql_args(ctx.buf, "format")
					end,
				},
			},
			format_on_save = function(bufnr)
				if vim.bo[bufnr].buftype ~= "" or not autoformat_allowed(bufnr) then
					return
				end
				-- Never substitute an unrelated language server for a missing CLI.
				local ft = vim.bo[bufnr].filetype
				return { timeout_ms = 2000, lsp_format = (ft == "scala" or ft == "sbt") and "fallback" or "never" }
			end,
			formatters_by_ft = {
				python = { "ruff_format" },
				go = { "gofmt" },
				javascript = web.formatters,
				javascriptreact = web.formatters,
				typescript = web.formatters,
				typescriptreact = web.formatters,
				json = web.formatters,
				jsonc = web.formatters,
				html = web.formatters,
				css = web.formatters,
				scss = web.formatters,
				yaml = web.formatters,
				markdown = web.formatters,
				lua = { "stylua" },
				sh = { "shfmt" },
				bash = { "shfmt" },
				zsh = { "zshfmt" },
				c = { "clang-format" },
				cpp = { "clang-format" },
				cuda = { "clang-format" },
				objc = { "clang-format" },
				objcpp = { "clang-format" },
				java = java_formatters,
				kotlin = { "ktlint" },
				sql = { "sqlfluff" },
				toml = { "taplo" },
				terraform = { "terraform_fmt" },
				["terraform-vars"] = { "terraform_fmt" },
			},
		},
	},
	{
		"mfussenegger/nvim-lint",
		event = { "BufReadPost", "BufWritePost", "InsertLeave" },
		config = function()
			local lint = require("lint")
			-- Checkstyle emits file:/path on macOS. nvim-lint treats anything
			-- other than file:///path as relative and drops the diagnostic.
			local parse_sarif = require("lint.parser").for_sarif()
			lint.linters.checkstyle.parser = function(output, bufnr, cwd)
				local normalized = output:gsub('("uri"%s*:%s*"file:)/([^/])', "%1///%2")
				return parse_sarif(normalized, bufnr, cwd)
			end
			lint.linters_by_ft = {
				kotlin = { "ktlint" },
				sql = { "sqlfluff" },
				zsh = { "zsh" },
				java = { "checkstyle" },
				yaml = { "yamllint" },
				markdown = { "markdownlint-cli2" },
				terraform = { "tflint" },
				["terraform-vars"] = { "tflint" },
			}
			local function jvm_linter(name, root, args)
				lint.try_lint(name, {
					cwd = root,
					wrap_linter = function(linter)
						linter.env = vim.tbl_extend("force", vim.fn.environ(), jvm_env())
						linter.args = args or linter.args
						return linter
					end,
				})
			end
			vim.api.nvim_create_autocmd({ "BufWritePost", "InsertLeave" }, {
				group = vim.api.nvim_create_augroup("UserLanguageLint", { clear = true }),
				callback = function(args)
					local ft = vim.bo[args.buf].filetype
					if ft == "sql" then
						lint.try_lint("sqlfluff", {
							cwd = vim.fs.dirname(vim.api.nvim_buf_get_name(args.buf)),
							wrap_linter = function(linter)
								linter.args = sql_args(args.buf, "lint")
								return linter
							end,
						})
					elseif ft == "zsh" then
						lint.try_lint("zsh")
					elseif args.event ~= "BufWritePost" then
						return
					elseif web.fallback_lint(args.buf) then
						lint.try_lint("biomejs", { cwd = vim.fs.dirname(vim.api.nvim_buf_get_name(args.buf)) })
					elseif ft == "java" then
						local config = find_up(args.buf, { "checkstyle.xml" })
						local root = vim.fs.root(args.buf, { "pom.xml", "gradlew", ".git" })
						if
							not config
							and root
							and vim.fn.filereadable(root .. "/config/checkstyle/checkstyle.xml") == 1
						then
							config = root .. "/config/checkstyle/checkstyle.xml"
						end
						if config then
							jvm_linter("checkstyle", root or vim.fs.dirname(config), { "-f", "sarif", "-c", config })
						end
					elseif ft == "kotlin" then
						jvm_linter("ktlint", nil, {
							"--reporter=json",
							"--stdin",
							"--stdin-path",
							vim.api.nvim_buf_get_name(args.buf),
						})
						local config, root = detekt_config(args.buf)
						if config then
							jvm_linter("detekt", root, { "--config", config, "--base-path", root, "--input" })
						end
					elseif ft == "yaml" then
						local config = find_up(args.buf, { ".yamllint", ".yamllint.yml", ".yamllint.yaml" })
						if config then
							lint.try_lint("yamllint", { cwd = vim.fs.dirname(config) })
						end
					elseif ft == "markdown" then
						lint.try_lint(
							"markdownlint-cli2",
							{ cwd = vim.fs.dirname(vim.api.nvim_buf_get_name(args.buf)) }
						)
					elseif (ft == "terraform" or ft == "terraform-vars") and vim.fn.executable("tflint") == 1 then
						local cwd = vim.fs.root(args.buf, { ".tflint.hcl", ".terraform", ".git" })
							or vim.fs.dirname(vim.api.nvim_buf_get_name(args.buf))
						lint.try_lint("tflint", { cwd = cwd })
					end
				end,
			})
		end,
	},
}
