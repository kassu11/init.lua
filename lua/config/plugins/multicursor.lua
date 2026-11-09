-- multicursor.nvim saves each cursor's register in a history keyed by "window:buffer",
-- so cursors recreated in another window/buffer can't find them and all paste the
-- unnamed register. Fall back to the most recently saved cursor session instead.
local function shareCursorRegistersAcrossWindows()
  local cursorManager = require("multicursor-nvim.cursor-manager")
  local state
  for i = 1, math.huge do
    local name, value = debug.getupvalue(cursorManager.update, i)
    if not name then break end
    if name == "state" then
      state = value
      break
    end
  end
  if type(state) ~= "table" or type(state.stateHistory) ~= "table" or getmetatable(state) then
    vim.notify("multicursor: couldn't patch register sharing", vim.log.levels.WARN)
    return
  end

  local last
  local function wrap(items)
    return setmetatable({}, {
      __index = function(_, id)
        local item = items[id]
        if item or not last then return item end
        -- Only lend the registers. seqCur = -1 keeps restoreCursors from jumping here.
        return { cursor = last.cursor, cursors = last.cursors, jumplist = {}, jumpIdx = 0, seqCur = -1 }
      end,
      __newindex = function(_, id, item)
        items[id] = item
        last = item
      end,
    })
  end

  -- The plugin replaces stateHistory with {} on yanks made without cursors,
  -- so proxy the field to keep the fallback (and reset it, like the plugin does).
  local history = wrap(state.stateHistory)
  state.stateHistory = nil
  setmetatable(state, {
    __index = function(_, key)
      if key == "stateHistory" then return history end
    end,
    __newindex = function(t, key, value)
      if key ~= "stateHistory" then return rawset(t, key, value) end
      last = nil
      history = wrap(value)
    end,
  })
end

return {
  "jake-stewart/multicursor.nvim",
  branch = "1.0",
  config = function()
    local mc = require("multicursor-nvim")
    mc.setup()
    shareCursorRegistersAcrossWindows()

    local set = vim.keymap.set

    -- Add or skip cursor above/below the main cursor.
    set({ "n", "x" }, "<C-K>", function() mc.lineAddCursor(-1) end, { desc = "Add multicursor up" })
    set({ "n", "x" }, "<C-J>", function() mc.lineAddCursor(1) end, { desc = "Add multicursor down" })
    set({ "n", "x" }, "<C-S-K>", function() mc.lineSkipCursor(-1) end, { desc = "Skip multicursor up" })
    set({ "n", "x" }, "<C-S-J>", function() mc.lineSkipCursor(1) end, { desc = "Skip multicursor down" })

    -- Add or skip adding a new cursor by matching word/selection
    set({ "n", "x" }, "<M-n>", function() mc.matchAddCursor(1) end)
    set({ "n", "x" }, "<leader>n", function() mc.matchSkipCursor(1) end)
    set({ "n", "x" }, "<M-S-N>", function() mc.matchAddCursor(-1) end)
    set({ "n", "x" }, "<leader><S-N>", function() mc.matchSkipCursor(-1) end)

    -- Add and remove cursors with control + left click.
    set("n", "<c-leftmouse>", mc.handleMouse)
    set("n", "<c-leftdrag>", mc.handleMouseDrag)
    set("n", "<c-leftrelease>", mc.handleMouseRelease)

    -- Disable and enable cursors.
    set({ "n", "x" }, "<M-q>", mc.toggleCursor)
    set({ "n", "x" }, "<M-S-Q>", mc.duplicateCursors)

    set({ "n", "v" }, "<leader>ml", mc.matchAllAddCursors, { desc = "Match add all multicursor" })
    set("n", "<leader>gm", mc.restoreCursors, { desc = "Restore multicursors" })
    set("n", "<leader>ma", mc.alignCursors, { desc = "Align multicursor" })
    set("x", "<leader>ms", mc.splitCursors, { desc = "Split multicursor" })
    set("x", "<leader>mm", mc.matchCursors, { desc = "Match multicursor" })
    set("x", "<M-s>", function() mc.matchCursors("$") end, { desc = "Split selection into lines" })
    set("x", "<leader>mt", function() mc.transposeCursors(1) end, { desc = "Transpose multicursor forward" })
    set("x", "<leader>mT", function() mc.transposeCursors(-1) end, { desc = "Transpose multicursor backward" })

    -- Mappings defined in a keymap layer only apply when there are
    -- multiple cursors. This lets you have overlapping mappings.
    mc.addKeymapLayer(function(layerSet)
      -- Select a different cursor as the main one.
      layerSet({ "n", "x" }, "<leader>k", mc.prevCursor)
      layerSet({ "n", "x" }, "<leader>j", mc.nextCursor)

      -- Delete the main cursor.
      layerSet({ "n", "x" }, "<M-x>", mc.deleteCursor)

      set({ "n", "x" }, "g<c-a>", mc.sequenceIncrement)
      set({ "n", "x" }, "g<c-x>", mc.sequenceDecrement)

      -- Enable and clear cursors using escape.
      layerSet("n", "<esc>", function()
        if not mc.cursorsEnabled() then
          mc.enableCursors()
        else
          mc.clearCursors()
        end
      end)
    end)

    -- Customize how cursors look.
    local hl = vim.api.nvim_set_hl
    hl(0, "MultiCursorCursor", { reverse = true })
    hl(0, "MultiCursorVisual", { link = "Visual" })
    hl(0, "MultiCursorSign", { link = "SignColumn" })
    hl(0, "MultiCursorMatchPreview", { link = "Search" })
    hl(0, "MultiCursorDisabledCursor", { reverse = true })
    hl(0, "MultiCursorDisabledVisual", { link = "Visual" })
    hl(0, "MultiCursorDisabledSign", { link = "SignColumn" })
  end
}
