# Nushell early environment.
#
# This file loads before config.nu, so keep only environment setup here.

if (($env.HOME? | default "") != "") {
  let home = $env.HOME

  $env.XDG_CONFIG_HOME = ($env.XDG_CONFIG_HOME? | default ($home | path join ".config"))
  $env.XDG_CACHE_HOME = ($env.XDG_CACHE_HOME? | default ($home | path join ".cache"))
  $env.XDG_DATA_HOME = ($env.XDG_DATA_HOME? | default ($home | path join ".local" "share"))
  $env.XDG_STATE_HOME = ($env.XDG_STATE_HOME? | default ($home | path join ".local" "state"))

  let current_path = ($env.PATH? | default [])
  let current_path = if (($current_path | describe) | str starts-with "list") {
    $current_path
  } else {
    $current_path | split row (char esep)
  }

  let local_bin = ($home | path join ".local" "bin")
  let home_bin = ($home | path join "bin")
  let path_with_local = if ($local_bin in $current_path) {
    $current_path
  } else {
    [$local_bin] ++ $current_path
  }

  $env.PATH = if (($home_bin | path exists) and not ($home_bin in $path_with_local)) {
    [$home_bin] ++ $path_with_local
  } else {
    $path_with_local
  }
}

$env.EDITOR = ($env.EDITOR? | default "nvim")
$env.VISUAL = ($env.VISUAL? | default $env.EDITOR)
$env.PAGER = ($env.PAGER? | default "bat")
$env.LANG = ($env.LANG? | default "en_US.UTF-8")
$env.BAT_PAGER = ($env.BAT_PAGER? | default "less -RF")
$env.LESS = ($env.LESS? | default "-g -i -M -R -S -w -X -z-4")

const generated_env_path = ($nu.default-config-dir | path join "env-generated.nu")
const generated_env = if ($generated_env_path | path exists) { $generated_env_path } else { null }
source $generated_env
