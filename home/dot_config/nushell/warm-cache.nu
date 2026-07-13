# Warm command-generated Nushell integration caches.

const cache_helpers = ($nu.default-config-dir | path join "init" "cache.nu")
source $cache_helpers

_dotfiles_cache_command_output "atuin-completion.nu" atuin gen-completions --shell nushell | ignore
_dotfiles_cache_command_output "atuin-init.nu" atuin init nu | ignore
_dotfiles_cache_command_output "starship-completion.nu" starship completions nushell | ignore
_dotfiles_cache_command_output "starship-init.nu" starship init nu | ignore
_dotfiles_cache_command_output "zoxide-init.nu" zoxide init nushell --cmd z | ignore
