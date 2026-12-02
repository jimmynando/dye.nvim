# dye.nvim

A tiny colorscheme picker for Neovim. `:Dye` opens a popup with all installed
colorschemes, previews each one live as you move through the list, and remembers
your pick across restarts.

- No dependencies, pure Lua
- Finds lazy-loaded themes installed with [lazy.nvim](https://github.com/folke/lazy.nvim)
- Requires Neovim 0.10+

## Install

With lazy.nvim:

```lua
{
  "your-user/dye.nvim",
  lazy = false,    -- load at startup so the saved theme is applied right away
  priority = 1000, -- load before other plugins, like a regular colorscheme
  opts = {
    default = "tokyonight", -- used until you pick a theme with :Dye
    keymap = "<leader>tp",
  },
}
```

Remove your own `vim.cmd.colorscheme(...)` line from your config and put that
theme in `default` instead. Otherwise it will override the theme you picked.

## Config

```lua
require("dye").setup({
  default = nil, -- theme used until the user picks one with :Dye
  keymap = nil,  -- e.g. "<leader>tp"; when set, maps it in normal mode to :Dye
})
```

The plugin sets no keymaps unless `keymap` is given.

## Usage

Run `:Dye`, or press your `keymap`.

| Key                     | Action                                      |
| ----------------------- | ------------------------------------------- |
| `j` / `k` / arrows      | Move and preview the theme under the cursor |
| `<CR>`                  | Keep the theme, save it, close              |
| `<Esc>` / `q`           | Restore the previous theme, close           |

Closing the popup any other way (`:q`, switching windows) also restores the
previous theme.

Your pick is saved together with `background` in `stdpath("data")/dye.json`
(usually `~/.local/share/nvim/dye.json`). If the saved theme is uninstalled
later, dye.nvim falls back to `default` and shows a warning.
