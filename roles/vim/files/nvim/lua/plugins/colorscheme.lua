-- Material Darker, as in IntelliJ with the Material Theme UI plugin.
-- material.nvim gives the palette and the UI and plugin groups. The overrides
-- below copy the syntax colors of the IntelliJ scheme (Material Darker.icls).
-- IntelliJ shows all keywords in one color: it does not apply the scheme's
-- JAVA.* keys (MODIFIER, IF_ELSE, RETURN, NEW, THIS_SUPER and others), which
-- come from the Material Theme plugin.
local p = {
  bg = "#191A1C", -- TEXT background
  bg_alt = "#1A1A1A",
  cursor_line = "#1F2024",
  selection = "#353535",
  fg = "#EEFFFF",
  comment = "#616161",
  line_nr = "#424242",
  accent = "#FF9800",
  caret = "#FFCC00",
  red = "#F07178",
  error = "#FF5370",
  green = "#C3E88D",
  yellow = "#FFCB6B",
  blue = "#82AAFF",
  cyan = "#89DDFF",
  purple = "#C792EA",
  orange = "#F78C6C",
  todo = "#FFEB95",
}

local keyword = { fg = p.purple, italic = true }

local highlights = {
  -- Editor
  Normal = { fg = p.fg, bg = p.bg },
  NormalNC = { fg = p.fg, bg = p.bg },
  NormalFloat = { fg = p.fg, bg = p.bg },
  SignColumn = { bg = p.bg },
  CursorLine = { bg = p.cursor_line },
  CursorLineNr = { fg = p.comment },
  LineNr = { fg = p.line_nr },
  Cursor = { fg = p.bg, bg = p.caret },
  Visual = { bg = p.selection },
  Search = { fg = "#212C32", bg = "#F8E71C" },
  IncSearch = { fg = "#212121", bg = p.accent },
  CurSearch = { fg = "#212121", bg = p.accent },
  MatchParen = { bg = p.selection, bold = true, underline = true, sp = p.caret },
  Folded = { fg = "#F3F349", bg = p.bg_alt },
  Whitespace = { fg = p.comment },
  SpellBad = { undercurl = true, sp = p.todo },
  LspReferenceText = { bg = "#033E5D" },
  LspReferenceRead = { bg = "#033E5D" },
  LspReferenceWrite = { bg = "#4A4D50" },
  LspInlayHint = { fg = "#B0BEC5", bg = p.bg_alt },
  DiffAdd = { bg = "#264B33" },
  DiffChange = { bg = "#12404B" },
  DiffDelete = { bg = "#41454B" },
  DiffText = { bg = "#1B5E6E" },
  -- Diffview's side-by-side panes, red and green as in delta (see
  -- diffview.lua). The greens keep the hue of DiffAdd, the reds use the hue
  -- of p.red at a similar lightness. p.comment is too dark on them:
  -- DiffComment replaces it in the panes.
  DiffOldLine = { bg = "#5C2326" },
  DiffOldChange = { bg = "#3F181A" },
  DiffOldText = { bg = "#6B292C" },
  DiffNewChange = { bg = "#1D3A27" },
  DiffNewText = { bg = "#2B553A" },
  DiffFiller = { fg = p.line_nr },
  DiffComment = { fg = "#A8A8A8", italic = true },
  DapStoppedLine = { bg = "#264B33" },
  SnacksIndent = { fg = p.line_nr },
  SnacksIndentScope = { fg = p.accent },

  -- Diagnostics
  DiagnosticError = { fg = p.error },
  DiagnosticWarn = { fg = p.yellow },
  DiagnosticInfo = { fg = p.green },
  DiagnosticUnderlineError = { undercurl = true, sp = p.error },
  DiagnosticUnderlineWarn = { undercurl = true, sp = p.yellow },
  DiagnosticUnderlineInfo = { undercurl = true, sp = p.green },
  DiagnosticDeprecated = { fg = p.comment, strikethrough = true },

  -- Vim syntax groups (the fallback when no treesitter parser is active)
  Comment = { fg = p.comment, italic = true },
  Identifier = { fg = p.fg },
  Keyword = keyword,
  Statement = keyword,
  Conditional = keyword,
  Repeat = keyword,
  Exception = keyword,
  Include = keyword,
  StorageClass = keyword,
  Constant = { fg = p.orange },
  Number = { fg = p.orange },
  Boolean = { fg = p.orange },
  String = { fg = p.green },
  Character = { fg = p.green },
  Function = { fg = p.blue },
  Type = { fg = p.yellow },
  Typedef = { fg = p.yellow },
  Operator = { fg = p.cyan },
  Delimiter = { fg = p.cyan },
  Special = { fg = p.cyan },
  SpecialChar = { fg = p.cyan },
  Tag = { fg = p.red },
  Todo = { fg = p.todo, italic = true },

  -- Treesitter
  ["@comment"] = { link = "Comment" },
  ["@comment.documentation"] = { link = "Comment" },
  ["@comment.todo"] = { link = "Todo" },
  ["@variable"] = { fg = p.fg },
  ["@variable.builtin"] = { fg = p.error, italic = true },
  ["@variable.builtin.java"] = keyword, -- this
  ["@function.builtin.java"] = keyword, -- super
  ["@variable.parameter"] = { fg = p.orange },
  ["@variable.member"] = { fg = p.fg },
  ["@property"] = { fg = p.fg },
  ["@constant"] = { fg = p.orange },
  ["@constant.builtin"] = { fg = p.orange, italic = true }, -- null
  ["@constant.macro"] = { fg = p.orange },
  ["@boolean"] = { fg = p.orange },
  ["@number"] = { fg = p.orange },
  ["@number.float"] = { fg = p.orange },
  ["@string"] = { fg = p.green },
  ["@string.escape"] = { fg = p.cyan },
  ["@string.regexp"] = { fg = p.green },
  ["@string.special"] = { fg = p.cyan },
  ["@string.special.url"] = { fg = "#89DDF7", underline = true },
  ["@character"] = { fg = p.green },
  ["@function"] = { fg = p.blue },
  ["@function.call"] = { fg = p.blue },
  ["@function.builtin"] = { fg = p.blue, italic = true },
  ["@function.macro"] = { fg = p.blue },
  ["@function.method"] = { fg = p.blue },
  ["@function.method.call"] = { fg = p.blue },
  ["@constructor"] = { fg = p.yellow },
  ["@type"] = { fg = p.yellow },
  ["@type.builtin"] = keyword, -- Java primitives are keywords
  ["@type.definition"] = { fg = p.yellow },
  ["@attribute"] = { fg = p.purple }, -- annotations
  ["@attribute.builtin"] = { fg = p.purple },
  ["@module"] = { fg = p.fg },
  ["@label"] = { fg = p.fg, italic = true },
  ["@keyword"] = keyword,
  ["@keyword.function"] = keyword,
  ["@keyword.type"] = keyword,
  ["@keyword.coroutine"] = keyword,
  ["@keyword.operator"] = keyword,
  ["@keyword.return"] = keyword,
  ["@keyword.conditional"] = keyword,
  ["@keyword.conditional.ternary"] = { fg = p.cyan },
  ["@keyword.repeat"] = keyword,
  ["@keyword.exception"] = keyword,
  ["@keyword.import"] = keyword,
  ["@keyword.modifier"] = keyword,
  ["@keyword.directive"] = keyword,
  ["@operator"] = { fg = p.cyan },
  ["@punctuation"] = { fg = p.cyan },
  ["@punctuation.delimiter"] = { fg = p.cyan },
  ["@punctuation.bracket"] = { fg = p.cyan },
  ["@punctuation.special"] = { fg = p.cyan },
  ["@tag"] = { fg = p.red },
  ["@tag.builtin"] = { fg = p.red },
  ["@tag.delimiter"] = { fg = p.cyan },
  ["@tag.attribute"] = { fg = p.yellow, italic = true },
  ["@property.json"] = { fg = p.purple },
  ["@property.yaml"] = { fg = p.red },
  -- Plain, quoted and block scalars (see after/queries/yaml/highlights.scm)
  ["@string.plain.yaml"] = { fg = p.fg },
  ["@string.block.yaml"] = { fg = p.cyan },

  -- Markdown
  ["@markup.heading"] = { fg = p.green },
  ["@markup.strong"] = { fg = p.red, bold = true },
  ["@markup.italic"] = { fg = p.red, italic = true },
  ["@markup.strikethrough"] = { strikethrough = true },
  ["@markup.raw"] = { fg = p.purple, italic = true },
  ["@markup.raw.block"] = { fg = p.purple },
  ["@markup.quote"] = { fg = p.blue, italic = true },
  ["@markup.list"] = { fg = p.error, italic = true },
  ["@markup.link"] = { fg = p.yellow },
  ["@markup.link.label"] = { fg = p.red, underline = true },
  ["@markup.link.url"] = { fg = p.orange },

  -- LSP semantic tokens (jdtls, Kotlin)
  ["@lsp.type.class"] = { fg = p.yellow },
  ["@lsp.type.record"] = { fg = p.yellow },
  ["@lsp.type.enum"] = { fg = p.yellow },
  ["@lsp.type.interface"] = { fg = p.green, italic = true },
  ["@lsp.typemod.class.abstract"] = { fg = p.green },
  -- jdtls marks constructor calls and declarations with the class name. The
  -- scheme gives constructors no color: IntelliJ uses the function color.
  ["@lsp.typemod.class.constructor"] = { fg = p.blue },
  ["@lsp.typemod.record.constructor"] = { fg = p.blue },
  ["@lsp.type.typeParameter"] = { fg = p.orange },
  ["@lsp.type.parameter"] = { fg = p.orange },
  ["@lsp.type.annotation"] = { fg = p.purple },
  ["@lsp.type.annotationMember"] = { fg = p.orange },
  ["@lsp.type.modifier"] = keyword,
  ["@lsp.type.keyword"] = keyword,
  ["@lsp.type.namespace"] = { fg = p.fg },
  ["@lsp.type.property"] = { fg = p.fg },
  ["@lsp.type.variable"] = { fg = p.fg },
  ["@lsp.type.enumMember"] = { fg = p.fg, bold = true, italic = true },
  ["@lsp.typemod.property.static"] = { fg = p.fg, italic = true },
  ["@lsp.typemod.property.readonly"] = { fg = p.fg, bold = true, italic = true },
  ["@lsp.typemod.method.static"] = { fg = p.blue, italic = true },
  ["@lsp.mod.deprecated"] = { strikethrough = true },
  -- ansiblels marks YAML keys as these types; IntelliJ shows all keys red.
  -- The groups also apply to filetype yaml.ansible.
  ["@lsp.type.property.yaml"] = { fg = p.red },
  ["@lsp.type.keyword.yaml"] = { fg = p.red },
  ["@lsp.type.class.yaml"] = { fg = p.red },
  ["@lsp.type.method.yaml"] = { fg = p.red },
}

-- Semantic tokens that IntelliJ colors in another way, by filetype. Each
-- function returns the highlight group for the token, or nil.
---@type table<string, fun(buf: integer, token: STTokenRange): string?>
local token_overrides = {
  -- jdtls marks var as the type it infers; IntelliJ shows it as a keyword
  java = function(buf, token)
    local text = vim.api.nvim_buf_get_text(buf, token.line, token.start_col, token.line, token.end_col, {})
    if text[1] == "var" then
      return "@keyword.java"
    end
  end,
  -- kotlin-lsp marks a val or var constructor parameter as a parameter;
  -- IntelliJ shows it as the property it declares
  kotlin = function(buf, token)
    if token.type ~= "parameter" or not token.modifiers.declaration then
      return
    end
    local node = vim.treesitter.get_node({ bufnr = buf, pos = { token.line, token.start_col } })
    local param = node and node:parent()
    if not param or param:type() ~= "class_parameter" then
      return
    end
    for child in param:iter_children() do
      if child:type() == "binding_pattern_kind" then
        return "@property.kotlin"
      end
    end
  end,
}

return {
  {
    "marko-cerovac/material.nvim",
    lazy = false,
    priority = 1000,
    init = function()
      vim.g.material_style = "darker"
      vim.api.nvim_create_autocmd("LspTokenUpdate", {
        callback = function(args)
          local token = args.data.token
          local override = token_overrides[vim.bo[args.buf].filetype]
          local group = override and override(args.buf, token)
          if group then
            vim.lsp.semantic_tokens.highlight_token(token, args.buf, args.data.client_id, group)
          end
        end,
      })
    end,
    opts = {
      plugins = {
        "blink",
        "dap",
        "flash",
        "gitsigns",
        "mini",
        "neotest",
        "noice",
        "trouble",
        "which-key",
      },
      custom_colors = function(colors)
        colors.editor.bg = p.bg
        colors.editor.fg = p.fg
        colors.editor.selection = p.selection
        colors.editor.line_numbers = p.line_nr
        colors.syntax.comments = p.comment
        colors.backgrounds.cursor_line = p.cursor_line
        for _, key in ipairs({ "sidebars", "floating_windows", "non_current_windows", "bg_blend" }) do
          colors.backgrounds[key] = p.bg
        end
        -- Gutter marks for changed lines
        colors.git.modified = p.yellow
      end,
      custom_highlights = highlights,
    },
  },
  { "LazyVim/LazyVim", opts = { colorscheme = "material" } },
}
