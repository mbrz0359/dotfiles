-- Hugo admonition shortcodes ({{< x-admon-info >}} ... {{< /x-admon-info >}}, any prefix before "admon-"),
-- rendered like render-markdown's GitHub callouts: a title in place of the opener, a bar on the body lines.
-- The colors (colorscheme.lua) are those of the rendered docs.
local admon_kinds = {
  info = { title = "󰋽 Info", hl = "HugoAdmonInfo" },
  important = { title = "󰅾 Important", hl = "HugoAdmonImportant" },
  caution = { title = "󰳦 Caution", hl = "HugoAdmonCaution" },
}
local admon_fallback = { hl = "RenderMarkdownQuote" }

-- Returns the kind of an admonition opener or closer line, and whether it is the closer
local function shortcode(line)
  local closing, kind = line:match("^%s*{{<%s*(/?)[%w-]-admon%-([%w-]+)%s*>}}%s*$")
  return kind, closing == "/"
end

-- The opener and the closer show their raw text when the cursor is on them (conceal = true).
local function admon_marks(ctx)
  local marks = {}
  local first, _, last = ctx.root:range()
  local lines = vim.api.nvim_buf_get_lines(ctx.buf, first, last + 1, false)
  local open
  for i, line in ipairs(lines) do
    local row = first + i - 1
    local kind, closing = shortcode(line)
    if kind and not closing then
      open = admon_kinds[kind] or vim.tbl_extend("force", admon_fallback, { title = kind })
      marks[#marks + 1] = {
        conceal = true,
        start_row = row,
        start_col = 0,
        opts = {
          end_col = #line,
          conceal = "",
          virt_text = { { "▋ " .. open.title, open.hl } },
          virt_text_pos = "inline",
        },
      }
    elseif kind and open then
      marks[#marks + 1] = {
        conceal = true,
        start_row = row,
        start_col = 0,
        opts = { end_col = #line, conceal = "", virt_text = { { "▋", open.hl } }, virt_text_pos = "inline" },
      }
      open = nil
    elseif open then
      marks[#marks + 1] = {
        conceal = false,
        start_row = row,
        start_col = 0,
        opts = { virt_text = { { "▋ ", open.hl } }, virt_text_pos = "inline" },
      }
    end
  end
  return marks
end

return {
  -- No diagnostics in Markdown: there, most are style warnings from markdownlint.
  -- In init, so that the autocmd also catches a file opened at startup.
  {
    "neovim/nvim-lspconfig",
    init = function()
      vim.api.nvim_create_autocmd("FileType", {
        group = vim.api.nvim_create_augroup("markdown_no_diagnostics", { clear = true }),
        pattern = "markdown",
        callback = function(ev)
          vim.diagnostic.enable(false, { bufnr = ev.buf })
        end,
      })
    end,
  },
  {
    "MeanderingProgrammer/render-markdown.nvim",
    opts = {
      -- The default ("hide") conceals the closing fence line, and with it the diagram
      -- image that Snacks attaches to that line: the image shows only with the cursor there.
      code = { border = "thin" },
      custom_handlers = {
        markdown = { extends = true, parse = admon_marks },
      },
    },
  },
}
