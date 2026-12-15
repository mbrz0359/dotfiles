-- Show the tabline when there is more than one buffer or more than one tab.
-- Bufferline's own toggle counts only buffers, so with one buffer it hides the
-- tab numbers at the right.
local function update_showtabline()
  local many = #vim.fn.getbufinfo({ buflisted = 1 }) > 1 or vim.fn.tabpagenr("$") > 1
  local status = many and 2 or 0
  if vim.o.showtabline ~= status then
    vim.o.showtabline = status
  end
end

return {
  {
    "akinsho/bufferline.nvim",
    opts = {
      options = { auto_toggle_bufferline = false },
    },
    init = function()
      vim.api.nvim_create_autocmd({ "VimEnter", "BufAdd", "BufDelete", "TabNew", "TabClosed", "TabEnter" }, {
        group = vim.api.nvim_create_augroup("bufferline_showtabline", { clear = true }),
        -- Scheduled: on BufDelete the buffer is still listed.
        callback = function()
          vim.schedule(update_showtabline)
        end,
      })
    end,
  },
}
