-- Connects Claude Code to nvim (selection, diffs, diagnostics). The extra
-- loads it on its keys only; load it at start-up, so that its server runs and
-- Claude started in a zellij pane can connect with /ide.
-- Claude started here turns off its jdtls plugin. Its jdtls and nvim's build
-- the same project into the same files, rebuild on each other's writes and
-- make nvim unresponsive. Claude gets the Java diagnostics from nvim instead.
local settings = vim.json.encode({ enabledPlugins = { ["jdtls-lsp@claude-plugins-official"] = false } })

-- Asks for a prompt and sends it to Claude with the file and lines of the
-- selection (in normal mode, the cursor line), e.g. from Diffview's working
-- tree pane. It writes to the terminal, not through an Ex command, so the
-- prompt needs no escaping. Claude queues prompts that come while it works.
local function prompt_lines()
  local first, last = vim.fn.line("v"), vim.fn.line(".")
  if first > last then
    first, last = last, first
  end
  local path = vim.fn.expand("%:.")
  if path == "" or vim.bo.buftype ~= "" or path:match("^%a+://") then
    Snacks.notify.warn("Not a file: use the working tree pane")
    return
  end
  vim.cmd("normal! \27") -- leave visual mode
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
