# Initialize Starship as the complete zsh prompt and prompt-adjacent terminal integration. Do not add secondary prompt frameworks here.
if _dotfiles_has_command starship; then
  autoload -Uz add-zsh-hook
  _starship_precmd() {
    print -n -- $'\e]1337;CurrentDir='"$PWD"$'\a'
  }
  add-zsh-hook precmd _starship_precmd
  _dotfiles_source_generated starship starship init zsh --print-full-init || eval "$(starship init zsh --print-full-init)"
fi
