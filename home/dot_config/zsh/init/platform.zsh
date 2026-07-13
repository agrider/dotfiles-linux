# Detect the current OS and source small platform-specific zsh fragments. Keep app/tool initialization out of this file; it should only establish platform facts and base paths.
typeset -g DOTFILES_PLATFORM="${DOTFILES_PLATFORM:-unknown}"
typeset -g DOTFILES_IS_WSL="${DOTFILES_IS_WSL:-0}"
typeset -g DOTFILES_ZSH_HAS_TTY="${DOTFILES_ZSH_HAS_TTY:-0}"

[[ -t 0 && -t 1 ]] && DOTFILES_ZSH_HAS_TTY=1

case "$OSTYPE" in
  linux*) DOTFILES_PLATFORM=linux ;;
  darwin*) DOTFILES_PLATFORM=macos ;;
esac

if [[ "$DOTFILES_PLATFORM" == linux ]]; then
  if [[ -n "${WSL_DISTRO_NAME:-}" || -n "${WSL_INTEROP:-}" ]]; then
    DOTFILES_IS_WSL=1
  elif [[ -r /proc/sys/kernel/osrelease ]] && command grep -qi microsoft /proc/sys/kernel/osrelease 2>/dev/null; then
    DOTFILES_IS_WSL=1
  fi
fi

_dotfiles_find_command() {
  emulate -L zsh
  local command_name="$1" dir

  REPLY=
  for dir in $path; do
    if [[ "$DOTFILES_IS_WSL" == 1 && "$dir" == /mnt/?/* ]]; then
      continue
    fi
    if [[ -f "$dir/$command_name" && -x "$dir/$command_name" ]]; then
      REPLY="$dir/$command_name"
      return 0
    fi
  done
  return 1
}

_dotfiles_has_command() {
  _dotfiles_find_command "$1"
}

[[ -r "$ZDOTDIR/platform/$DOTFILES_PLATFORM.zsh" ]] && source "$ZDOTDIR/platform/$DOTFILES_PLATFORM.zsh"
[[ "$DOTFILES_IS_WSL" == 1 && -r "$ZDOTDIR/platform/wsl.zsh" ]] && source "$ZDOTDIR/platform/wsl.zsh"
