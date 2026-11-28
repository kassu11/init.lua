-- Review notes for Claude.
-- Select lines (or stay on one line) and press <leader>a. A note buffer opens at the
-- top with the file path, line numbers and selected code; write your comment below it.
-- :w / :wq appends the note to .review.md in the git root, :q! discards it.
-- :Review opens the notes file.

local M = {}
local note_count = 0

local function git_root()
  if vim.fn.exists("*FugitiveWorkTree") == 1 then
    local root = vim.fn.FugitiveWorkTree()
    if root ~= "" then return root end
  end
  return vim.fn.getcwd()
end

local function notes_path()
  return vim.fs.normalize(git_root() .. "/.review.md")
end

local function add_note()
  local mode = vim.fn.mode()
  local s, e = vim.fn.line("."), vim.fn.line(".")
  if mode == "v" or mode == "V" or mode == "\22" then
    s = vim.fn.line("v")
    if s > e then s, e = e, s end
    vim.api.nvim_feedkeys(vim.keycode("<Esc>"), "nx", false)
  end

  local bufname = vim.api.nvim_buf_get_name(0)
  local real = bufname
  if vim.fn.exists("*FugitiveReal") == 1 then
    real = vim.fn.FugitiveReal(bufname)
  end
  local root = git_root()
  local rel = vim.fs.normalize(real)
  local prefix = vim.fs.normalize(root) .. "/"
  if rel:sub(1, #prefix):lower() == prefix:lower() then
    rel = rel:sub(#prefix + 1)
  end

  -- Buffers like fugitive://<repo>//0/path are a non-worktree revision (0 = index)
  local side = ""
  local rev = bufname:match("^fugitive://.-//([^/]+)/")
  if rev then
    side = rev == "0" and " (OLD side: index)" or (" (OLD side: " .. rev .. ")")
  end

  local range = s == e and tostring(s) or (s .. "-" .. e)
  local code = vim.api.nvim_buf_get_lines(0, s - 1, e, false)
  local ft = vim.bo.filetype

  local lines = { ("## %s:%s%s"):format(rel, range, side), "````" .. ft }
  vim.list_extend(lines, code)
  vim.list_extend(lines, { "````", "" })

  -- Open an editable note buffer in a split at the top, like :Git does.
  -- :w appends it to the review file, :q! discards it.
  local path = notes_path()
  local height = math.max(8, math.min(#lines + 4, math.floor(vim.o.lines / 2)))
  vim.cmd("topleft " .. height .. "new")
  local win = vim.api.nvim_get_current_win()
  for opt, val in pairs({ diff = false, scrollbind = false, cursorbind = false, foldenable = false, wrap = true }) do
    vim.wo[win][opt] = val
  end

  local buf = vim.api.nvim_get_current_buf()
  note_count = note_count + 1
  vim.api.nvim_buf_set_name(buf, ("review://%d/%s:%s"):format(note_count, rel, range))
  vim.bo[buf].buftype = "acwrite"
  vim.bo[buf].bufhidden = "wipe"
  vim.bo[buf].swapfile = false
  vim.bo[buf].filetype = "markdown"
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
  vim.bo[buf].modified = false

  vim.api.nvim_create_autocmd("BufWriteCmd", {
    buffer = buf,
    callback = function()
      local out = vim.api.nvim_buf_get_lines(buf, 0, -1, false)
      while #out > 0 and out[#out]:match("^%s*$") do table.remove(out) end
      if #out == 0 then
        vim.bo[buf].modified = false
        return
      end
      table.insert(out, "")
      if vim.fn.writefile(out, path, "a") ~= 0 then
        vim.notify("Failed to write " .. path, vim.log.levels.ERROR)
        return
      end
      vim.bo[buf].modified = false
      vim.notify("Review note added (" .. rel .. ":" .. range .. ")")
    end,
  })

  vim.api.nvim_win_set_cursor(win, { #lines, 0 })
  vim.cmd("startinsert")
end

function M.setup()
  vim.keymap.set({ "n", "x" }, "<leader>a", add_note, { desc = "Add review note for Claude" })
  vim.api.nvim_create_user_command("Review", function()
    vim.cmd.edit(vim.fn.fnameescape(notes_path()))
  end, { desc = "Open review notes" })
end

return M
