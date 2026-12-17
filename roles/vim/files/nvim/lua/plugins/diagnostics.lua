-- No marks for warnings in the sign column and the explorer: they are often
-- style warnings and crowd them. Underlines, virtual text and lists still show
-- them.
return {
  {
    "neovim/nvim-lspconfig",
    opts = function(_, opts)
      local severity = vim.diagnostic.severity
      opts.diagnostics.signs.severity = { severity.ERROR, severity.INFO, severity.HINT }
    end,
  },
  {
    "folke/snacks.nvim",
    opts = {
      picker = {
        sources = {
          explorer = {
            -- Snacks' own file format, without the severity of a file or
            -- folder that has warnings and nothing worse
            format = function(item, picker)
              local severity = item.severity
              if severity == vim.diagnostic.severity.WARN then
                item.severity = nil
              end
              local ret = Snacks.picker.format.file(item, picker)
              item.severity = severity
              return ret
            end,
          },
        },
      },
    },
  },
}
