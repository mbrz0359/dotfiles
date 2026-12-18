-- Material Darker, as in IntelliJ with the Material Theme UI plugin.
-- material.nvim gives the palette and the UI and plugin groups. The colors and
-- overrides below change only what the IntelliJ scheme (Material Darker.icls)
-- shows in another way; the other groups are material.nvim's, see
-- material/highlights/init.lua. IntelliJ shows all keywords in one color: it
-- does not apply the scheme's JAVA.* keys (MODIFIER, IF_ELSE, RETURN, NEW,
-- THIS_SUPER and others), which come from the Material Theme plugin.

-- Links to Keyword, for groups that material.nvim gives another color
local keyword = { link = "Keyword" }

---@param c table material.nvim's colors, after custom_colors
local function highlights(c)
  local m, e, s = c.main, c.editor, c.syntax
  local todo = "#FFEB95"
  return {
    -- Editor
    SignColumn = { bg = e.bg },
    Cursor = { fg = e.bg, bg = e.cursor }, -- as cursor_foreground in the terminals
    CursorLineNr = { fg = s.comments },
    Search = { fg = "#212C32", bg = "#F8E71C" },
    IncSearch = { fg = "#212121", bg = e.accent },
    CurSearch = { link = "IncSearch" },
    YankHighlight = { bg = "#32593D" }, -- IdeaVim highlightedyank (Darcula search result)
    MatchParen = { bg = e.selection, bold = true, underline = true, sp = e.cursor },
    Folded = { fg = "#F3F349", bg = e.bg_alt },
    Whitespace = { fg = s.comments },
    SpellBad = { undercurl = true, sp = todo },
    LspReferenceText = { bg = "#033E5D" },
    LspReferenceWrite = { bg = "#4A4D50" },
    LspInlayHint = { fg = "#B0BEC5", bg = e.bg_alt },
    DiffAdd = { bg = "#264B33" },
    DiffChange = { bg = "#12404B" },
    DiffDelete = { bg = "#41454B" },
    DiffText = { bg = "#1B5E6E" },
    -- Diffview's side-by-side panes, red and green as in delta (see
    -- diffview.lua). The greens keep the hue of DiffAdd, the reds use the hue
    -- of main.red at a similar lightness. The comment color is too dark on
    -- them: DiffComment replaces it in the panes.
    DiffOldLine = { bg = "#5C2326" },
    DiffOldChange = { bg = "#3F181A" },
    DiffOldText = { bg = "#6B292C" },
    DiffNewChange = { bg = "#1D3A27" },
    DiffNewText = { bg = "#2B553A" },
    DiffFiller = { fg = e.line_numbers },
    DiffComment = { fg = "#A8A8A8", italic = true },
    -- The line numbers and the rows after the last line of a deleted file,
    -- whose window has a red Normal: they have no background of their own and
    -- would be red too. LazyVim shows no ~ in the rows (fillchars eob).
    DiffDeletedLineNr = { fg = e.line_numbers, bg = e.bg },
    DiffDeletedCursorLineNr = { fg = s.comments, bg = e.bg },
    DiffDeletedEndOfBuffer = { bg = e.bg },
    DapStoppedLine = { bg = "#264B33" },
    SnacksIndent = { fg = e.line_numbers },
    SnacksIndentScope = { fg = e.accent },

    -- Diagnostics
    DiagnosticInfo = { fg = m.green },
    DiagnosticUnderlineInfo = { undercurl = true, sp = m.green },
    DiagnosticDeprecated = { fg = s.comments, strikethrough = true },

    -- Vim syntax groups (the fallback when no treesitter parser is active)
    Statement = keyword,
    Exception = keyword,
    Include = keyword,
    StorageClass = keyword,
    Structure = keyword,
    Constant = { fg = m.orange },
    Character = { fg = m.green },
    Typedef = { fg = m.yellow },
    SpecialChar = { fg = m.cyan },
    Todo = { fg = todo, italic = true },

    -- Treesitter
    ["@comment.todo"] = { link = "Todo" },
    ["@variable.builtin"] = { fg = c.lsp.error, italic = true },
    ["@variable.builtin.java"] = keyword, -- this
    ["@function.builtin.java"] = keyword, -- super
    ["@variable.parameter"] = { fg = m.orange },
    ["@variable.member"] = { fg = e.fg },
    ["@property"] = { fg = e.fg },
    ["@constant"] = { fg = m.orange },
    ["@constant.builtin"] = { fg = m.orange, italic = true }, -- null
    ["@constant.macro"] = { fg = m.orange },
    ["@string.escape"] = { fg = m.cyan },
    ["@string.regexp"] = { fg = m.green },
    ["@string.special"] = { fg = m.cyan },
    ["@string.special.url"] = { fg = "#89DDF7", underline = true },
    ["@function.builtin"] = { fg = m.blue, italic = true },
    ["@constructor"] = { fg = m.yellow },
    ["@type.builtin"] = keyword, -- Java primitives are keywords
    ["@type.definition"] = { link = "@type" },
    ["@attribute"] = { fg = m.purple }, -- annotations
    ["@attribute.builtin"] = { link = "@attribute" },
    ["@module"] = { fg = e.fg },
    ["@label"] = { fg = e.fg, italic = true },
    ["@keyword.directive"] = keyword,
    ["@keyword.conditional.ternary"] = { fg = m.cyan },
    ["@tag.builtin"] = { link = "@tag" },
    ["@tag.attribute"] = { fg = m.yellow, italic = true },
    ["@property.json"] = { fg = m.purple },
    ["@property.yaml"] = { fg = m.red },
    -- Plain, quoted and block scalars (see after/queries/yaml/highlights.scm)
    ["@string.plain.yaml"] = { fg = e.fg },
    ["@string.block.yaml"] = { fg = m.cyan },

    -- Markdown
    ["@markup.heading"] = { fg = m.green },
    ["@markup.strong"] = { fg = m.red, bold = true },
    ["@markup.italic"] = { fg = m.red, italic = true },
    ["@markup.raw"] = { fg = m.purple, italic = true },
    ["@markup.raw.block"] = { fg = m.purple },
    ["@markup.quote"] = { fg = m.blue, italic = true },
    ["@markup.list"] = { fg = c.lsp.error, italic = true },
    ["@markup.link"] = { fg = m.yellow },
    ["@markup.link.label"] = { fg = m.red, underline = true },
    ["@markup.link.url"] = { fg = m.orange },
    -- Hugo admonition shortcodes (see markdown.lua), in the colors of the rendered docs
    HugoAdmonInfo = { fg = m.blue },
    HugoAdmonImportant = { fg = m.red },
    HugoAdmonCaution = { fg = m.orange },

    -- LSP semantic tokens (jdtls, Kotlin)
    ["@lsp.type.record"] = { link = "@type" },
    ["@lsp.type.interface"] = { fg = m.green, italic = true },
    ["@lsp.typemod.class.abstract"] = { fg = m.green },
    -- jdtls marks constructor calls and declarations with the class name. The
    -- scheme gives constructors no color: IntelliJ uses the function color.
    ["@lsp.typemod.class.constructor"] = { link = "Function" },
    ["@lsp.typemod.record.constructor"] = { link = "Function" },
    ["@lsp.type.typeParameter"] = { fg = m.orange },
    ["@lsp.type.annotation"] = { link = "@attribute" },
    ["@lsp.type.annotationMember"] = { fg = m.orange },
    ["@lsp.type.modifier"] = keyword,
    ["@lsp.type.enumMember"] = { fg = e.fg, bold = true, italic = true },
    ["@lsp.typemod.property.static"] = { fg = e.fg, italic = true },
    ["@lsp.typemod.property.readonly"] = { fg = e.fg, bold = true, italic = true },
    ["@lsp.typemod.method.static"] = { fg = m.blue, italic = true },
    ["@lsp.mod.deprecated"] = { strikethrough = true },
    -- ansiblels marks YAML keys as these types; IntelliJ shows all keys red.
    -- The groups also apply to filetype yaml.ansible.
    ["@lsp.type.property.yaml"] = { fg = m.red },
    ["@lsp.type.keyword.yaml"] = { fg = m.red },
    ["@lsp.type.class.yaml"] = { fg = m.red },
    ["@lsp.type.method.yaml"] = { fg = m.red },
  }
end

-- jdtls token types that name a type
local java_types = { class = true, interface = true, enum = true, record = true, type = true, typeParameter = true }

-- Semantic tokens that IntelliJ colors in another way, by filetype. Each
-- function returns the highlight group for the token, or nil.
---@type table<string, fun(buf: integer, token: STTokenRange): string?>
local token_overrides = {
  -- jdtls marks var as the type it infers; IntelliJ shows it as a keyword.
  -- No type can have the name var, but a variable or method can.
  java = function(buf, token)
    if not java_types[token.type] or token.end_col - token.start_col ~= 3 then
      return
    end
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
    local parser = vim.treesitter.get_parser(buf, "kotlin", { error = false })
    if not parser then
      return
    end
    -- The highlighter parses in the background, so the tree can be older than
    -- the token. This parse does nothing when the tree is current.
    parser:parse({ token.line, token.line + 1 })
    local node = parser:named_node_for_range({ token.line, token.start_col, token.line, token.start_col })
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
        group = vim.api.nvim_create_augroup("intellij_token_overrides", { clear = true }),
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
        "noice",
        "trouble",
        "which-key",
      },
      styles = { comments = { italic = true }, keywords = { italic = true } },
      -- material.nvim derives the syntax and background colors before it
      -- calls this function, so it sets them again
      custom_colors = function(colors)
        local m, e, s = colors.main, colors.editor, colors.syntax
        e.bg = "#191A1C" -- TEXT background
        e.fg = m.white
        e.selection = "#353535"
        s.comments = "#616161"
        s.variable = e.fg
        s.field = e.fg
        s.type = m.yellow
        for _, key in ipairs({ "sidebars", "floating_windows", "non_current_windows", "bg_blend" }) do
          colors.backgrounds[key] = e.bg
        end
        colors.backgrounds.cursor_line = "#1F2024"
        -- Gutter marks for changed lines
        colors.git.modified = m.yellow
      end,
      custom_highlights = highlights,
    },
  },
  { "LazyVim/LazyVim", opts = { colorscheme = "material" } },
  -- LazyVim's default colorschemes, which material replaces
  { "folke/tokyonight.nvim", enabled = false },
  { "catppuccin/nvim", name = "catppuccin", enabled = false },
}
