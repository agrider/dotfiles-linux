# Shared zinit wrappers. Use these for delayed loads so common atload repair work
# is coupled to the delay mechanism instead of repeated at each call site.
typeset -ga DOTFILES_ZINIT_DELAYED_ATLOAD_COMMANDS
DOTFILES_ZINIT_DELAYED_ATLOAD_COMMANDS=(
  '(( $+functions[_dotfiles_apply_keybinds] )) && _dotfiles_apply_keybinds'
)

_dotfiles_zinit_delayed_atload() {
  emulate -L zsh
  print -r -- "${(j:; :)DOTFILES_ZINIT_DELAYED_ATLOAD_COMMANDS}"
}

_dotfiles_zinit_delayed_ice() {
  emulate -L zsh
  local wait_time atload

  wait_time="${1:-1}"
  shift || true

  atload="$(_dotfiles_zinit_delayed_atload)"
  if [[ -n "$atload" ]]; then
    zinit ice depth"1" lucid wait"$wait_time" atload"$atload" "$@"
  else
    zinit ice depth"1" lucid wait"$wait_time" "$@"
  fi
}

_dotfiles_zinit_delayed_light() {
  emulate -L zsh
  local wait_time plugin

  (( DOTFILES_ZINIT_AVAILABLE )) || return 1
  wait_time="${1:-1}"
  plugin="$2"
  shift 2

  _dotfiles_zinit_delayed_ice "$wait_time" "$@"
  zinit light "$plugin"
}
