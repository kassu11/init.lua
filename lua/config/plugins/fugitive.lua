return {
  "tpope/vim-fugitive",
  config = function()
    vim.keymap.set({"n", "v"}, "gb", ":Git blame -w --date=format:\"%Y-%m-%d %H:%M\" <CR>", { desc = ":Git diff" })
    vim.keymap.set("n", "<leader>gd", ":Gdiffsplit!<CR>", { desc = ":Git diff" })
    vim.keymap.set("n", "<leader>gD", ":G difftool -y --ignore-submodules<CR>", { desc = ":Git difftool -y (without submodules)" })
    vim.keymap.set("n", "<leader>gl", ":0Gclog<CR>", { desc = "Open current file git history to quickfix list" })
    vim.keymap.set("n", "<leader>gL", ":Gclog<CR>", { desc = "Open git log history to quickfix list" })
    vim.keymap.set("n", "<leader>ge", ":Gedit<CR>", { desc = ":Gedit" })
    -- Remote helpers (GitHub + GitLab). Hosts whose web URL contains "gitlab" are
    -- treated as GitLab; others can be marked via `browse.<host>.type` (see below).
    local function git(args)
      local ok, res = pcall(vim.fn.FugitiveExecute, args)
      if not ok or res.exit_status ~= 0 then
        return nil
      end
      local out = vim.trim(table.concat(res.stdout, "\n"))
      return out ~= "" and out or nil
    end

    -- Returns { base = "https://host/group/repo", kind = "github"|"gitlab" } or nil
    local function get_remote()
      local url = git({ "remote", "get-url", "origin" })
      if not url then
        return nil
      end

      local host, path
      -- https://[user[:token]@]host[:port]/path
      host, path = url:match("^https?://[^/]-@?([^@/]+)/(.+)$")
      if not host then
        -- ssh://[user@]host[:port]/path
        host, path = url:match("^ssh://[^/]-@?([^@/:]+)[:%d]*/(.+)$")
      end
      if not host then
        -- scp-like: [user@]host:path
        host, path = url:match("^[^/]-@?([^@/:]+):(.+)$")
      end
      if not host then
        return nil
      end

      path = path:gsub("/$", ""):gsub("%.git$", "")

      -- Per-host overrides live in git config (global or per repo), never here:
      --   git config --global browse.<host>.url  https://<host>:8443
      --   git config --global browse.<host>.type gitlab
      -- <host> is the remote's host name without port.
      local bare_host = host:gsub(":%d+$", "")
      local web = git({ "config", "--get", "browse." .. bare_host .. ".url" })
      local base = (web and web:gsub("/+$", "") or ("https://" .. host)) .. "/" .. path

      local kind = git({ "config", "--get", "browse." .. bare_host .. ".type" })
      if kind ~= "github" and kind ~= "gitlab" then
        kind = base:lower():find("gitlab", 1, true) and "gitlab" or "github"
      end
      return { base = base, kind = kind }
    end

    local function get_branch()
      local branch = git({ "rev-parse", "--abbrev-ref", "HEAD" })
      if branch == "HEAD" then
        return nil
      end
      return branch
    end

    local function url_encode(str)
      return (str:gsub("[^%w%-%._~/]", function(c)
        return string.format("%%%02X", string.byte(c))
      end))
    end

    vim.keymap.set("n", "<leader>go", function()
      local remote = get_remote()
      if not remote then
        return print("No remote origin found")
      end
      vim.ui.open(remote.base)
    end, { desc = "Git open remote url" })

    vim.keymap.set("n", "<leader>gO", function()
      local remote = get_remote()
      if not remote then
        return print("No remote origin found")
      end
      local branch = get_branch()
      if not branch then
        return print("No branch detected")
      end
      -- Path relative to the repository root, not the cwd
      local root = vim.fs.normalize(vim.fn.FugitiveWorkTree())
      local file = vim.fs.normalize(vim.fn.expand("%:p"))
      local path = file:sub(1, #root + 1):lower() == (root .. "/"):lower() and file:sub(#root + 2) or vim.fn.expand("%")
      local blob = remote.kind == "gitlab" and "/-/blob/" or "/blob/"
      vim.ui.open(remote.base .. blob .. url_encode(branch) .. "/" .. url_encode(path))
    end, { desc = "Git open current file in remote" })

    vim.keymap.set("n", "<leader>gp", function()
      local remote = get_remote()
      if not remote then
        return print("No remote origin found")
      end
      local branch = get_branch()
      if not branch then
        return print("No branch detected")
      end
      if remote.kind == "gitlab" then
        vim.ui.open(remote.base .. "/-/merge_requests/new?merge_request%5Bsource_branch%5D=" .. url_encode(branch))
      else
        vim.ui.open(remote.base .. "/compare/" .. url_encode(branch) .. "?expand=1")
      end
    end, { desc = "Git open pull/merge request" })

    -- :Git to submodule
    vim.api.nvim_create_autocmd("FileType", {
      pattern = "fugitive",
      callback = function(args)
        vim.keymap.set("n", "gs", function()
          local ok, escaped = pcall(vim.fn["fugitive#PorcelainCfile"])
          if not ok or escaped == "" then
            return vim.notify("gs: nothing under cursor", vim.log.levels.WARN)
          end

          if vim.fn.isdirectory(vim.fn.expand(escaped)) == 0 then
            return vim.notify("gs: not a submodule", vim.log.levels.WARN)
          end

          vim.cmd("edit " .. escaped .. "/.git")
          vim.cmd("G")
        end, { buffer = args.buf, desc = "Open git submodule status" })
      end,
    })

    -- Color blame timestamps by recency (cold = oldest commit shown, hot = newest),
    -- so the newest commit in the buffer jumps out visually instead of being just
    -- another string. Relies on `gb` above always including at least "HH:MM".
    do
      local ns = vim.api.nvim_create_namespace("fugitive_blame_age")
      local STEPS = 40
      local COLD = { 0x56, 0x5f, 0x89 } -- oldest commit in the buffer
      local HOT = { 0xe0, 0x6c, 0x75 }  -- newest commit in the buffer

      local function mix(a, b, t)
        return math.floor(a + (b - a) * t + 0.5)
      end

      -- Current 'Normal' background as {r,g,b}, so the extreme highlight's
      -- background tint blends with whatever colorscheme is active instead
      -- of a hardcoded color.
      local function normal_bg()
        local ok, hl = pcall(vim.api.nvim_get_hl, 0, { name = "Normal", link = false })
        if ok and hl.bg then
          return { math.floor(hl.bg / 0x10000) % 0x100, math.floor(hl.bg / 0x100) % 0x100, hl.bg % 0x100 }
        end
        return { 0, 0, 0 }
      end

      local function define_blame_age_highlights()
        local bg = normal_bg()
        for i = 0, STEPS do
          local t = i / STEPS
          local r, g, b = mix(COLD[1], HOT[1], t), mix(COLD[2], HOT[2], t), mix(COLD[3], HOT[3], t)
          local hl = { fg = string.format("#%02x%02x%02x", r, g, b) }

          -- Add bg to extremes
          if i == 0 or i == STEPS then
            hl.bg = string.format(
              "#%02x%02x%02x",
              mix(bg[1], r, 0.28),
              mix(bg[2], g, 0.28),
              mix(bg[3], b, 0.28)
            )
          end
          vim.api.nvim_set_hl(0, "FugitiveBlameAge" .. i, hl)
        end
      end

      -- Returns epoch, 0-indexed start col, end col (exclusive) for the date/time
      -- inside the first "(...)" annotation on the line, or nil if it can't parse.
      local function parse_epoch(line)
        local paren_s, paren_e = line:find("%b()")
        if not paren_s then
          return nil
        end
        local annotation = line:sub(paren_s, paren_e)
        local rel_s, rel_e, y, mo, d, h, mi, sec =
          annotation:find("(%d%d%d%d)%-(%d%d)%-(%d%d)%s+(%d%d):(%d%d):?(%d*)")
        if not rel_s then
          return nil
        end
        local epoch = os.time({
          year = tonumber(y),
          month = tonumber(mo),
          day = tonumber(d),
          hour = tonumber(h),
          min = tonumber(mi),
          sec = sec ~= "" and tonumber(sec) or 0,
        })
        return epoch, paren_s + rel_s - 2, paren_s + rel_e - 1
      end

      local function apply_blame_age(bufnr)
        vim.api.nvim_buf_clear_namespace(bufnr, ns, 0, -1)
        local lines = vim.api.nvim_buf_get_lines(bufnr, 0, -1, false)
        local infos, min_t, max_t = {}, nil, nil
        for i, line in ipairs(lines) do
          local epoch, col_start, col_end = parse_epoch(line)
          if epoch then
            infos[i] = { epoch = epoch, col_start = col_start, col_end = col_end }
            min_t = (not min_t or epoch < min_t) and epoch or min_t
            max_t = (not max_t or epoch > max_t) and epoch or max_t
          end
        end
        if not min_t then
          return
        end
        local span = max_t - min_t
        for i, info in pairs(infos) do
          local step
          if info.epoch == max_t then
            -- Only the single newest commit gets the pure hot color.
            step = STEPS
          elseif info.epoch == min_t then
            -- Only the single oldest commit gets the pure cold color.
            step = 0
          else
            local t = span > 0 and (info.epoch - min_t) / span or 1
            step = math.max(1, math.min(STEPS - 1, math.floor(t * STEPS + 0.5)))
          end
          vim.api.nvim_buf_set_extmark(bufnr, ns, i - 1, info.col_start, {
            end_col = info.col_end,
            hl_group = "FugitiveBlameAge" .. step,
            priority = 200,
          })
        end
      end

      define_blame_age_highlights()
      vim.api.nvim_create_autocmd("ColorScheme", { callback = define_blame_age_highlights })
      vim.api.nvim_create_autocmd("FileType", {
        pattern = "fugitiveblame",
        callback = function(args)
          apply_blame_age(args.buf)
          vim.keymap.set("n", "_", "~", { buffer = args.buf, remap = true, desc = "Reblame at previous revision" })
        end,
      })
    end

    -- Improve select line inside fugitive
    vim.api.nvim_create_autocmd("FileType", {
      pattern = { "fugitive", "git" },
      callback = function(args)
        vim.keymap.set("n", "<C-l>", function()
          local line = vim.api.nvim_get_current_line()
          if line:match("^Head: ") or line:match("^Rebase: ") or line:match("^Push: ") then
            vim.cmd("normal! _wwvg_") -- Select branch name
          elseif vim.bo[args.buf].filetype == "fugitive" then
            vim.cmd("normal! _wvg_") -- Skip status before file name
          elseif line:match("^[+-]") then
            vim.cmd("normal! _wvg_") -- Skip + or - character inside diff
          else
            vim.cmd("normal! _vg_")
          end
        end, { buffer = args.buf, desc = "Select line content inside fugitive/git buffer" })
      end,
    })

    -- <leader>gD on a commit inside :G (or a :G log / commit buffer) opens
    -- difftool from that commit to HEAD. Elsewhere it falls back to the global bind.
    local function commit_under_cursor()
      local line = vim.api.nvim_get_current_line()
      local sha = line:match("^commit (%x+)") -- :G log / commit object header
        or line:match("^(%x%x%x%x%x%x%x+)%s") -- :G Unpushed/Unpulled sections, --oneline logs
      if not sha then
        local word = vim.fn.expand("<cword>")
        sha = word:match("^%x%x%x%x%x%x%x+$")
      end
      if sha and git({ "rev-parse", "--verify", "--quiet", sha .. "^{commit}" }) then
        return sha
      end
    end

    vim.api.nvim_create_autocmd("FileType", {
      pattern = { "fugitive", "git" },
      callback = function(args)
        vim.keymap.set("n", "<leader>gD", function()
          local sha = commit_under_cursor()
          if sha then
            -- Diff from the commit's parent so the commit's own changes are included
            -- (root commit has no parent: use git's empty tree instead).
            local base = git({ "rev-parse", "--verify", "--quiet", sha .. "^" })
              or "4b825dc642cb6eb9a060e54bf8d69288fbee4904"
            if not git({ "diff", "--name-only", base, "HEAD" }) then
              return vim.notify("No changes between " .. sha .. "^ and HEAD", vim.log.levels.INFO)
            end
            vim.cmd("G difftool -y " .. base .. " HEAD")
          else
            vim.cmd("G difftool -y")
          end
        end, { buffer = args.buf, desc = ":Git difftool -y <commit under cursor>^ HEAD" })
      end,
    })

    vim.keymap.set("n", "<leader>grr", function()
      local branches = vim.api.nvim_exec2("!git -C \"%:h\" branch -r | grep -v 'HEAD' | grep -v 'main'",
      { output = true })
      if branches.output == nil then
        return print("No remote branch detected")
      else
        local branch_text, _ = branches.output:gsub(":!git[^\n]+", ""):gsub("%s+", " ")
        vim.cmd("silent !git -C \"%:h\" branch -d" .. branch_text .. " --remote")
      end
    end, { desc = "Git remove all remote branch tracking" })
  end,
}
