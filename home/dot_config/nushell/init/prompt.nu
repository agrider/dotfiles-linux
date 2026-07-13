# Prompt integration.

if $nu.is-interactive {
  _dotfiles_cache_command_output "starship-init.nu" starship init nu | ignore
}

const starship_init_path = ($nu.cache-dir | path join "generated" "starship-init.nu")
const starship_init = if ($starship_init_path | path exists) { $starship_init_path } else { null }
source $starship_init
