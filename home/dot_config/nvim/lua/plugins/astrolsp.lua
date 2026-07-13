---@type LazySpec
return {
  "AstroNvim/astrolsp",
  ---@type AstroLSPOpts
  opts = {
    servers = {
      "jqls",
    },
    formatting = {
      format_on_save = {
        enabled = true,
      },
      timeout_ms = 3000,
    },
  },
}
