-- Workaround for runtime/plugin/dir.lua (nvim 0.13-dev): its BufEnter handler
-- indexes vim.bo[ev.buf] without checking validity. Nested autocmds (e.g.
-- fugitive's :Gdiffsplit / `:G difftool -y`) can wipe the buffer first, raising
-- "Invalid buffer id". Replace the handler with a guarded copy.
local ok = pcall(vim.api.nvim_get_autocmds, { group = "nvim.dir", event = "BufEnter" })
if not ok then return end

vim.api.nvim_clear_autocmds({ group = "nvim.dir", event = "BufEnter" })

local function should_open(buf, path)
  if path == "" or not vim.api.nvim_buf_is_valid(buf) then return false end
  if vim.bo[buf].buftype ~= "" and vim.b[buf].nvim_dir == nil then return false end
  if vim.bo[buf].filetype == "netrw" or vim.b[buf].netrw_curdir ~= nil then return false end
  return vim.fn.isdirectory(path) == 1
end

vim.api.nvim_create_autocmd("BufEnter", {
  group = "nvim.dir",
  pattern = "*",
  nested = true,
  desc = "Open local directories (guarded against wiped buffers)",
  callback = function(ev)
    if vim.v.vim_did_enter == 1 and should_open(ev.buf, ev.file) then
      require("nvim.dir").try_open(ev.buf, ev.file)
    end
  end,
})
