# Source generated aliases when available, then the user's modular helper functions.
typeset -g DOTFILES_GENERATED_ALIASES="$ZDOTDIR/init/aliases-generated.zsh"
typeset -g DOTFILES_FUNCTION_DIR="$XDG_CONFIG_HOME/functions"

[[ -r "$DOTFILES_GENERATED_ALIASES" ]] && source "$DOTFILES_GENERATED_ALIASES"
[[ -r "$DOTFILES_FUNCTION_DIR/installers/_installers.sh" ]] && source "$DOTFILES_FUNCTION_DIR/installers/_installers.sh"

for file in "$DOTFILES_FUNCTION_DIR"/*(N-.); do
  [[ "${file:e}" == zwc ]] && continue
  source "$file"
done

unset file
