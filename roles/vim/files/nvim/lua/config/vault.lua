-- Open vault-encrypted files decrypted and encrypt them again on write, with
-- the ansible-vault CLI and ANSIBLE_VAULT_IDENTITY_LIST. Keep no plaintext on
-- disk: such a buffer gets no undo or swap file, and once one is open, the
-- session writes no ShaDa, which stores registers and history.
local M = {}

local group = vim.api.nvim_create_augroup("ansible_vault", { clear = true })

local function keep_off_disk(buf)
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
    keep_off_disk(ev.buf)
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
local function vault(args, input)
  local result = vim.system(vim.list_extend({ "ansible-vault" }, args), { stdin = input, text = true }):wait()
  if result.code ~= 0 then
    vim.notify("ansible-vault: " .. vim.trim(result.stderr or ""), vim.log.levels.ERROR)
    return nil
  end
  return result.stdout
end

local function buffer_text(buf)
  local text = table.concat(vim.api.nvim_buf_get_lines(buf, 0, -1, false), "\n")
  return vim.bo[buf].eol and text .. "\n" or text
end

local function decrypt_buffer(ev)
  local buf = ev.buf
  local first = vim.api.nvim_buf_get_lines(buf, 0, 1, false)[1] or ""
  if not first:match("^%$ANSIBLE_VAULT;") then
    return
  end
  keep_off_disk(buf)
  local plain = vault({ "decrypt", "--output", "-" }, buffer_text(buf))
  if not plain then
    return
  end
  local lines = vim.split(plain, "\n", { plain = true })
  local eol = lines[#lines] == ""
  if eol then
    table.remove(lines)
  end
  -- Not undoable: undo must not bring the ciphertext back
  local undolevels = vim.bo[buf].undolevels
  vim.bo[buf].undolevels = -1
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
  vim.bo[buf].undolevels = undolevels
  vim.bo[buf].eol = eol
  vim.bo[buf].modified = false
  -- Detection by content (a shebang) saw only the ciphertext
  if vim.bo[buf].filetype == "" then
    vim.api.nvim_buf_call(buf, function()
      vim.cmd.filetype("detect")
    end)
  end

  local id = first:match("^%$ANSIBLE_VAULT;1%.2;[^;]+;(.+)$")
  local id_args = id and { "--encrypt-vault-id", id } or {}
  local saved = plain
  local own_write = false
  vim.api.nvim_clear_autocmds({ group = group, buffer = buf })

  -- nested: the checktime must fire FileChangedShell
  vim.api.nvim_create_autocmd("BufWriteCmd", {
    group = group,
    buffer = buf,
    nested = true,
    callback = function(write)
      local path = vim.fs.abspath(write.match)
      local own_file = path == vim.api.nvim_buf_get_name(buf)
      local text = buffer_text(buf)
      -- Encryption changes every line: keep the file when the content is the same
      if own_file and text == saved then
        vim.bo[buf].modified = false
        return
      end
      if not vault(vim.list_extend({ "encrypt", "--output", path }, id_args), text) then
        return
      end
      vim.notify("Encrypted " .. short_name(path))
      if own_file then
        saved = text
        vim.bo[buf].modified = false
        -- nvim did not write the file itself: take the new timestamp without a reload
        own_write = true
        vim.cmd.checktime(buf)
        own_write = false
      end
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
