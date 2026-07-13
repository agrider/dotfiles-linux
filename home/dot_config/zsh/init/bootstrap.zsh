# Bootstrap zinit as the core zsh plugin manager. First-run cloning is kept so
# a newly applied shell can still bring up its core interactive framework.
typeset -g DOTFILES_ZINIT_AVAILABLE=0
typeset -g ZINIT_HOME="${ZINIT_HOME:-${XDG_DATA_HOME:-$HOME/.local/share}/zinit/zinit.git}"
typeset -gA ZINIT

ZINIT[BIN_DIR]="${ZINIT[BIN_DIR]:-$ZINIT_HOME}"
ZINIT[HOME_DIR]="${ZINIT[HOME_DIR]:-${ZINIT_HOME:h}}"
ZINIT[COMPLETIONS_DIR]="${ZINIT[COMPLETIONS_DIR]:-${XDG_CACHE_HOME:-$HOME/.cache}/zsh/zinit-completions}"
ZINIT[ZCOMPDUMP_PATH]="${ZINIT[ZCOMPDUMP_PATH]:-${XDG_CACHE_HOME:-$HOME/.cache}/zsh/zcompdump}"

command mkdir -p -- "${ZINIT_HOME:h}" "$ZINIT[HOME_DIR]" "$ZINIT[COMPLETIONS_DIR]" "${ZINIT[ZCOMPDUMP_PATH]:h}"

if [[ ! -r "$ZINIT_HOME/zinit.zsh" && ! -d "$ZINIT_HOME/.git" ]] && _dotfiles_has_command git; then
  command git clone --depth 1 -- https://github.com/zdharma-continuum/zinit.git "$ZINIT_HOME"
fi

if [[ -r "$ZINIT_HOME/zinit.zsh" ]]; then
  source "$ZINIT_HOME/zinit.zsh"
  fpath=("$ZINIT_HOME" "$ZINIT[COMPLETIONS_DIR]" $fpath)
  DOTFILES_ZINIT_AVAILABLE=1
else
  print -u2 "zinit is unavailable; zinit-managed plugins will be skipped"
fi
