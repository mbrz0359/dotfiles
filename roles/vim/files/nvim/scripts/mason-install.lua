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
  local refreshed = false
  registry.refresh(function()
    refreshed = true
  end)
  assert(
    vim.wait(120000, function()
      return refreshed
    end, 200),
    "Mason registry refresh timed out"
  )

  local packages, failed = {}, {}
  for _, name in ipairs(package_names()) do
    local ok, pkg = pcall(registry.get_package, name)
    if ok then
      table.insert(packages, pkg)
      -- LazyVim's own Mason setup may have started it already
      if not pkg:is_installed() and not pkg:is_installing() then
        pcall(pkg.install, pkg)
      end
    else
      table.insert(failed, name .. " (not in the Mason registry)")
    end
  end

  -- is_installed() turns true before the install has finished
  vim.wait(TIMEOUT_MS, function()
    return not vim.iter(packages):any(function(pkg)
      return pkg:is_installing()
    end)
  end, 1000)

  for _, pkg in ipairs(packages) do
    if not pkg:is_installed() or pkg:is_installing() then
      table.insert(failed, pkg.name)
    end
  end
  if #failed > 0 then
    error("not installed: " .. table.concat(failed, ", "))
  end
  io.stdout:write(("mason-install: %d packages installed\n"):format(#packages))
end

local ok, err = pcall(main)
if ok then
  vim.cmd("qall!")
else
  io.stderr:write("mason-install: " .. tostring(err) .. "\n")
  vim.cmd("cquit 1")
end
