-- Install the Mason packages this config uses and wait until they are done:
-- the ensure_installed tools, and the language servers that use Mason.
-- The vim role runs it after `Lazy! restore`. To run it by hand:
--   mise exec -- nvim --headless "+luafile ~/.config/nvim/scripts/mason-install.lua"
-- Headless nvim does not install them by itself: mason-lspconfig skips
-- installs without a UI, and nvim aborts running installs when it quits.

local TIMEOUT_MS = 20 * 60 * 1000

local function package_names()
  local names = vim.deepcopy(LazyVim.opts("mason.nvim").ensure_installed or {})
  local to_package = require("mason-lspconfig.mappings").get_mason_map().lspconfig_to_package
  for server, opts in pairs(LazyVim.opts("nvim-lspconfig").servers or {}) do
    local enabled = opts == true or (type(opts) == "table" and opts.enabled ~= false and opts.mason ~= false)
    if enabled and to_package[server] then
      table.insert(names, to_package[server])
    end
  end
  table.sort(names)
  return vim.list.unique(names)
end

local function main()
  require("lazy").load({ plugins = { "mason.nvim", "mason-lspconfig.nvim" } })
  local registry = require("mason-registry")
  local refreshed, refresh_ok = false, false
  registry.refresh(function(success)
    refreshed, refresh_ok = true, success
  end)
  assert(
    vim.wait(120000, function()
      return refreshed
    end, 200),
    "Mason registry refresh timed out"
  )
  assert(refresh_ok, "Mason registry refresh failed")

  local names, unknown = {}, {}
  for _, name in ipairs(package_names()) do
    if registry.has_package(name) then
      table.insert(names, name)
    else
      table.insert(unknown, name .. " (not in the Mason registry)")
    end
  end

  -- is_installed() turns true before the install has finished
  local function done(name)
    local pkg = registry.get_package(name)
    return pkg:is_installed() and not pkg:is_installing()
  end
  local pending = vim.tbl_filter(function(name)
    return not done(name)
  end, names)
  -- MasonInstall crashes on a package that LazyVim's Mason setup is
  -- installing already: it skips the install and then reads a nil result.
  local missing = vim.tbl_filter(function(name)
    return not registry.get_package(name):is_installing()
  end, pending)
  if #missing > 0 then
    -- In headless nvim it waits for its installs. When one fails, it exits
    -- with 1 at once and stops the others: the next play installs them.
    vim.cmd("MasonInstall --quiet " .. table.concat(missing, " "))
  end

  vim.wait(TIMEOUT_MS, function()
    return vim.iter(names):all(function(name)
      return not registry.get_package(name):is_installing()
    end)
  end, 1000)
  local failed = vim.tbl_filter(function(name)
    return not done(name)
  end, names)
  vim.list_extend(failed, unknown)
  if #failed > 0 then
    error("not installed: " .. table.concat(failed, ", "))
  end
  -- The vim role reads this line to report a change
  if #pending > 0 then
    io.stdout:write(("mason-install: installed %d packages\n"):format(#pending))
  end
end

local ok, err = pcall(main)
if ok then
  vim.cmd("qall!")
else
  io.stderr:write("mason-install: " .. tostring(err) .. "\n")
  vim.cmd("cquit 1")
end
