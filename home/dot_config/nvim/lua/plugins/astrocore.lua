local function dotfiles_clipboard()
  if vim.fn.executable "dotfiles-clipboard" ~= 1 then return nil end

  vim.fn.system { "dotfiles-clipboard", "has-copy" }
  if vim.v.shell_error ~= 0 then return nil end

  vim.fn.system { "dotfiles-clipboard", "has-paste" }
  if vim.v.shell_error ~= 0 then return nil end

  return {
    name = "dotfiles-clipboard",
    copy = {
      ["+"] = { "dotfiles-clipboard", "copy" },
      ["*"] = { "dotfiles-clipboard", "copy" },
    },
    paste = {
      ["+"] = { "dotfiles-clipboard", "paste" },
      ["*"] = { "dotfiles-clipboard", "paste" },
    },
    cache_enabled = 0,
  }
end

local clipboard = dotfiles_clipboard()

---@type LazySpec
return {
  "AstroNvim/astrocore",
  ---@type AstroCoreOpts
  opts = {
    filetypes = {
      extension = {
        jq = "jq",
        zsh = "zsh",
        zshenv = "zsh",
        zlogin = "zsh",
        zprofile = "zsh",
        zshrc = "zsh",
      },
      filename = {
        [".zlogin"] = "zsh",
        [".zprofile"] = "zsh",
        [".zshenv"] = "zsh",
        [".zshrc"] = "zsh",
      },
    },
    options = {
      g = {
        clipboard = clipboard,
        loaded_perl_provider = 0,
      },
    },
  },
}
