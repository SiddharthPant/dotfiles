-- Run lua_ls + lazydev diagnostics on Neovim Lua files and fail on any warning or error.

local files = vim.fn.argv()
if type(files) ~= "table" or #files == 0 then
	vim.cmd("qa!")
	return
end

local failed = false
if vim.v.errmsg ~= "" then
	io.stderr:write("Startup error: " .. vim.v.errmsg .. "\n")
	failed = true
end

local active_progress = {}
local last_activity = vim.uv.now()
local saw_progress_end = false
local augroup = vim.api.nvim_create_augroup("CheckNvimLua", { clear = true })

vim.api.nvim_create_autocmd("LspProgress", {
	group = augroup,
	callback = function(ev)
		local client = vim.lsp.get_client_by_id(ev.data.client_id)
		if not client or client.name ~= "lua_ls" then
			return
		end
		local params = ev.data.params
		local kind = params.value and params.value.kind
		last_activity = vim.uv.now()
		if kind == "begin" then
			active_progress[params.token] = true
		elseif kind == "end" then
			active_progress[params.token] = nil
			saw_progress_end = true
		end
	end,
})

vim.api.nvim_create_autocmd("DiagnosticChanged", {
	group = augroup,
	callback = function()
		last_activity = vim.uv.now()
	end,
})

for _, path in ipairs(files) do
	local bufnr = vim.fn.bufadd(path)
	vim.fn.bufload(bufnr)
	vim.api.nvim_set_current_buf(bufnr)

	local attached = vim.wait(10000, function()
		return #vim.lsp.get_clients({ bufnr = bufnr, name = "lua_ls" }) > 0
	end, 50)
	if not attached then
		io.stderr:write(path .. ": lua_ls did not attach\n")
		failed = true
	else
		last_activity = vim.uv.now()
		-- Wait until lua_ls finishes indexing/reloading lazydev libraries and diagnostics go quiet.
		vim.wait(15000, function()
			local idle_ms = vim.uv.now() - last_activity
			return saw_progress_end and next(active_progress) == nil and idle_ms >= 1500
		end, 100)

		for _, d in ipairs(vim.diagnostic.get(bufnr)) do
			local sev = vim.diagnostic.severity[d.severity] or tostring(d.severity)
			io.stderr:write(
				string.format("%s:%d:%d [%s/%s] %s\n", path, d.lnum + 1, d.col + 1, sev, d.code or "", d.message)
			)
			failed = true
		end
	end
end

vim.cmd(failed and "cq" or "qa!")
