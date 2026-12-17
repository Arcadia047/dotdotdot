-- Select the smallest supported target without installing a second task runner.
local M = {}

local function name_of(node, buf)
	local field = node:field("name")[1]
	return field and vim.treesitter.get_node_text(field, buf)
end

-- Only a declaration enclosing the cursor counts. Between tests, use the file.
local function enclosing(buf, kind)
	local ok, parser = pcall(vim.treesitter.get_parser, buf)
	if not ok or not parser then
		return
	end
	parser:parse()
	local row, col = unpack(vim.api.nvim_win_get_cursor(0))
	col = math.max(col, #(vim.api.nvim_get_current_line():match("^%s*")))
	local node = vim.treesitter.get_node({ bufnr = buf, pos = { row - 1, col }, ignore_injections = true })
	while node do
		if node:type() == kind then
			return node, name_of(node, buf)
		end
		node = node:parent()
	end
end

local function go(buf, file, dir)
	local args = { "test" }
	if file:match("_test%.go$") then
		local _, current = enclosing(buf, "function_declaration")
		local names = {}
		-- Passing file names to go test would omit siblings needed to build the package.
		for _, line in ipairs(vim.api.nvim_buf_get_lines(buf, 0, -1, false)) do
			local name = line:match("^%s*func%s+([%w_]+)%s*%(")
			if name and (name:match("^Test%f[^%l]") or name:match("^Example") or name:match("^Fuzz%f[^%l]")) then
				names[#names + 1] = name
			end
		end
		if #names == 0 then
			return nil, "No runnable Go tests found in this file"
		end
		local target = current and vim.tbl_contains(names, current) and current
			or "(" .. table.concat(names, "|") .. ")"
		vim.list_extend(args, { "-run", "^" .. target .. "$" })
	end
	table.insert(args, ".")
	return { cmd = "go", args = args, cwd = dir }
end

local function maven(buf, file)
	local root = vim.fs.root(buf, { { "pom.xml", ".git" } })
	if not root or vim.fn.filereadable(root .. "/pom.xml") == 0 then
		return nil, "No Maven module in this checkout"
	end
	local wrapper = vim.fs.root(root, { { "mvnw", ".git" } }) or root
	local cmd = vim.fn.executable(wrapper .. "/mvnw") == 1 and wrapper .. "/mvnw" or "mvn"
	local args = { "test" }
	local class = vim.fs.basename(file):gsub("%.java$", "")
	if file:find("/src/test/", 1, true) or class:match("Tests?$") or class:match("TestCase$") then
		local node, method = enclosing(buf, "method_declaration")
		local first = node and node:named_child(0)
		local annotations = first and first:type() == "modifiers" and vim.treesitter.get_node_text(first, buf) or ""
		if method and (annotations:find("@[%w_.]*Test%f[%W]") or method:match("^test")) then
			class = class .. "#" .. method
		end
		table.insert(args, 1, "-Dtest=" .. class)
	end
	return { cmd = cmd, args = args, cwd = root }
end

local function python(buf, file, dir)
	local root = vim.fs.root(
		buf,
		{ { "pytest.ini", ".pytest.ini", "pyproject.toml", "setup.py", "setup.cfg", "tox.ini", ".git" } }
	) or dir
	local env = vim.fs.root(buf, { { ".venv", ".git" } }) or root
	local python = vim.fn.executable(env .. "/.venv/bin/python") == 1 and env .. "/.venv/bin/python" or "python3"
	local base = vim.fs.basename(file)
	local test_file = base:match("^test_") or base:match("_test%.py$") or base == "tests.py" or base == "test.py"
	local target
	if test_file then
		local _, method = enclosing(buf, "function_definition")
		if method and method:match("^test") then
			local _, class = enclosing(buf, "class_definition")
			target = class and { class, method } or { method }
		end
	end
	-- Probe the selected interpreter, never a global pytest from another environment.
	if vim.fn.executable(python) == 0 then
		return nil, "Missing Python interpreter: " .. python
	end
	local probe = "import importlib.util, sys; sys.exit(importlib.util.find_spec('pytest') is None)"
	local has_pytest = vim.system({ python, "-c", probe }, { cwd = root }):wait(1000).code == 0
	local args
	if has_pytest or (target and #target == 1) or vim.fn.filereadable(root .. "/pytest.ini") == 1 then
		args = { "-m", "pytest" }
		if test_file then
			table.insert(args, file .. (target and "::" .. table.concat(target, "::") or ""))
		end
	else
		local start = vim.fn.isdirectory(root .. "/tests") == 1 and "tests" or "."
		args = { "-m", "unittest", "discover", "-s", test_file and dir or start }
		if test_file then
			vim.list_extend(args, { "-p", base })
			if target then
				vim.list_extend(args, { "-k", "*." .. table.concat(target, ".") })
			end
		end
	end
	return { cmd = python, args = args, cwd = root }
end

function M.plan(buf)
	local file = vim.api.nvim_buf_get_name(buf)
	local select_test = ({ go = go, java = maven, python = python })[vim.bo[buf].filetype]
	if not select_test then
		return nil, "Test here supports Go, Maven Java and Python"
	end
	local spec, reason = select_test(buf, file, vim.fs.dirname(file))
	if spec then
		if vim.fn.executable(spec.cmd) == 0 then
			return nil, "Missing test runner: " .. spec.cmd
		end
		spec.name = vim.fs.basename(spec.cmd) .. " " .. table.concat(spec.args, " ")
	end
	return spec, reason
end

return M
