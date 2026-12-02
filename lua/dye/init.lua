local M = {}

local config = {
  default = nil, -- theme used until the user picks one with :Dye
  keymap = nil, -- e.g. "<leader>tp"; maps it in normal mode to :Dye
}

local state_file = vim.fn.stdpath("data") .. "/dye.json"
local failed = {} -- themes that already errored, so we only notify once each
local popup_win = nil

local function notify(msg, level)
  vim.notify("dye.nvim: " .. msg, level or vim.log.levels.INFO)
end

-- Apply a colorscheme. If it errors, notify (once per theme) and put the
-- previous theme back, since a broken theme may have half-applied itself.
local function apply(name)
  local prev_name, prev_bg = vim.g.colors_name, vim.o.background
  local ok, err = pcall(vim.cmd.colorscheme, name)
  if ok then
    return true
  end
  if not failed[name] then
    failed[name] = true
    notify(("failed to load %q: %s"):format(name, err), vim.log.levels.ERROR)
  end
  vim.o.background = prev_bg
  pcall(vim.cmd.colorscheme, prev_name or "default")
  return false
end

-- Installed themes: everything on the runtimepath, plus themes of plugins that
-- lazy.nvim has installed but not loaded yet.
local function list_themes()
  local seen, themes = {}, {}
  local function add(name)
    if not seen[name] then
      seen[name] = true
      table.insert(themes, name)
    end
  end

  for _, name in ipairs(vim.fn.getcompletion("", "color")) do
    add(name)
  end

  local ok, lazy_config = pcall(require, "lazy.core.config")
  if ok and lazy_config.options and lazy_config.options.root then
    for _, file in ipairs(vim.fn.globpath(lazy_config.options.root, "*/colors/*", false, true)) do
      local ext = vim.fn.fnamemodify(file, ":e")
      if ext == "vim" or ext == "lua" then
        add(vim.fn.fnamemodify(file, ":t:r"))
      end
    end
  end

  table.sort(themes)
  return themes
end

local function save(name)
  local data = vim.json.encode({ colorscheme = name, background = vim.o.background })
  vim.fn.mkdir(vim.fn.fnamemodify(state_file, ":h"), "p")
  vim.fn.writefile({ data }, state_file)
end

local function load()
  if vim.fn.filereadable(state_file) == 0 then
    return nil
  end
  local ok, data = pcall(vim.json.decode, table.concat(vim.fn.readfile(state_file), "\n"))
  if ok and type(data) == "table" and type(data.colorscheme) == "string" then
    return data
  end
end

function M.setup(opts)
  config = vim.tbl_extend("force", config, opts or {})

  if config.keymap then
    vim.keymap.set("n", config.keymap, "<cmd>Dye<cr>", { desc = "Dye: pick colorscheme" })
  end

  local saved = load()
  if saved then
    if vim.tbl_contains(list_themes(), saved.colorscheme) then
      if saved.background then
        vim.o.background = saved.background
      end
      apply(saved.colorscheme)
      return
    end
    notify(("saved theme %q is not installed, using default"):format(saved.colorscheme), vim.log.levels.WARN)
  end

  if config.default then
    apply(config.default)
  end
end

function M.open()
  if popup_win and vim.api.nvim_win_is_valid(popup_win) then
    vim.api.nvim_set_current_win(popup_win)
    return
  end

  local themes = list_themes()
  if #themes == 0 then
    notify("no colorschemes found", vim.log.levels.WARN)
    return
  end

  local orig = { name = vim.g.colors_name, background = vim.o.background }
  local previewed = orig.name -- last theme that applied successfully

  local buf = vim.api.nvim_create_buf(false, true)
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, themes)
  vim.bo[buf].modifiable = false
  vim.bo[buf].bufhidden = "wipe"
  vim.bo[buf].filetype = "dye"

  local longest = 0
  for _, name in ipairs(themes) do
    longest = math.max(longest, #name)
  end
  local width = math.min(math.max(longest + 4, 30), vim.o.columns - 4)
  local height = math.max(math.min(#themes, math.floor(vim.o.lines * 0.6)), 1)

  local win = vim.api.nvim_open_win(buf, true, {
    relative = "editor",
    width = width,
    height = height,
    row = math.floor((vim.o.lines - height) / 2) - 1,
    col = math.floor((vim.o.columns - width) / 2),
    style = "minimal",
    border = "rounded",
    title = " Dye ",
    title_pos = "center",
  })
  popup_win = win
  vim.wo[win].cursorline = true

  for i, name in ipairs(themes) do
    if name == orig.name then
      vim.api.nvim_win_set_cursor(win, { i, 0 })
      break
    end
  end

  local function preview()
    local name = vim.api.nvim_get_current_line()
    if name ~= previewed and apply(name) then
      previewed = name
    end
  end

  local group = vim.api.nvim_create_augroup("dye_popup", { clear = true })
  local done = false

  local function finish(keep)
    if done then
      return
    end
    done = true
    popup_win = nil
    vim.api.nvim_del_augroup_by_id(group)

    if keep then
      preview() -- make sure the line under the cursor is what we save
      if previewed then
        save(previewed)
      end
    else
      vim.o.background = orig.background
      if orig.name then
        apply(orig.name)
      else
        vim.cmd.colorscheme("default")
      end
    end

    if vim.api.nvim_win_is_valid(win) then
      vim.api.nvim_win_close(win, true)
    end
  end

  vim.api.nvim_create_autocmd("CursorMoved", { group = group, buffer = buf, callback = preview })

  -- Leaving or closing the popup any other way (:q, <C-w>w, ...) is a cancel.
  -- Scheduled because a window can't be closed from inside these events.
  vim.api.nvim_create_autocmd({ "WinLeave", "BufLeave" }, {
    group = group,
    buffer = buf,
    callback = function()
      vim.schedule(function()
        finish(false)
      end)
    end,
  })

  local function map(lhs, fn)
    vim.keymap.set("n", lhs, fn, { buffer = buf, nowait = true, silent = true })
  end
  map("<CR>", function()
    finish(true)
  end)
  map("<Esc>", function()
    finish(false)
  end)
  map("q", function()
    finish(false)
  end)
end

return M
