-- Connects Claude Code to nvim (selection, diffs, diagnostics). The extra
-- loads it on its keys only; load it at start-up, so that its server runs and
-- Claude started in a Ghostty split or tab can connect with /ide.
-- Claude started here turns off its jdtls plugin. Its jdtls and nvim's build
-- the same project into the same files, rebuild on each other's writes and
-- make nvim unresponsive. Claude gets the Java diagnostics from nvim instead.
local settings = vim.json.encode({ enabledPlugins = { ["jdtls-lsp@claude-plugins-official"] = false } })

-- The file and lines of the selection (in normal mode, the cursor line), and
-- leaves visual mode. A Diffview pane that shows the index or a commit has a
-- diffview:// buffer, which Claude can't open: this gives the real file. Its
-- lines can differ from the file's when the working tree has changed since.
-- The old side has no file: its lines are not the file's.
---@return string? path, integer first, integer last
local function selected_lines()
  local first, last = vim.fn.line("v"), vim.fn.line(".")
  if first > last then
    first, last = last, first
  end
  vim.cmd("normal! \27")
  local name = vim.api.nvim_buf_get_name(0)
  if not name:match("^diffview://") then
    return (name ~= "" and vim.bo.buftype == "") and name or nil, first, last
  end
  local view = require("diffview.lib").get_current_view()
  local layout = view and view.cur_layout
  for _, win in ipairs(layout and layout.windows or {}) do
    if win.file and win.file.bufnr == vim.api.nvim_get_current_buf() and win.file.symbol ~= "a" then
      return win.file.absolute_path, first, last
    end
  end
  return nil, first, last
end

local function not_a_file()
  Snacks.notify.warn("Not a file: use the new side of the diff")
end

-- The extra's <leader>as, which sends the file and lines, also in Diffview
local function send_lines()
  if not vim.api.nvim_buf_get_name(0):match("^diffview://") then
    return vim.cmd("ClaudeCodeSend")
  end
  local path, first, last = selected_lines()
  if not path then
    return not_a_file()
  end
  require("claudecode").send_at_mention(path, first - 1, last - 1, "ClaudeCodeSend")
end

-- Asks for a prompt and sends it to Claude with the file and lines. It writes
-- to the terminal, not through an Ex command, so the prompt needs no escaping.
-- Claude queues prompts that come while it works.
local function prompt_lines()
  local path, first, last = selected_lines()
  if not path then
    return not_a_file()
  end
  path = vim.fn.fnamemodify(path, ":.")
  local where = first == last and ("%s line %d"):format(path, first) or ("%s lines %d-%d"):format(path, first, last)
  vim.ui.input({ prompt = "Claude (" .. where .. "): " }, function(text)
    if text and text ~= "" then
      require("claudecode.terminal").send_to_terminal(("In %s: %s"):format(where, text))
    end
  end)
end

return {
  {
    "coder/claudecode.nvim",
    event = "VeryLazy",
    opts = {
      terminal_cmd = "claude --settings " .. vim.fn.shellescape(settings),
    },
    keys = {
      { "<leader>ap", prompt_lines, mode = { "n", "x" }, desc = "Prompt about Lines" },
      { "<leader>as", send_lines, mode = "v", desc = "Send to Claude" },
      -- The extra adds this for other file explorers, not LazyVim's default
      {
        "<leader>as",
        "<cmd>ClaudeCodeTreeAdd<cr>",
        desc = "Add file",
        ft = "snacks_picker_list",
      },
    },
  },
}
