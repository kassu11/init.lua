-- A checkout can remove an open file. Keep its buffer (including unsaved
-- edits) without the E211/hit-enter prompt raised by :checktime.
vim.api.nvim_create_autocmd("FileChangedShell", {
  group = vim.api.nvim_create_augroup("external-file-changes", { clear = true }),
  desc = "Keep buffers for externally deleted files without blocking",
  callback = function()
    if vim.v.fcs_reason == "deleted" then
      vim.v.fcs_choice = ""
    else
      -- Preserve Neovim's normal handling of changes and edit conflicts.
      vim.v.fcs_choice = "ask"
    end
  end,
})
