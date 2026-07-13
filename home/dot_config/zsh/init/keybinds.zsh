# Centralized interactive keybindings. Reapply from delayed plugin atload hooks
# and precmd so deferred widget changes cannot silently steal managed bindings.
(( DOTFILES_ZSH_HAS_TTY )) || return

_dotfiles_tab_accept_or_complete() {
  emulate -L zsh

  if [[ -n "${POSTDISPLAY:-}" && $+widgets[autosuggest-accept] -eq 1 ]]; then
    zle autosuggest-accept
  elif (( $+widgets[menu-complete] )); then
    zle menu-complete
  elif (( $+widgets[expand-or-complete] )); then
    zle expand-or-complete
  elif (( $+widgets[complete-word] )); then
    zle complete-word
  fi
}
zle -N _dotfiles_tab_accept_or_complete

_dotfiles_apply_keybinds() {
  emulate -L zsh

  local keymap

  bindkey '\e[1~' beginning-of-line
  bindkey '\e[4~' end-of-line
  bindkey '\e[H' beginning-of-line
  bindkey '\e[F' end-of-line
  bindkey '\eOH' beginning-of-line
  bindkey '\eOF' end-of-line
  bindkey '\e[3~' delete-char

  if (( $+widgets[_dotfiles_tab_accept_or_complete] )); then
    for keymap in main emacs viins; do
      bindkey -M "$keymap" '^I' _dotfiles_tab_accept_or_complete 2>/dev/null
    done
    bindkey '^I' _dotfiles_tab_accept_or_complete 2>/dev/null
  fi

  if (( $+widgets[down-line-or-select] )); then
    for keymap in main emacs viins; do
      bindkey -M "$keymap" '^N' down-line-or-select 2>/dev/null
      bindkey -M "$keymap" '^[OB' down-line-or-select 2>/dev/null
      bindkey -M "$keymap" '^[[B' down-line-or-select 2>/dev/null
    done
    bindkey -M menuselect '^N' down-history 2>/dev/null
    bindkey -M menuselect '^[OB' down-history 2>/dev/null
    bindkey -M menuselect '^[[B' down-history 2>/dev/null
  fi

  unset keymap
}

autoload -Uz add-zsh-hook
_dotfiles_apply_keybinds
add-zsh-hook precmd _dotfiles_apply_keybinds
