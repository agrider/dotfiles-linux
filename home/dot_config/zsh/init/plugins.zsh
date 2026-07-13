# Load interactive zsh plugins that need aliases and tool widgets to exist first. Syntax highlighting stays in finalize.zsh.
(( DOTFILES_ZSH_HAS_TTY )) || return

if (( DOTFILES_ZINIT_AVAILABLE )); then
  zinit ice depth"1" lucid
  zinit light zsh-users/zsh-autosuggestions

  zinit ice depth"1" lucid
  zinit light shanemcd/ai-cmd

  if _dotfiles_has_command jq && _dotfiles_has_command fzf; then
    # Alias expansion can turn JSON-producing commands like `cat` into wrappers such as `bat`.
    typeset -gx JQ_ZSH_PLUGIN_EXPAND_ALIASES="${JQ_ZSH_PLUGIN_EXPAND_ALIASES:-0}"
    zinit ice depth"1" lucid
    zinit light reegnz/jq-zsh-plugin
  fi

  _dotfiles_zinit_delayed_light 1 MichaelAquilina/zsh-you-should-use
fi
