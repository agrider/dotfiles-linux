# Initialize Starship as the complete Bash prompt.

if command -v starship >/dev/null 2>&1; then
  _dotfiles_set_win_title() {
    printf '\033]0; Bash @ %s\007' "${PWD##*/}"
  }

  starship_precmd_user_func="_dotfiles_set_win_title"
  _dotfiles_source_generated starship-init starship init bash || eval "$(starship init bash)"
fi
