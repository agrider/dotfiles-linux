# Detect the current OS and source small platform-specific Bash fragments.

DOTFILES_PLATFORM="${DOTFILES_PLATFORM:-unknown}"
DOTFILES_IS_WSL="${DOTFILES_IS_WSL:-0}"

case "${OSTYPE:-}" in
  linux*) DOTFILES_PLATFORM=linux ;;
  darwin*) DOTFILES_PLATFORM=macos ;;
esac

if [ "$DOTFILES_PLATFORM" = linux ]; then
  if [ -n "${WSL_DISTRO_NAME:-}" ] || [ -n "${WSL_INTEROP:-}" ]; then
    DOTFILES_IS_WSL=1
  elif [ -r /proc/sys/kernel/osrelease ]; then
    IFS= read -r dotfiles_osrelease </proc/sys/kernel/osrelease || dotfiles_osrelease=
    case "$dotfiles_osrelease" in
      *[Mm][Ii][Cc][Rr][Oo][Ss][Oo][Ff][Tt]*) DOTFILES_IS_WSL=1 ;;
    esac
    unset dotfiles_osrelease
  fi
fi

_dotfiles_find_command() {
  local command_name dir old_ifs

  command_name="$1"
  DOTFILES_COMMAND_PATH=
  old_ifs="$IFS"
  IFS=:
  for dir in $PATH; do
    [ -n "$dir" ] || dir=.
    if [ "$DOTFILES_IS_WSL" = 1 ]; then
      case "$dir" in /mnt/?/*) continue ;; esac
    fi
    if [ -f "$dir/$command_name" ] && [ -x "$dir/$command_name" ]; then
      DOTFILES_COMMAND_PATH="$dir/$command_name"
      IFS="$old_ifs"
      return 0
    fi
  done
  IFS="$old_ifs"
  return 1
}

_dotfiles_has_command() {
  _dotfiles_find_command "$1"
}

[ -r "$XDG_CONFIG_HOME/bash/platform/$DOTFILES_PLATFORM.bash" ] && . "$XDG_CONFIG_HOME/bash/platform/$DOTFILES_PLATFORM.bash"
[ "$DOTFILES_IS_WSL" = 1 ] && [ -r "$XDG_CONFIG_HOME/bash/platform/wsl.bash" ] && . "$XDG_CONFIG_HOME/bash/platform/wsl.bash"
