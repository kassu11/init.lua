-- Replacement for vim._watch.watch, used by LSP workspace/didChangeWatchedFiles and
-- the runtime's 'autoread' file watcher (runtime/plugin/autoread.lua).
-- On Windows libuv reports EPERM to the fs_event callback when files/dirs under a
-- watched directory are removed, and the builtin watcher `assert`s on it, flooding
-- errors until Neovim is restarted. This version restarts the watcher instead.
local M = {}
local uv = vim.uv
local FileChangeType = vim._watch.FileChangeType

local function skip(path, opts)
  if opts.include_pattern and opts.include_pattern:match(path) == nil then return true end
  if opts.exclude_pattern and opts.exclude_pattern:match(path) ~= nil then return true end
  return false
end

function M.watch(path, opts, callback)
  opts = opts or {}
  path = vim.fs.normalize(path)
  local uvflags = opts.uvflags or {}
  local watching_dir = (uv.fs_stat(path) or {}).type == "directory"
  local handle
  local cancelled = false
  local restarting = false

  local function stop()
    if handle and not handle:is_closing() then
      handle:stop()
      handle:close()
    end
    handle = nil
  end

  local start

  -- Stop and poll until the watched path exists again, then resume.
  local function restart_later()
    stop()
    if restarting then return end
    restarting = true
    local function try()
      if cancelled then return end
      if uv.fs_stat(path) then
        restarting = false
        start()
      else
        vim.defer_fn(try, 1000)
      end
    end
    vim.defer_fn(try, 500)
  end

  local function on_event(err, filename, events)
    -- Deleting the watched directory itself errors (EPERM) or spams endless events.
    local exists = uv.fs_stat(path) ~= nil
    if err or not exists then
      -- 'autoread' relies on this event to run :checktime and drop its watcher.
      if not exists and not watching_dir and not skip(path, opts) then
        callback(path, FileChangeType.Deleted)
      end
      return restart_later()
    end

    local fullpath = path
    if filename and watching_dir then
      fullpath = vim.fs.normalize(vim.fs.joinpath(fullpath, filename))
    end
    if skip(fullpath, opts) then return end

    local change_type
    if events.rename then
      change_type = uv.fs_stat(fullpath) and FileChangeType.Created or FileChangeType.Deleted
    elseif events.change then
      change_type = FileChangeType.Changed
    end
    callback(fullpath, change_type)
  end

  function start()
    handle = assert(uv.new_fs_event())
    if not handle:start(path, uvflags, on_event) then stop() end
  end

  start()
  return function()
    cancelled = true
    stop()
  end
end

-- Call before plugins load. vim.lsp._watchfiles copies vim._watch.watch when it is
-- first required, and the 'autoread' plugin looks it up on every buffer read.
function M.setup()
  if vim.fn.has("win32") == 1 then
    vim._watch.watch = M.watch
  end
end

return M
