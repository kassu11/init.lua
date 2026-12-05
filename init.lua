vim.opt.tabstop = 2
vim.opt.shiftwidth = 2
vim.opt.showtabline = 0
vim.opt.expandtab = true
vim.opt.signcolumn = "yes:1"
vim.opt.winborder = "rounded"
vim.opt.shadafile = "NONE"
vim.opt.number = true
vim.opt.relativenumber = true
vim.opt.wrap = false
vim.opt.swapfile = false
vim.opt.undofile = true
vim.opt.ignorecase = true
vim.opt.smoothscroll = true
vim.opt.smartcase = true
vim.opt.hlsearch = true
vim.opt.list = true
vim.opt.splitright = true
vim.opt.termguicolors = true
vim.opt.listchars = { tab = "» ", trail = "·" }
vim.opt.scrolloff = 3;
vim.opt.sidescrolloff = 10;

require("config.lsp-watch-fix").setup()
require("config.lazy")
require("config.external-file-changes")
require("config.review").setup()

-- Terminal keybinds
vim.keymap.set("t", "<Esc>", "<C-\\><C-n>", { desc = "Exit terminal mode" })
vim.api.nvim_create_autocmd("TermOpen", {
  callback = function()
    -- Send command with enter inside normal mode
    vim.keymap.set("n", "<CR>", function()
      vim.api.nvim_feedkeys("i", "n", false)
      vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes("<CR>", true, false, true), "t", false)
    end, { buffer = true })
  end,
})

require("internal.file-drag-and-drop")

vim.keymap.set({ "n", "x" }, "j", "gj", { noremap = true })
vim.keymap.set({ "n", "x" }, "k", "gk", { noremap = true })

vim.keymap.set({ "n", "x" }, "gj", "j", { noremap = true })
vim.keymap.set({ "n", "x" }, "gk", "k", { noremap = true })

vim.keymap.set({ "n", "x" }, "<leader>w", "\"+", { desc = "Global registry" })

vim.keymap.set("n", "<C-l>", "_vg_", { desc = "Select line" });
vim.keymap.set("v", "<C-l>", "o_o<space><space>g_", { desc = "Expand line selection" });

vim.keymap.set("x", "grn", "\"ay:%s/\\V<C-r>a//g<Left><Left>", { desc = "Search and replace" })
vim.keymap.set("x", ".", ":norm .<CR>", { desc = "Run repeat on selected lines" })

vim.keymap.set("n", "gp", function() vim.cmd "normal! `[v`]" end, { silent = true, desc = "Select pasted" })

vim.keymap.set("n", "<Esc>", "<cmd>nohlsearch<CR>", { desc = "Clean search" })

vim.keymap.set("n", "y_", "y^", { desc = "Yank to line start" })
vim.keymap.set("n", "c_", "c^", { desc = "Delete and insert to line start" })
vim.keymap.set("n", "d_", "d^", { desc = "Delete to line start" })

-- vim.keymap.set("n", "<leader>.", "`.", { desc = "Jump to where last edited" })
vim.keymap.set("n", "<leader>bo", ":%bd|e#<CR>", { desc = "Close saved buffers" });
vim.keymap.set("n", "<leader><Tab>", "<C-^>", { desc = "Jump to previous buffer" });
vim.keymap.set("n", "<leader><S-Tab>", function()
  vim.cmd 'windo execute "normal! \\<C-^>"'
end, { desc = "Jump to previous buffer on all windows" });

vim.keymap.set("n", "ö", ":cprev<CR>zz", { desc = "Previous quick fix list" })
vim.keymap.set("n", "ä", ":cnext<CR>zz", { desc = "Next quick fix list" })

vim.keymap.set("n", "*", "*zz", { desc = "Center after *" })
vim.keymap.set("n", "#", "#zz", { desc = "Center after #" })

vim.keymap.set("n", "n", "nzz", { desc = "Center after n" })
vim.keymap.set("n", "N", "Nzz", { desc = "Center after N" })

vim.keymap.set({ "n", "x" }, "<leader>d", "\"_d", { desc = "Delete to void registry" })
vim.keymap.set({ "n", "x" }, "<leader>c", "\"_c", { desc = "Insert delete to void registry" })
vim.keymap.set("x", "D", "\"_d", { desc = "Delete to void registry" })
vim.keymap.set("x", "C", "\"_c", { desc = "Insert delete to void registry" })

vim.keymap.set("x", ">", function() vim.cmd("normal! >gv") end, { desc = "Indent and keep selection" })
vim.keymap.set("x", "<", function() vim.cmd("normal! <gv") end, { desc = "Deindent and keep selection" })
vim.keymap.set("x", "<C-a>", "<C-a>gv", { silent = true, desc = "Add and keep selection" })
vim.keymap.set("x", "<C-x>", "<C-x>gv", { silent = true, desc = "Subtrack and keep selection" })

vim.keymap.set("n", "<leader>o", function()
  local path = vim.fn.getcwd();
  vim.cmd("silent !start wt -d \"" .. path .. "\"")
end, { desc = "Open cmd to cwd" })

vim.keymap.set("n", "<leader>O", function()
  local path = vim.fn.expand('%:p:h')
  vim.cmd("silent !start wt -d \"" .. path .. "\"")
end, { desc = "Open cmd to buff path" })

vim.keymap.set("n", "<leader>e", function()
  local path = vim.fn.getcwd();
  if vim.loop.os_uname().sysname == "Windows_NT" then
    -- Normalize removes //
    -- Change / to \
    path = vim.fs.normalize(path):gsub("/", "\\");
  end
  print("Opening explorer to: \"" .. path .. "\"")
  vim.cmd("silent !start explorer \"" .. path .. "\"")
end, { desc = "Open working directory" })

vim.keymap.set("n", "<leader>E", function()
  local path = vim.fn.expand('%:p')
  if vim.loop.os_uname().sysname == "Windows_NT" then
    -- Normalize removes //
    -- Change / to \
    path = vim.fs.normalize(path):gsub("/", "\\");
  end

  print("Opening explorer to: \"" .. path .. "\"")
  vim.cmd("silent !start explorer /select,\"" .. path .. "\"")
end, { desc = "Open current buff directory" })

-- Cycle line numbers: relative -> absolute -> none (none also hides the sign column / git gutter)
vim.keymap.set("n", "<leader><leader>n", function()
  local wo = vim.wo
  if wo.number and wo.relativenumber then
    wo.relativenumber = false
    print("Line numbers: absolute")
  elseif wo.number then
    wo.number = false
    wo.signcolumn = "no"
    print("Line numbers: off")
  else
    wo.number = true
    wo.relativenumber = true
    wo.signcolumn = "yes:1"
    print("Line numbers: relative")
  end
end, { desc = "Cycle line numbers (relative/absolute/off)" })
vim.keymap.set("n", "<leader><leader>q", ":set wrap!<CR>")

vim.keymap.set("n", "<left>", "<cmd>echo \"Use h to move!!\"<CR>")
vim.keymap.set("n", "<right>", "<cmd>echo \"Use l to move!!\"<CR>")
vim.keymap.set("n", "<up>", "<cmd>echo \"Use k to move!!\"<CR>")
vim.keymap.set("n", "<down>", "<cmd>echo \"Use j to move!!\"<CR>")

vim.api.nvim_create_autocmd("TextYankPost", {
  desc = "Highlight when yanking text",
  group = vim.api.nvim_create_augroup("custom-highlight-yank", { clear = true }),
  callback = function()
    vim.hl.hl_op({ timeout = 50 })
  end,
})

if vim.g.neovide then
  vim.g.neovide_hide_mouse_when_typing = true;
  vim.g.neovide_scroll_animation_length = 0
  vim.g.neovide_position_animation_length = 0

  vim.g.neovide_touch_drag_timeout = 0
  vim.g.neovide_cursor_animation_length = 0
  vim.g.neovide_cursor_trail_size = 0

  vim.keymap.set({ "n", "x", "i" }, "<F11>", function() vim.g.neovide_fullscreen = not vim.g.neovide_fullscreen end,
    { desc = "Enter fullscreen" })
  vim.keymap.set("n", "<C-0>",
    ":lua vim.g.neovide_scale_factor = 1<CR>", { silent = true })
  vim.keymap.set("n", "<C-->",
    ":lua vim.g.neovide_scale_factor = math.max(vim.g.neovide_scale_factor - 0.1,  0.1)<CR>", { silent = true })
  vim.keymap.set("n", "<C-+>",
    ":lua vim.g.neovide_scale_factor = math.min(vim.g.neovide_scale_factor + 0.1,  5)<CR>", { silent = true })
end

if vim.loop.os_uname().sysname == "Windows_NT" then
  vim.cmd "language en_US"
end

vim.cmd "colorscheme vague"

vim.api.nvim_set_hl(0, "Search", { bg = "#86af61", fg = "#000000" })
vim.api.nvim_set_hl(0, "CurSearch", { bg = "#fe5f60", fg = "#000000" })
vim.api.nvim_set_hl(0, "IncSearch", { bg = "#fe5f60", fg = "#000000" })
