-- jdtls needs JDK 25, but java on PATH can be older: a project's mise config
-- can select JDK 17. Start jdtls with JDK 25, and register the installed JDKs
-- so that a JDK 17 project compiles against JDK 17 classes.

---@param version integer
---@return string? path of the JDK that mise installed, nil if none
local function jdk(version)
  local out = vim.fn.system({ "mise", "where", "java@zulu-" .. version })
  if vim.v.shell_error == 0 then
    return vim.trim(out)
  end
end

return {
  {
    "mfussenegger/nvim-jdtls",
    opts = function(_, opts)
      local jdk25 = jdk(25)
      if jdk25 then
        vim.list_extend(opts.cmd, { "--java-executable", jdk25 .. "/bin/java" })
      else
        vim.notify("JDK 25 not found with mise: jdtls starts with java from PATH", vim.log.levels.WARN)
      end

      local runtimes = {}
      for _, version in ipairs({ 11, 17, 21, 25 }) do
        local path = jdk(version)
        if path then
          table.insert(runtimes, { name = "JavaSE-" .. version, path = path, default = version == 21 })
        end
      end
      opts.settings.java.configuration = { runtimes = runtimes }
    end,
  },
}
