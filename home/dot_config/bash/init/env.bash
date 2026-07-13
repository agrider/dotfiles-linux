# Source generated environment.

DOTFILES_GENERATED_ENV="$XDG_CONFIG_HOME/bash/env-generated.bash"

[ -r "$DOTFILES_GENERATED_ENV" ] && . "$DOTFILES_GENERATED_ENV"

unset DOTFILES_GENERATED_ENV

if [ -n "${HOME:-}" ]; then
  case ":$PATH:" in
    *":$HOME/.local/bin:"*) ;;
    *) export PATH="$HOME/.local/bin:$PATH" ;;
  esac
fi
