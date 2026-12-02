-- Only defines the :Dye command; the real work lives in lua/dye/init.lua and
-- is loaded on first use.
if vim.g.loaded_dye then
  return
end
vim.g.loaded_dye = true

vim.api.nvim_create_user_command("Dye", function()
  require("dye").open()
end, { desc = "Pick a colorscheme with live preview" })
