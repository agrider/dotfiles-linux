# Configure native zsh history behavior. Atuin has its own history filter.

setopt APPEND_HISTORY
setopt EXTENDED_HISTORY
setopt INC_APPEND_HISTORY
setopt SHARE_HISTORY
setopt HIST_IGNORE_DUPS
setopt HIST_IGNORE_SPACE
setopt HIST_VERIFY

typeset -g HISTFILE="${HISTFILE:-${XDG_STATE_HOME:-$HOME/.local/state}/zsh/history}"
typeset -g HISTSIZE="${HISTSIZE:-50000}"
typeset -g SAVEHIST="${SAVEHIST:-50000}"
command mkdir -p -- "${HISTFILE:h}"

_dotfiles_ignore_sensitive_history() {
  emulate -L zsh

  local cmd_string="$1"

  if [[ "$cmd_string" =~ '(^|[[:space:]])--(secret|password|token|api-key)(=|[[:space:]]|$)' ]]; then
    return 1
  fi

  return 0
}

autoload -Uz add-zsh-hook
add-zsh-hook zshaddhistory _dotfiles_ignore_sensitive_history
