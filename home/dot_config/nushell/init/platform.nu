# Detect platform details used by later Nushell init fragments.

$env.DOTFILES_PLATFORM = match $nu.os-info.name {
  "linux" => "linux"
  "macos" => "macos"
  "windows" => "windows"
  _ => "unknown"
}

let osrelease_path = "/proc/sys/kernel/osrelease"
let osrelease = if ($osrelease_path | path exists) {
  open --raw $osrelease_path | str lowercase
} else {
  ""
}

let is_wsl = (
  ($env.WSL_DISTRO_NAME? | default "" | is-not-empty) or
  ($env.WSL_INTEROP? | default "" | is-not-empty) or
  ($osrelease | str contains "microsoft")
)

$env.DOTFILES_IS_WSL = if $is_wsl { "1" } else { "0" }

if $is_wsl and (which wslview | is-not-empty) {
  if (($env.BROWSER? | default "") == "") {
    $env.BROWSER = "wslview"
  }

  def win-open [target: string = "."] {
    ^wslview $target | ignore
  }
}
