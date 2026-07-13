# Interactive tool integrations.

if $nu.is-interactive {
  _dotfiles_cache_command_output "atuin-init.nu" atuin init nu | ignore
  _dotfiles_cache_command_output "zoxide-init.nu" zoxide init nushell --cmd z | ignore
}

const atuin_cached_init_path = ($nu.cache-dir | path join "generated" "atuin-init.nu")
const atuin_cached_init = if ($atuin_cached_init_path | path exists) { $atuin_cached_init_path } else { null }
source $atuin_cached_init

const atuin_home_init_path = ($nu.home-dir | path join ".local" "share" "atuin" "init.nu")
const atuin_home_init = if ($atuin_home_init_path | path exists) { $atuin_home_init_path } else { null }
source $atuin_home_init

const zoxide_init_path = ($nu.cache-dir | path join "generated" "zoxide-init.nu")
const zoxide_init = if ($zoxide_init_path | path exists) { $zoxide_init_path } else { null }
source $zoxide_init

def _dotfiles_should_colorize_stdout [] {
  (is-terminal --stdout) and (($env.TERM? | default "") != "dumb")
}

def --wrapped cat [...args: string] {
  let first_arg = ($args | first | default "")
  if (_dotfiles_should_colorize_stdout) and (which bat | is-not-empty) and ($first_arg not-in ["--help", "--version"]) {
    ^bat --paging=never ...$args
  } else {
    run-external cat ...$args
  }
}

def --wrapped _dotfiles_grc_wrap [command_name: string, ...args: string] {
  if (_dotfiles_should_colorize_stdout) and (which grc | is-not-empty) {
    ^grc --colour=auto -es $command_name ...$args
  } else {
    run-external $command_name ...$args
  }
}

def --wrapped df [...args: string] { _dotfiles_grc_wrap df ...$args }
def --wrapped journalctl [...args: string] { _dotfiles_grc_wrap journalctl ...$args }
def --wrapped make [...args: string] { _dotfiles_grc_wrap make ...$args }
def --wrapped netstat [...args: string] { _dotfiles_grc_wrap netstat ...$args }
def --wrapped ping [...args: string] { _dotfiles_grc_wrap ping ...$args }
def --wrapped ss [...args: string] { _dotfiles_grc_wrap ss ...$args }
def --wrapped traceroute [...args: string] { _dotfiles_grc_wrap traceroute ...$args }

def update_uv_tools [...args: string] {
  if (which uv | is-empty) {
    error make { msg: "update_uv_tools: uv is not installed" }
  }

  ^uv tool upgrade --all ...$args
}
