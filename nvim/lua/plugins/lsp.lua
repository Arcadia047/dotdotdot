local java = require("config.java")
local toolchain = require("config.toolchain")

local servers = {
	lua_ls = {},
	pyright = {
		settings = {
			python = {
				analysis = {
					autoImportCompletions = true,
					diagnosticMode = "openFilesOnly",
					typeCheckingMode = "standard",
				},
			},
		},
	},
	ruff = {
		init_options = {
			settings = {
				logLevel = "error",
				configurationPreference = "filesystemFirst",
				-- Ruff defaults plus import order and Bugbear. A project
				-- select list replaces this list instead of merging with it.
				lint = { select = { "E4", "E7", "E9", "F", "I", "B" } },
			},
		},
		on_attach = function(client)
			-- Pyright supplies richer documentation; Ruff remains the fast linter/fixer.
			client.server_capabilities.hoverProvider = false
		end,
	},
	gopls = {
		filetypes = { "go", "gomod", "gowork", "gosum" },
		settings = {
			gopls = {
				completeUnimported = true,
				-- Leave staticcheck unset for gopls's default set of analyzers.
				usePlaceholders = false,
				hints = {
					assignVariableTypes = true,
					compositeLiteralFields = true,
					compositeLiteralTypes = true,
					constantValues = true,
					functionTypeParameters = true,
					parameterNames = true,
					rangeVariableTypes = true,
				},
			},
		},
	},
	vtsls = {
		settings = {
			complete_function_calls = false,
			vtsls = {
				autoUseWorkspaceTsdk = true,
				experimental = { completion = { enableServerSideFuzzyMatch = true } },
			},
			typescript = {
				updateImportsOnFileMove = { enabled = "always" },
				suggest = { completeFunctionCalls = false },
				inlayHints = {
					enumMemberValues = { enabled = true },
					functionLikeReturnTypes = { enabled = true },
					parameterNames = { enabled = "literals" },
					parameterTypes = { enabled = true },
					propertyDeclarationTypes = { enabled = true },
					variableTypes = { enabled = false },
				},
			},
			javascript = {
				updateImportsOnFileMove = { enabled = "always" },
				suggest = { completeFunctionCalls = false },
			},
		},
	},
	biome = {},
	-- Use the project's lint rules and explicit fixes. Conform alone formats
	-- on save, even when the ESLint server attaches after the first write.
	eslint = { settings = { format = false } },
	html = {},
	cssls = {},
	tailwindcss = {
		root_dir = require("config.web").tailwind_root,
		filetypes = { "html", "css", "scss", "javascript", "javascriptreact", "typescript", "typescriptreact" },
	},
	emmet_language_server = {
		filetypes = { "html", "css", "scss", "javascriptreact", "typescriptreact" },
	},
	bashls = { settings = { bashIde = { shellcheckPath = toolchain.shellcheck() } } },
	-- Keep code lookup independent of user and worktree database credentials.
	sqls = {
		cmd = { "sqls", "--config", "/dev/null" },
		filetypes = { "sql" },
		root_markers = { ".sqlfluff", ".git" },
		handlers = {
			["window/showMessage"] = function(err, result, ctx, config)
				if not err and result and result.type == 3 and result.message == "no database connection" then
					return
				end
				return vim.lsp.handlers["window/showMessage"](err, result, ctx, config)
			end,
		},
		on_attach = function(client)
			client.server_capabilities.documentFormattingProvider = false
			client.server_capabilities.documentRangeFormattingProvider = false
		end,
	},
	jsonls = {},
	yamlls = {
		filetypes = { "yaml" },
		settings = { yaml = { validate = true, completion = true, hover = true } },
	},
	taplo = {},
	marksman = { filetypes = { "markdown" } },
	terraformls = {},
	kotlin_lsp = {},
	clangd = {
		filetypes = { "c", "cpp", "objc", "objcpp", "cuda", "proto" },
		cmd = {
			"clangd",
			"--background-index",
			"--clang-tidy",
			"--header-insertion=iwyu",
			"--completion-style=detailed",
			"--function-arg-placeholders=false",
		},
		init_options = { clangdFileStatus = true },
	},
}

-- Reuse an existing Metals launcher for Scala projects without downloading it.
local scala_markers = { "build.sbt", "build.sc", ".scala-build" }
local metals = vim.fn.exepath("metals")
if metals == "" then
	metals = vim.fn.stdpath("cache") .. "/nvim-metals/metals"
end
if vim.fn.executable(metals) == 1 then
	servers.metals = {
		cmd = { metals },
		filetypes = { "scala", "sbt", "java" },
		root_dir = function(buf, on_dir)
			local root = vim.fs.root(buf, scala_markers)
			if root or vim.bo[buf].filetype == "scala" then
				on_dir(root or vim.fs.dirname(vim.api.nvim_buf_get_name(buf)))
			end
		end,
	}
end

local function apply_code_action(kind)
	vim.lsp.buf.code_action({
		apply = true,
		context = { only = { kind } },
	})
end

local function lsp_attach(args)
	local client = vim.lsp.get_client_by_id(args.data.client_id)
	local function map(mode, lhs, rhs, desc)
		vim.keymap.set(mode, lhs, rhs, { buffer = args.buf, desc = desc })
	end

	map("n", "gd", vim.lsp.buf.definition, "Goto Definition")
	map("n", "gD", vim.lsp.buf.declaration, "Goto Declaration")
	map("n", "K", vim.lsp.buf.hover, "Hover Documentation")
	map("n", "gK", vim.lsp.buf.signature_help, "Signature Help")
	map("n", "<leader>cr", vim.lsp.buf.rename, "Rename Symbol")
	map("n", "<leader>cA", function()
		apply_code_action("source.fixAll")
	end, "Apply Safe Fixes")
	map("n", "<leader>co", function()
		apply_code_action("source.organizeImports")
	end, "Organize Imports")
	map("n", "gr", function()
		require("fzf-lua").lsp_references({ includeDeclaration = false })
	end, "Goto References")
	map("n", "gI", "<cmd>FzfLua lsp_implementations<cr>", "Goto Implementation")
	map("n", "gy", "<cmd>FzfLua lsp_typedefs<cr>", "Goto Type Definition")
	map("n", "<leader>cs", "<cmd>FzfLua lsp_document_symbols<cr>", "Document Symbols")
	map("n", "<leader>cS", "<cmd>FzfLua lsp_live_workspace_symbols<cr>", "Workspace Symbols")
	map("n", "<leader>cl", vim.lsp.codelens.run, "Run Code Lens")

	if client and client.name == "clangd" then
		map("n", "<leader>cH", "<cmd>LspClangdSwitchSourceHeader<cr>", "Switch Source/Header")
	end

	if vim.lsp.inlay_hint and client and client:supports_method("textDocument/inlayHint") then
		map("n", "<leader>uh", function()
			local enabled = vim.lsp.inlay_hint.is_enabled({ bufnr = args.buf })
			vim.lsp.inlay_hint.enable(not enabled, { bufnr = args.buf })
		end, "Toggle Inlay Hints")
	end
end

return {
	{
		"mason-org/mason.nvim",
		lazy = false,
		opts = { ui = { border = "rounded" } },
	},
	{
		"WhoIsSethDaniel/mason-tool-installer.nvim",
		cmd = {
			"MasonToolsInstall",
			"MasonToolsInstallSync",
			"MasonToolsUpdate",
			"MasonToolsUpdateSync",
			"MasonToolsClean",
		},
		dependencies = { "mason-org/mason.nvim" },
		opts = {
			ensure_installed = toolchain.install_specs(),
			auto_update = false,
			run_on_start = false,
			integrations = { ["mason-lspconfig"] = false, ["mason-null-ls"] = false, ["mason-nvim-dap"] = false },
		},
	},
	{
		"neovim/nvim-lspconfig",
		lazy = false,
		dependencies = { "saghen/blink.cmp", "b0o/schemastore.nvim" },
		config = function()
			local severity = vim.diagnostic.severity
			vim.diagnostic.config({
				severity_sort = true,
				underline = true,
				virtual_text = {
					severity = { min = severity.WARN },
					source = "if_many",
					spacing = 2,
				},
				virtual_lines = {
					current_line = true,
					severity = { min = severity.ERROR },
				},
				signs = {
					text = {
						[severity.ERROR] = "E",
						[severity.WARN] = "W",
						[severity.INFO] = "I",
						[severity.HINT] = "H",
					},
				},
				update_in_insert = false,
				float = { border = "rounded", source = "if_many" },
				jump = {
					on_jump = function(diagnostic, buf)
						if diagnostic then
							vim.diagnostic.open_float({ bufnr = buf, scope = "cursor", focus = false })
						end
					end,
				},
			})

			local schemastore = require("schemastore")
			servers.jsonls.settings = {
				json = { schemas = schemastore.json.schemas(), validate = { enable = true } },
			}
			servers.yamlls.settings.yaml.schemaStore = { enable = false, url = "" }
			servers.yamlls.settings.yaml.schemas = schemastore.yaml.schemas()

			vim.lsp.config("*", { capabilities = require("blink.cmp").get_lsp_capabilities() })
			for name, config in pairs(servers) do
				vim.lsp.config(name, config)
			end

			require("config.tools").setup(servers)

			vim.api.nvim_create_autocmd("LspAttach", {
				group = vim.api.nvim_create_augroup("UserLspConfig", { clear = true }),
				callback = lsp_attach,
			})
		end,
	},
	{
		"mfussenegger/nvim-jdtls",
		ft = { "java" },
		dependencies = { "saghen/blink.cmp" },
		config = function()
			local group = vim.api.nvim_create_augroup("UserJdtls", { clear = true })
			local start
			start = function(args)
				if servers.metals and vim.fs.root(args.buf, scala_markers) then
					return
				end

				local root = vim.fs.root(args.buf, {
					"mvnw",
					"gradlew",
					"pom.xml",
					"build.gradle",
					"build.gradle.kts",
					"settings.gradle",
					"settings.gradle.kts",
					".git",
				})
				if not root then
					root = vim.fs.dirname(vim.api.nvim_buf_get_name(args.buf))
				end
				if not root or root == "" then
					return
				end

				local launcher = toolchain.jdtls()
				if vim.fn.executable(launcher) == 0 then
					-- Existing machines may still have the previous Mason launcher.
					launcher = vim.fn.exepath("jdtls")
				end
				if launcher == "" then
					vim.notify("Missing jdtls. Run ./bootstrap.sh --install.", vim.log.levels.ERROR)
					return
				end
				local config = {
					cmd = {
						launcher,
						"-data",
						vim.fn.stdpath("cache") .. "/jdtls-workspaces/" .. vim.fn.sha256(root):sub(1, 16),
					},
					cmd_env = { JAVA_HOME = java.launcher().path },
					root_dir = root,
					capabilities = require("blink.cmp").get_lsp_capabilities(),
					settings = {
						java = {
							configuration = { runtimes = java.runtimes() },
							completion = {
								favoriteStaticMembers = {
									"org.junit.jupiter.api.Assertions.*",
									"org.mockito.Mockito.*",
								},
							},
							format = { enabled = true },
							inlayHints = { parameterNames = { enabled = "literals" } },
						},
					},
				}

				require("jdtls").start_or_attach(config)
				local function map(mode, lhs, rhs, desc)
					vim.keymap.set(mode, lhs, rhs, { buffer = args.buf, desc = desc })
				end
				map("n", "<leader>cjo", function()
					require("jdtls").organize_imports()
				end, "Java Organize Imports")
				map("n", "<leader>cjv", function()
					require("jdtls").extract_variable()
				end, "Java Extract Variable")
				map("x", "<leader>cjv", function()
					require("jdtls").extract_variable(true)
				end, "Java Extract Variable")
				map("x", "<leader>cjm", function()
					require("jdtls").extract_method(true)
				end, "Java Extract Method")
			end

			vim.api.nvim_create_autocmd("FileType", {
				group = group,
				pattern = "java",
				callback = start,
			})
			vim.api.nvim_create_autocmd("User", {
				group = "UserJdtls",
				pattern = "LanguageToolsRetry",
				callback = function()
					if vim.bo.filetype == "java" then
						start({ buf = vim.api.nvim_get_current_buf() })
					end
				end,
			})
			if vim.bo.filetype == "java" then
				start({ buf = vim.api.nvim_get_current_buf() })
			end
		end,
	},
}
