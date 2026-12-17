-- Runs after VimEnter. All projects and user state live under the test root.
local function write(file, content)
	vim.fn.mkdir(vim.fs.dirname(file), "p")
	vim.fn.writefile(vim.split(content, "\n"), file)
end

local function open(file, content)
	write(file, content)
	vim.cmd.edit({ args = { file }, bang = true })
	return vim.api.nvim_get_current_buf()
end

local function wait_for(predicate, description, timeout)
	assert(
		vim.wait(timeout or 15000, predicate, 70),
		description .. "\n" .. vim.api.nvim_exec2("messages", { output = true }).output
	)
end

local tools = require("config.toolchain")
assert(#tools.missing() == 0, vim.inspect(tools.missing()))
local registry = require("mason-registry")
local function inventory()
	local packages = registry.get_installed_package_names()
	table.sort(packages)
	return table.concat(packages, ",")
end
local initial = inventory()
local attempts = {}
require("config.tools").install = function(names)
	table.insert(attempts, table.concat(names, ","))
end
require("nvim-treesitter").install = function()
	table.insert(attempts, "parser")
end

local pom =
	'<project xmlns="http://maven.apache.org/POM/4.0.0"><modelVersion>4.0.0</modelVersion><groupId>com.example</groupId><artifactId>demo</artifactId><version>1</version></project>'
write("java/pom.xml", pom)
write("kt/pom.xml", pom)
write("go/go.mod", "module example.com/demo\n\ngo 1.24")
write("py/pyproject.toml", '[project]\nname = "demo"\nversion = "1"')
write("cuda/.clangd", "CompileFlags:\n  Add: [-nocudainc, -nocudalib]")
write("web/package.json", '{"name":"demo","devDependencies":{"prettier":"3.10.2"}}')
write("web/tsconfig.json", '{"compilerOptions":{"jsx":"preserve","strict":true}}')
local cases = {
	{ "py/main.py", "pyright,ruff", "answer=42\nprint(answer)", "answer = 42" },
	{ "go/main.go", "gopls", 'package main\nfunc main(){println("x")}', "func main() {" },
	{ "native/a.c", "clangd", "int add(){return 0;}", "int add() {" },
	{ "native/a.cpp", "clangd", "int sum(int a,int b){return a+b;}", "int a, int b" },
	{ "cuda/kernel.cu", "clangd", "int add(int a,int b){return a+b;}", "int add(int a, int b)" },
	{ "sh/app.sh", "bashls", "#!/bin/bash\nif true;then echo $1;fi", "; then" },
	{ "z/.zshrc", "", "if [[ -n $HOME ]];then echo ok;fi", "; then" },
	{ "web/a.js", "vtsls", 'const a={name:"sam"}', "const a = {name: 'sam'};" },
	{ "web/b.ts", "vtsls", 'const b:string="ok"', "const b: string = 'ok';" },
	{ "web/c.jsx", "vtsls,emmet_language_server", "const c=<div id='c'/>", 'const c = <div id="c" />;' },
	{ "web/d.tsx", "vtsls,emmet_language_server", "const D=()=> <span/>", "const D = () => <span />;" },
	{ "web/a.html", "html,emmet_language_server", "<div id='a'></div>", '<div id="a"></div>' },
	{ "web/a.css", "cssls", "a{color:red}", "color: red;" },
	{ "web/b.scss", "cssls", "$c:red;a{color:$c}", "$c: red;" },
	{ "config/a.json", "jsonls", '{"n":1}', ": 1" },
	{ "config/a.yaml", "yamlls", "n:  1", "n: 1" },
	{ "config/a.toml", "taplo", "k=1", "k = 1" },
	{ "doc/Hello.md", "marksman", "# Hello\n\n-   apple", "- apple" },
	{ "db/a.sql", "sqls", "select    1 as x", "select 1" },
	{ "kt/src/main/kotlin/Main.kt", "kotlin_lsp", 'fun main(){println("hello")}', "main() {" },
	{ "java/src/main/java/A.java", "jdtls", "public class A{int n=1;}", "class A {" },
}
for _, case in ipairs(cases) do
	local file, names, source, expected = unpack(case)
	local buf = open(file, source)
	for _, name in ipairs(vim.split(names, ",", { trimempty = true })) do
		local function client()
			return vim.lsp.get_clients({ bufnr = buf, name = name })[1]
		end
		wait_for(function()
			return client() and client().initialized
		end, "Missing LSP " .. name, 60000)
		if name == "gopls" then
			local settings = client().config.settings.gopls
			assert(settings.staticcheck == nil and not settings.gofumpt, "Unexpected full staticcheck or gofumpt")
			assert(require("conform").list_formatters(buf)[1].name == "gofmt")
		elseif name == "pyright" then
			local analysis = client().config.settings.python.analysis
			assert(analysis.diagnosticMode == "openFilesOnly" and analysis.typeCheckingMode == "standard")
		elseif name == "jdtls" then
			assert(client().config.cmd[1] == tools.jdtls(), "old Mason jdtls shadowed Homebrew")
			wait_for(function()
				return client():supports_method("textDocument/formatting", buf)
			end, "No Java formatter", 60000)
		elseif name == "sqls" then
			local result = client():request_sync(
				"textDocument/completion",
				{ textDocument = { uri = vim.uri_from_bufnr(buf) }, position = { line = 0, character = 3 } },
				5000,
				buf
			)
			assert(result and vim.inspect(result.result):find("SELECT"), "Offline SQL keyword completion failed")
		elseif name == "bashls" then
			assert(
				client().config.settings.bashIde.shellcheckPath == tools.shellcheck(),
				"Mason shadowed Homebrew ShellCheck"
			)
			wait_for(function()
				for _, d in ipairs(vim.diagnostic.get(buf)) do
					if tostring(d.code):find("2086") or d.message:find("Double quote") then
						return true
					end
				end
			end, "ShellCheck diagnostics unavailable")
		end
	end
	if file == "z/.zshrc" then
		assert(not vim.lsp.get_clients({ bufnr = buf, name = "bashls" })[1])
	end
	if file:match("^web/") then
		wait_for(function()
			return vim.treesitter.highlighter.active[buf]
		end, "Missing parser for " .. file)
		for _, name in ipairs({ "tailwindcss", "eslint", "biome" }) do
			assert(not vim.lsp.get_clients({ bufnr = buf, name = name })[1], "Unexpected server " .. name)
		end
	end
	if vim.bo[buf].filetype == "kotlin" then
		assert(vim.bo[buf].shiftwidth == 4 and vim.bo[buf].expandtab, "Kotlin indentation disagrees with ktlint")
	end
	local missing = require("config.tools").requirements(buf)
	assert(#missing == 0, file .. " missing " .. table.concat(missing, ", "))
	if file == "cuda/kernel.cu" then
		wait_for(function()
			return vim.treesitter.highlighter.active[buf]
		end, "Missing CUDA parser")
		local client = vim.lsp.get_clients({ bufnr = buf, name = "clangd" })[1]
		local r = client:request_sync(
			"textDocument/hover",
			{ textDocument = { uri = vim.uri_from_bufnr(buf) }, position = { line = 0, character = 5 } },
			10000,
			buf
		)
		assert(r and r.result and not r.err, vim.inspect(r))
	end
	-- A build manifest, a dependency or an installed tool is not a style policy.
	vim.cmd("silent write")
	assert(table.concat(vim.fn.readfile(file), "\n") == source, file .. " changed on ordinary save")
	local failure
	require("conform").format({ bufnr = buf, async = false, lsp_format = "fallback", timeout_ms = 20000 }, function(err)
		failure = err
	end)
	local result = table.concat(vim.api.nvim_buf_get_lines(buf, 0, -1, false), "\n")
	assert(not failure and result:find(expected, 1, true), file .. ": " .. tostring(failure or result))
	print("PASS " .. file .. " attachment, unchanged save and explicit formatting")
end

local function save(file, input)
	open(file, input)
	vim.cmd("silent write")
	return table.concat(vim.fn.readfile(file), "\n")
end

local function has_code(buf, code)
	for _, diagnostic in ipairs(vim.diagnostic.get(buf)) do
		if diagnostic.code == code then
			return true
		end
	end
end

local python = "import sys\nimport os\n\ndef f(items=[]):\n    return items"
local plain = open("py/loose.py", python)
wait_for(function()
	return has_code(plain, "B006") and has_code(plain, "I001")
end, "Ruff personal checks did not run")
require("conform").format({ bufnr = plain, async = false, timeout_ms = 5000 })
assert(vim.api.nvim_buf_get_lines(plain, 0, 2, false)[2] == "import os", "Formatting edited imports")
write("team/pyproject.toml", '[tool.ruff.lint]\nselect = ["F"]')
assert(save("team/inspect_me.py", python) == python, "Lint settings enabled formatting")
local team_buf = vim.api.nvim_get_current_buf()
wait_for(function()
	return has_code(team_buf, "F401")
end, "Ruff project diagnostics unavailable")
assert(not has_code(team_buf, "B006") and not has_code(team_buf, "I001"), "Personal rules overrode Ruff config")
write(
	"team/sub/ruff.toml",
	[[
[format]
quote-style = "single"]]
)
local imports = "import sys\nimport os\n\n"
assert(
	save("team/sub/formatted.py", imports .. 'name="a"') == imports .. "name = 'a'",
	"Ruff missed the project format or fixed imports on save"
)
print("PASS Ruff lint precedence, opt-in formatting and import preservation")

local cpp = "class X{public:int f;};"
local native = open("native/style.cpp", cpp)
require("conform").format({ bufnr = native, async = false, timeout_ms = 5000 })
assert(vim.api.nvim_buf_get_lines(native, 1, 2, false)[1] == " public:", "Missing Google C++ fallback")
write("native/sub/.clang-format", "BasedOnStyle: LLVM")
assert(save("native/sub/style.cpp", cpp):find("\npublic:\n"), "Ignored local C++ style")
print("PASS clang-format Google fallback and project override")

local source = 'export const   data={name:"sam"}'
local scratch = assert(vim.env.DOTDOTDOT_TEST_SCRATCH)
assert(save(scratch .. "/loose.ts", source) == source, "Home config enabled formatting on save")
open("web/personal.ts", source)
require("conform").format({ bufnr = 0, async = false, timeout_ms = 5000 })
assert(
	vim.api.nvim_get_current_line() == "export const data = {name: 'sam'};",
	"Outside settings changed personal style"
)
assert(save("web/plain.ts", source) == source, "A formatter dependency enabled format-on-save")
assert(save("web/plain.jsx", source) == source, "Unconfigured JSX changed on save")
print("PASS unconfigured saves leave source untouched")

write("web/team/package.json", '{"prettier":{"semi":false}}')
write("web/team/ui/package.json", '{"name":"nested"}')
local team = 'export const data = { name: "sam" }'
assert(save("web/team/ui/main.ts", source) == team, "Personal style leaked into a partial workspace config")
write("web/team/.prettierignore", "ui/skip.ts")
assert(save("web/team/ui/skip.ts", source) == source, "Formatted a file excluded by .prettierignore")
write("web/team/ui/.prettierrc.json", '{"singleQuote":true}')
assert(save("web/team/ui/own.ts", source) == "export const data = { name: 'sam' };", "Missed nested Prettier config")
print("PASS workspace, nested Prettier and ignore rules")

write("web/biome/biome.json", '{"javascript":{"formatter":{"semicolons":"asNeeded","quoteStyle":"single"}}}')
local biome_file = "web/biome/a.ts"
assert(save(biome_file, source) == "export const data = { name: 'sam' }", "Biome project style lost")
assert(require("conform").list_formatters(0)[1].name == "biome")
wait_for(function()
	local client = vim.lsp.get_clients({ bufnr = 0, name = "biome" })[1]
	return client and client.initialized
end, "Biome LSP did not initialize")
assert(not require("config.web").fallback_lint(0))
print("PASS Biome owns formatting in a Biome project")

write("web/edit/.editorconfig", "root = true\n[*]\nindent_style = space\nindent_size = 4")
local editor = open("web/edit/a.ts", "function run(){return 1}")
require("conform").format({ bufnr = editor, async = false, timeout_ms = 5000 })
assert(vim.api.nvim_buf_get_lines(editor, 1, 2, false)[1] == "    return 1;", "Ignored .editorconfig")
write("kt/nested/.editorconfig", "root = true\n[*]\nindent_style = space\nindent_size = 2")
local kt = open("kt/nested/Project.kt", 'fun run(){println("hello")}')
assert(vim.bo[kt].shiftwidth == 2, "Kotlin editor ignored project indentation")
vim.cmd("silent write")
assert(vim.fn.readfile("kt/nested/Project.kt")[1] == 'fun run(){println("hello")}', "Generic EditorConfig ran ktlint")
require("conform").format({ bufnr = kt, async = false, timeout_ms = 10000 })
assert(vim.api.nvim_buf_get_lines(kt, 1, 2, false)[1] == '  println("hello")', "ktlint ignored project indentation")
print("PASS EditorConfig indentation")

-- Verify the saved file as well as the manual format command. A project
-- declaring a dialect can format on save. An unconfigured scratch query can't.
local sql = "select    1 as x"
open("db/scratch.sql", sql)
vim.cmd("silent write")
assert(vim.fn.readfile("db/scratch.sql")[1] == sql, "Changed SQL without project settings")
write("pg/pyproject.toml", '[tool.sqlfluff.core]\ndialect = "postgres"')
open("pg/query.sql", "select    1::int as x")
vim.cmd("silent write")
assert(vim.fn.readfile("pg/query.sql")[1] == "select 1::int as x", "Ignored project SQLFluff settings")
print("PASS SQL project formatting and scratch-file preservation")

local format_version = "<google-java-format.version>1.29.0</google-java-format.version>"
write("java/pom.xml", pom:gsub("</project>", "<properties>" .. format_version .. "</properties></project>"))
local java = "import java.util.Set;\nimport java.util.List;\n\npublic class B{int n=1;}"
assert(save("java/src/main/java/B.java", java) == java, "Version property enabled Java formatting")
require("conform").format({ async = false, timeout_ms = 5000 })
local lines = vim.api.nvim_buf_get_lines(0, 0, -1, false)
assert(lines[1] == "import java.util.Set;" and lines[2] == "import java.util.List;", "Lost Java imports")
assert(lines[5] == "  int n = 1;", "Missing explicit Java fallback " .. vim.inspect(lines))
write("java/src/main/java/style/.editorconfig", "root = true\n[*.java]\nindent_style = tab\nindent_size = 4")
local custom = open("java/src/main/java/style/Custom.java", "public class Custom{int n=1;}")
assert(#require("conform").list_formatters(custom) == 0, "Personal Java style displaced project indentation")
wait_for(function()
	return vim.lsp.get_clients({ bufnr = custom, name = "jdtls", method = "textDocument/formatting" })[1]
end, "Missing Java project formatter")
require("conform").format({ bufnr = custom, lsp_format = "fallback", async = false, timeout_ms = 10000 })
local project_lines = vim.api.nvim_buf_get_lines(custom, 0, -1, false)
assert(project_lines[2] == "\tint n = 1;", "Lost Java project indentation " .. vim.inspect(project_lines))
print("PASS Java import preservation and EditorConfig override")
local spotless = [[<build><plugins><plugin>
<groupId>com.diffplug.spotless</groupId><artifactId>spotless-maven-plugin</artifactId>
<configuration><java><googleJavaFormat/></java></configuration></plugin></plugins></build>]]
write("google/pom.xml", pom:gsub("</project>", spotless .. "</project>"))
local google = open("google/A.java", "public class A{int n=1;}")
assert(require("conform").list_formatters(google)[1].name == "google-java-format")
vim.cmd("silent write")
assert(vim.fn.readfile("google/A.java")[2] == "  int n = 1;", "Google Java format failed")
print("PASS project-selected Google Java format")

write("config/.yamllint", "extends: default")
write("kt/detekt.yml", "style:\n  MagicNumber:\n    active: true")
write(
	"java/checkstyle.xml",
	[[<?xml version="1.0"?>
<!DOCTYPE module PUBLIC "-//Checkstyle//DTD Checkstyle Configuration 1.3//EN" "https://checkstyle.org/dtds/configuration_1_3.dtd">
<module name="Checker"><module name="TreeWalker"><module name="EmptyBlock"/></module></module>]]
)
for _, case in ipairs({
	{ "web/loose.ts", "export function check(a: boolean) { return a == true; }", "biomejs" },
	{ "doc/bad.md", "#bad", "markdownlint-cli2" },
	{ "config/bad.yaml", "a: b\na: b", "yamllint" },
	{ "db/bad.sql", "select    1 as x", "sqlfluff" },
	{ "z/bad.zsh", 'echo "bad', "zsh" },
	{ "kt/Bad.kt", 'fun main(){println("x")}', "ktlint" },
	{ "kt/Numbers.kt", "fun multiply(n: Int): Int = n * 42", "detekt" },
	{ "java/Bad.java", "public class Bad { void f(){ if(true){} } }", "checkstyle" },
}) do
	local file, source, name = unpack(case)
	local buf = open(file, source)
	vim.api.nvim_exec_autocmds("BufWritePost", { buffer = buf })
	local ns = require("lint").get_namespace(name)
	wait_for(function()
		return #vim.diagnostic.get(buf, { namespace = ns }) > 0
	end, "Missing " .. name .. " diagnostic")
	print("PASS " .. name .. " diagnostics")
end

-- Check syntax-aware gcc against the actual installed parsers and queries.
for _, case in ipairs({
	{ "web/component.tsx", "const x = (<div>\n  <span>Text</span>\n</div>)", "  {/* <span>Text</span> */}" },
	{ "web/component.jsx", "const x = (<div>\n  <input />\n</div>)", "  {/* <input /> */}" },
	{ "web/script.html", "<script>\nlet x = 1;\n</script>", "// let x = 1;" },
	{ "web/style.html", "<style>\np { color: red }\n</style>", "/* p { color: red } */" },
	{ "doc/example.md", "```python\nprint('a')\n```", "# print('a')" },
}) do
	local file, src, expected = unpack(case)
	local buf = open(file, src)
	wait_for(function()
		return vim.treesitter.highlighter.active[buf] ~= nil
	end, "Missing highlighter for " .. file)
	local parser = assert(vim.treesitter.get_parser(buf))
	parser:parse(true)
	vim.api.nvim_win_set_cursor(0, { 2, 0 })
	vim.cmd("normal ^gcc")
	assert(vim.fn.getline(2) == expected, file .. ": " .. vim.fn.getline(2))
	parser:parse(true)
	vim.cmd("normal ^gcc")
	assert(vim.fn.getline(2) == vim.split(src, "\n")[2], "Comment did not round-trip in " .. file)
end
print("PASS native mixed-language comments in TSX, JSX, HTML and Markdown")

for _, file in ipairs({ "read.tf", "read.scala", "read.lua" }) do
	open("optional/" .. file, "")
	vim.wait(120, function()
		return false
	end)
end
assert(#attempts == 0 and inventory() == initial, "File open requested an install: " .. vim.inspect(attempts))
assert(vim.fn.maparg(" bd", "n", false, true).desc == "Close Current Buffer")
print("PASS no file-open installations")
-- jdtls flushes indexes during shutdown. Wait for the process to exit
-- before the parent removes its temporary workspace.
local clients = vim.lsp.get_clients({ _uninitialized = true })
for _, client in ipairs(clients) do
	client:stop(10000)
end
local function remaining()
	local names = {}
	for _, client in ipairs(clients) do
		if vim.lsp.get_client_by_id(client.id) then
			table.insert(names, client.name)
		end
	end
	return names
end
assert(
	vim.wait(20000, function()
		return #remaining() == 0
	end, 100),
	"Language servers did not exit: " .. table.concat(remaining(), ", ")
)
vim.cmd("qa!")
