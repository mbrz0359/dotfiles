-- The parts of a review that the GitHub and local backends share: the
-- floats, the signs, and the picker of all threads.
local M = {}

M.NO_PENDING = "No pending comment of yours here"

---@class review.FloatOpts
---@field title string
---@field footer string
---@field text? string[]
---@field size? number the width and height, as a part of the editor
---@field keys table<string, any> Snacks.win keys

-- Opens a markdown float to write in and puts the cursor in it
---@param opts review.FloatOpts
function M.float(opts)
  local size = opts.size or 0.6
  local win = Snacks.win({
    title = " " .. opts.title .. " ",
    footer = " " .. opts.footer .. " ",
    text = opts.text,
    width = size,
    height = opts.size or 0.3,
    border = "rounded",
    bo = { filetype = "markdown" },
    wo = { wrap = true, linebreak = true },
    keys = vim.tbl_extend("force", { q = "close" }, opts.keys),
  })
  vim.api.nvim_set_current_win(win.win)
  return win
end

-- The text of the float, without the blank lines around it
---@param win table Snacks.win
function M.text(win)
  return vim.trim(table.concat(vim.api.nvim_buf_get_lines(win.buf, 0, -1, false), "\n"))
end

-- Opens a float to write a comment, and calls submit with its text on <C-s>.
-- With text, the float starts with it, in normal mode.
---@param title string
---@param submit fun(body: string)
---@param text? string
function M.edit_comment(title, submit, text)
  M.float({
    title = title,
    footer = "<C-s> save to pending review · q cancel",
    text = text and vim.split(text:gsub("\r", ""), "\n") or nil,
    keys = {
      submit = {
        "<C-s>",
        function(self)
          local body = M.text(self)
          vim.cmd.stopinsert()
          self:close()
          if body ~= "" then
            submit(body)
          end
        end,
        mode = { "n", "i" },
      },
    },
  })
  if not text then
    vim.cmd.startinsert()
  end
end

---@class review.ShownComment
---@field author string
---@field state string such as a date, "pending" or "sent to Claude"
---@field body string

-- The comments as markdown, with a rule after each
---@param comments review.ShownComment[]
---@return string[]
function M.comments_md(comments)
  local md = {}
  for _, c in ipairs(comments) do
    vim.list_extend(md, { ("**%s** · %s"):format(c.author, c.state), "" })
    vim.list_extend(md, vim.split(c.body:gsub("\r", ""), "\n"))
    vim.list_extend(md, { "", "---", "" })
  end
  return md
end

-- Shows the comments in a float, or a message when there are none
---@param comments review.ShownComment[]
---@param title string
function M.show(comments, title)
  if #comments == 0 then
    vim.notify("No comment on this line", vim.log.levels.INFO)
    return
  end
  Snacks.win({
    text = M.comments_md(comments),
    title = " " .. title .. " ",
    width = 0.6,
    height = 0.5,
    border = "rounded",
    bo = { filetype = "markdown" },
    wo = { wrap = true, linebreak = true, conceallevel = 2 },
    keys = { q = "close" },
  })
end

-- The text on one line, cut to width characters
---@param body string
---@param width integer
---@return string
function M.one_line(body, width)
  return vim.fn.strcharpart((body:gsub("%s+", " ")), 0, width)
end

---@class review.Mark
---@field line integer
---@field count integer the comments in the thread
---@field author string of the first comment
---@field body string of the first comment
---@field pending boolean

-- Shows a sign and the first comment of each thread as virtual text
---@param buf integer
---@param ns integer
---@param marks review.Mark[]
function M.decorate(buf, ns, marks)
  vim.api.nvim_buf_clear_namespace(buf, ns, 0, -1)
  local count = vim.api.nvim_buf_line_count(buf)
  for _, m in ipairs(marks) do
    if m.line >= 1 and m.line <= count then
      local text = ("💬 %d · %s: %s"):format(m.count, m.author, M.one_line(m.body, 60))
      vim.api.nvim_buf_set_extmark(buf, ns, m.line - 1, 0, {
        sign_text = "💬",
        sign_hl_group = m.pending and "DiagnosticWarn" or "DiagnosticInfo",
        virt_text = { { text .. (m.pending and " (pending)" or ""), "Comment" } },
        virt_text_pos = "eol",
      })
    end
  end
end

---@class review.PickItem
---@field text string what the picker matches
---@field where string the file and lines
---@field summary string
---@field pending boolean
---@field preview {text: string, ft: string, loc: false}

-- Lists all the threads of the review. <CR> goes to the thread, <C-e> edits
-- and <C-x> deletes your pending comment in it.
---@param items review.PickItem[]
---@param on {jump: fun(item), edit: fun(item), delete: fun(item)}
function M.pick(items, on)
  if #items == 0 then
    vim.notify("No threads in this review", vim.log.levels.INFO)
    return
  end
  -- The action runs after the picker closes, so its float or confirm gets the focus
  local function after_close(fn)
    return function(picker, item)
      picker:close()
      if item then
        vim.schedule(function()
          fn(item)
        end)
      end
    end
  end
  Snacks.picker({
    title = "Review threads · <C-e> edit · <C-x> delete pending",
    items = items,
    format = function(item)
      return {
        { item.pending and "󰏫 " or "💬 ", item.pending and "DiagnosticWarn" or "DiagnosticInfo" },
        { item.where, "SnacksPickerFile" },
        { " " },
        { item.summary, "SnacksPickerComment" },
      }
    end,
    preview = "preview",
    confirm = after_close(on.jump),
    actions = {
      review_edit = after_close(on.edit),
      review_delete = after_close(on.delete),
    },
    win = {
      input = {
        keys = {
          ["<c-e>"] = { "review_edit", mode = { "n", "i" } },
          ["<c-x>"] = { "review_delete", mode = { "n", "i" } },
        },
      },
    },
  })
end

-- Calls cb with one of your pending comments. With more than one, you
-- select it first.
---@generic T: {body: string}
---@param comments T[]
---@param cb fun(c: T)
function M.select_pending(comments, cb)
  if #comments == 0 then
    vim.notify(M.NO_PENDING, vim.log.levels.INFO)
  elseif #comments == 1 then
    cb(comments[1])
  else
    vim.ui.select(comments, {
      prompt = "Pending comment",
      format_item = function(c)
        return M.one_line(c.body, 80)
      end,
    }, function(c)
      if c then
        cb(c)
      end
    end)
  end
end

-- Asks before a pending comment goes
---@param body string
---@return boolean
function M.confirm_delete(body)
  return vim.fn.confirm(("Delete pending comment %q?"):format(M.one_line(body, 60)), "&Delete\n&Cancel", 2) == 1
end

return M
