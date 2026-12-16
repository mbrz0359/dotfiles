-- Open vault-encrypted files decrypted and encrypt them again on write, with
-- the ansible-vault CLI and ANSIBLE_VAULT_IDENTITY_LIST. Keep no plaintext on
-- disk: such a buffer gets no undo or swap file, and once one is open, the
-- session writes no ShaDa, which stores registers and history. A write of a
-- line range encrypts the range, and appending to a file is refused.
-- M.is_plaintext tells other config (plugins/claudecode.lua) which buffers
-- hold plaintext.
local M = {}

local group = vim.api.nvim_create_augroup("ansible_vault", { clear = true })

-- Keeps the plaintext of a buffer off disk, and marks it for M.is_plaintext
local function protect_plaintext(buf)
  vim.b[buf].vault_plaintext = true
  vim.bo[buf].swapfile = false
  vim.bo[buf].undofile = false
  vim.o.shadafile = "NONE"
end

-- ansible-vault edit and create open a plaintext copy in ~/.ansible/tmp and
-- delete it after. Also keep no backup of it, and save no session: it would
-- replace the session of the current directory with a file that is gone.
vim.api.nvim_create_autocmd({ "BufReadPre", "BufNewFile" }, {
  group = group,
  pattern = "*/.ansible/tmp/ansible-local-*",
  callback = function(ev)
    protect_plaintext(ev.buf)
    vim.o.backup = false
    vim.o.writebackup = false
    require("persistence").stop()
  end,
})

local function is_vault_line(line)
  local text = vim.trim(line)
  return text:match("^%$ANSIBLE_VAULT;") ~= nil or text:match("^%x+$") ~= nil
end

local function short_name(path)
  return vim.fn.fnamemodify(path, ":~:.")
end

-- Runs ansible-vault with input on stdin. Returns stdout, or nil after an error message.
-- Not text = true: it removes the CRs of a CRLF file.
local function vault(args, input)
  local result = vim.system(vim.list_extend({ "ansible-vault" }, args), { stdin = input }):wait()
  if result.code ~= 0 then
    vim.notify("ansible-vault: " .. vim.trim(result.stderr or ""), vim.log.levels.ERROR)
    return nil
  end
  return result.stdout
end

-- The file content of lines first to last, by default all lines
local function buffer_text(buf, first, last)
  local count = vim.api.nvim_buf_line_count(buf)
  first, last = first or 1, last or count
  local newline = vim.bo[buf].fileformat == "dos" and "\r\n" or "\n"
  local text = table.concat(vim.api.nvim_buf_get_lines(buf, first - 1, last, false), newline)
  return (last < count or vim.bo[buf].eol) and text .. newline or text
end

-- The inverse of buffer_text: the lines of a file content, whether it ends
-- with a newline ('eol'), and whether its newlines are CRLF ('fileformat'
-- dos). As nvim detects it, CRLF needs a CR in every line that ends.
local function split_lines(text)
  local lines = vim.split(text, "\n", { plain = true })
  local eol = lines[#lines] == ""
  if eol then
    table.remove(lines)
  end
  local terminated = eol and #lines or #lines - 1
  local dos = terminated > 0
  for i = 1, terminated do
    dos = dos and lines[i]:sub(-1) == "\r"
  end
  for i = 1, dos and terminated or 0 do
    lines[i] = lines[i]:sub(1, -2)
  end
  return lines, eol, dos
end

local function mtime(path)
  local stat = vim.uv.fs_stat(path)
  return stat and stat.mtime.sec .. "." .. stat.mtime.nsec
end

local function decrypt_buffer(ev)
  local buf = ev.buf
  local header = vim.api.nvim_buf_get_lines(buf, 0, 1, false)[1] or ""
  if not header:match("^%$ANSIBLE_VAULT;") then
    return
  end
  protect_plaintext(buf)
  local plain = vault({ "decrypt", "--output", "-" }, buffer_text(buf))
  if not plain then
    return
  end
  local lines, eol, dos = split_lines(plain)
  -- Not undoable: undo must not bring the ciphertext back
  local undolevels = vim.bo[buf].undolevels
  vim.bo[buf].undolevels = -1
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
  vim.bo[buf].undolevels = undolevels
  vim.bo[buf].eol = eol
  vim.bo[buf].fileformat = dos and "dos" or "unix"
  vim.bo[buf].modified = false
  -- Detection by content (a shebang) saw only the ciphertext
  if vim.bo[buf].filetype == "" then
    vim.api.nvim_buf_call(buf, function()
      vim.cmd.filetype("detect")
    end)
  end

  local id = header:match("^%$ANSIBLE_VAULT;1%.2;[^;]+;(.+)$")
  local id_args = id and { "--encrypt-vault-id", id } or {}
  local saved = plain
  local read_time = mtime(vim.api.nvim_buf_get_name(buf))
  local own_write = false
  vim.api.nvim_clear_autocmds({ group = group, buffer = buf })

  -- BufWriteCmd writes the whole buffer, FileWriteCmd a range (:'<,'>w).
  -- Without them, nvim writes plaintext. nested: the checktime must fire
  -- FileChangedShell.
  vim.api.nvim_create_autocmd({ "BufWriteCmd", "FileWriteCmd" }, {
    group = group,
    buffer = buf,
    nested = true,
    callback = function(write)
      local path = vim.fs.abspath(write.match)
      local own_file = path == vim.api.nvim_buf_get_name(buf)
      local whole = write.event == "BufWriteCmd"
      local first, last
      if not whole then
        first, last = vim.api.nvim_buf_get_mark(buf, "[")[1], vim.api.nvim_buf_get_mark(buf, "]")[1]
      end
      local text = buffer_text(buf, first, last)
      -- Encryption changes every line: keep the file when the content is the same
      if not (own_file and text == saved) then
        -- nvim checks this only before it writes a file itself
        local disk_time = mtime(path)
        local stale = own_file and vim.v.cmdbang == 0 and disk_time ~= nil and disk_time ~= read_time
        if
          stale
          and vim.fn.confirm(
              short_name(path) .. " changed on disk since it was read. Write it anyway?",
              "&Write\n&Cancel",
              2
            )
            ~= 1
        then
          return
        end
        if not vault(vim.list_extend({ "encrypt", "--output", path }, id_args), text) then
          return
        end
        vim.notify("Encrypted " .. short_name(path))
        if own_file then
          saved = text
          read_time = mtime(path)
          -- nvim did not write the file itself: take the new timestamp without a reload
          own_write = true
          vim.cmd.checktime(buf)
          own_write = false
        end
      end
      if own_file and whole then
        vim.bo[buf].modified = false
      end
    end,
  })

  -- Appending would write plaintext
  vim.api.nvim_create_autocmd("FileAppendCmd", {
    group = group,
    buffer = buf,
    callback = function()
      vim.notify("Not appended: the text of an encrypted file stays encrypted", vim.log.levels.ERROR)
    end,
  })

  -- With autoread, nvim reloads an unchanged buffer without FileChangedShell.
  -- nvim's reload also breaks the LSP sync of the decrypted lines, but :edit!
  -- does not: the callback does what autoread does, with :edit!.
  vim.bo[buf].autoread = false
  vim.api.nvim_create_autocmd("FileChangedShell", {
    group = group,
    buffer = buf,
    callback = function()
      vim.v.fcs_choice = ""
      local reason = vim.v.fcs_reason
      local name = short_name(vim.api.nvim_buf_get_name(buf))
      if own_write then
        return
      end
      if reason == "deleted" then
        -- Not `return vim.notify(...)`: a truthy return value deletes the autocmd
        vim.notify(name .. " was deleted", vim.log.levels.WARN)
        return
      end
      if reason ~= "changed" and reason ~= "conflict" then
        return
      end
      if
        vim.bo[buf].modified
        and vim.fn.confirm(name .. " changed on disk. Load it and lose your changes?", "&Load\n&Keep", 2) ~= 1
      then
        return
      end
      vim.schedule(function()
        vim.api.nvim_buf_call(buf, function()
          vim.cmd("edit!")
        end)
      end)
    end,
  })
end

vim.api.nvim_create_autocmd("BufReadPost", { group = group, callback = decrypt_buffer })

-- Whether the buffer holds the plaintext of an encrypted file
---@param buf integer
---@return boolean
function M.is_plaintext(buf)
  return vim.b[buf].vault_plaintext == true
end

-- Shows the inline !vault value under the cursor in a float
function M.show_value()
  local lines = vim.api.nvim_buf_get_lines(0, 0, -1, false)
  local start = vim.api.nvim_win_get_cursor(0)[1]
  while lines[start] and not lines[start]:find("!vault", 1, true) and is_vault_line(lines[start]) do
    start = start - 1
  end
  if not (lines[start] or ""):find("!vault", 1, true) then
    return vim.notify("No !vault value under the cursor", vim.log.levels.WARN)
  end
  local cipher = {}
  for i = start + 1, #lines do
    if not is_vault_line(lines[i]) then
      break
    end
    table.insert(cipher, vim.trim(lines[i]))
  end
  local plain = vault({ "decrypt", "--output", "-" }, table.concat(cipher, "\n") .. "\n")
  if plain then
    vim.lsp.util.open_floating_preview(vim.split(plain, "\n", { plain = true }), "", { border = "rounded" })
  end
end

return M
