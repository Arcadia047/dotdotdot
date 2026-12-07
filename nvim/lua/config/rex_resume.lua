local M = {}

local resume_token = nil
local persistence_stopped = false
local last_save_ms = 0
local SAVE_DEBOUNCE_MS = 2000

function M.format_report(session_path, token, pid, timestamp)
	if type(session_path) ~= "string" or session_path == "" then
		return nil
	end
	if type(token) ~= "string" or token == "" then
		return nil
	end
	local argv = { "nvim", "-S", session_path }
	for index, arg in ipairs(argv) do
		argv[index] = vim.base64.encode(arg)
	end
	local body = string.format(
		"pid=%d:time=%d:argv=%s",
		pid or vim.uv.os_getppid(),
		timestamp or os.time(),
		table.concat(argv, ",")
	)
	local mac = vim.fn.sha256(body .. ":" .. token)
	return string.format("\27]7577;%s:mac=%s\27\\", body, mac)
end

function M.report(session_path)
	if not resume_token then
		return false
	end
	local payload = M.format_report(session_path or vim.v.this_session, resume_token)
	if not payload then
		return false
	end
	io.stderr:write(payload)
	io.stderr:flush()
	return true
end

function M.has_token()
	return resume_token ~= nil
end

function M.stop()
	persistence_stopped = true
end

local function has_normal_buffer()
	for _, buf in ipairs(vim.api.nvim_list_bufs()) do
		if vim.bo[buf].buflisted and vim.bo[buf].buftype == "" and vim.api.nvim_buf_get_name(buf) ~= "" then
			return true
		end
	end
	return false
end

function M.attach_persistence(persistence)
	if not resume_token then
		return false
	end
	local function maybe_save(force)
		if persistence_stopped or not has_normal_buffer() then
			return
		end
		local now = vim.uv.now()
		if not force and (now - last_save_ms) < SAVE_DEBOUNCE_MS then
			return
		end
		last_save_ms = now
		pcall(persistence.save)
	end
	local group = vim.api.nvim_create_augroup("UserRexPersistence", { clear = true })
	vim.api.nvim_create_autocmd("FocusLost", {
		group = group,
		callback = function()
			maybe_save(true)
		end,
	})
	vim.api.nvim_create_autocmd("BufWritePost", {
		group = group,
		callback = function()
			maybe_save(false)
		end,
	})
	return true
end

function M.setup()
	persistence_stopped = false
	last_save_ms = 0
	if vim.env.OSC7577_TOKEN and vim.env.OSC7577_TOKEN ~= "" then
		resume_token = vim.env.OSC7577_TOKEN
		vim.env.OSC7577_TOKEN = nil
	end

	local group = vim.api.nvim_create_augroup("UserRexResume", { clear = true })
	vim.api.nvim_create_autocmd("SessionWritePost", {
		group = group,
		callback = function()
			M.report(vim.v.this_session)
		end,
	})
end

return M
