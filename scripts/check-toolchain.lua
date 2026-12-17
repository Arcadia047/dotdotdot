-- Read only. Avoid loading the interactive configuration or starting downloads.
local root = vim.fs.dirname(vim.fs.dirname(debug.getinfo(1, "S").source:sub(2)))
local tools = dofile(root .. "/nvim/lua/config/toolchain.lua")
local missing = tools.missing()
if #missing > 0 then
	io.stderr:write("Missing language tools: " .. table.concat(missing, ", ") .. "\n")
	vim.cmd("cquit 1")
end
print(("Language tools (%d Mason packages plus Homebrew jdtls and ShellCheck)"):format(#tools.packages()))
