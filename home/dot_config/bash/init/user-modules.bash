# Source generated aliases when available, then Bash-compatible helper functions.

DOTFILES_GENERATED_ALIASES="$XDG_CONFIG_HOME/bash/aliases-generated.bash"
DOTFILES_FUNCTION_DIR="$XDG_CONFIG_HOME/functions"

[ -r "$DOTFILES_GENERATED_ALIASES" ] && . "$DOTFILES_GENERATED_ALIASES"
[ -r "$DOTFILES_FUNCTION_DIR/installers/_installers.sh" ] && . "$DOTFILES_FUNCTION_DIR/installers/_installers.sh"

if [ -d "$DOTFILES_FUNCTION_DIR" ]; then
  for file in "$DOTFILES_FUNCTION_DIR"/*; do
    [ -f "$file" ] || continue
    func_file="${file##*/}"
    case "$file" in
      *.zwc|*.zsh) continue ;;
    esac
    case "$func_file" in
      update_*) continue ;;
    esac
    . "$file"
  done
  unset func_file
fi

load_update_functions() {
  local file
  local installers="$XDG_CONFIG_HOME/functions/installers/_installers.sh"

  [ -r "$installers" ] && . "$installers"

  for file in "$XDG_CONFIG_HOME/functions"/update_*; do
    [ -f "$file" ] || continue
    . "$file"
  done

  unset installers
}

unset file DOTFILES_GENERATED_ALIASES DOTFILES_FUNCTION_DIR
