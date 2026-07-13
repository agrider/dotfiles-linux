# Run final shell integrations that must happen after widgets and prompt setup, then compile generated caches in the background. Avoid sourcing tools here unless they explicitly require last position.
if (( DOTFILES_ZSH_HAS_TTY )) && _dotfiles_has_command direnv; then
  _dotfiles_source_generated direnv-hook direnv hook zsh || eval "$(direnv hook zsh)"
fi

if (( DOTFILES_ZSH_HAS_TTY && DOTFILES_ZINIT_AVAILABLE )); then
  typeset -gx FAST_WORK_DIR="${XDG_CACHE_HOME:-$HOME/.cache}/zsh/fast-syntax-highlighting"
  command mkdir -p -- "$FAST_WORK_DIR" 2>/dev/null

  DOTFILES_ZINIT_DELAYED_ATLOAD_COMMANDS+=(
    '(( ${+functions[fast-theme]} )) && fast-theme XDG:catppuccin-mocha >/dev/null 2>&1'
  )
  _dotfiles_zinit_delayed_light 0 zdharma-continuum/fast-syntax-highlighting
  unset 'DOTFILES_ZINIT_DELAYED_ATLOAD_COMMANDS[-1]'
fi

_compile_zcompdump() {
  emulate -L zsh
  local dump="${ZSH_COMPDUMP:-$XDG_CACHE_HOME/zsh/zcompdump}"
  local compiled="${dump}.zwc"
  local lock="${compiled}.lock"

  [[ -s "$dump" ]] || return
  [[ ! -s "$compiled" || "$dump" -nt "$compiled" ]] || return

  if command mkdir "$lock" 2>/dev/null; then
    if [[ -r "$dump" ]] && zcompile "$dump" &>/dev/null; then
      command chmod 0640 "$compiled" 2>/dev/null
    fi
    command rmdir "$lock" 2>/dev/null
  fi
}
_compile_zcompdump &!

_dotfiles_compile_zsh_sources() {
  emulate -L zsh
  setopt localoptions extendedglob

  local src dir
  local -a source_files source_dirs
  local -aU existing_sources=()
  source_files=(
    "$ZDOTDIR/.zlogin"
    "$ZDOTDIR/.zlogout"
    "$ZDOTDIR/.zprofile"
    "$ZDOTDIR/.zshrc"
  )
  [[ -n "${ZINIT_HOME:-}" ]] && source_files+=("$ZINIT_HOME/zinit.zsh")
  source_dirs=(
    "$ZDOTDIR/init"
    "$ZDOTDIR/platform"
    "$XDG_CONFIG_HOME/functions"
  )

  [[ -n "${HOME:-}" && -r "$HOME/.zshenv" ]] && source_files+=("$HOME/.zshenv")

  for src in "${source_files[@]}"; do
    [[ -f "$src" ]] && existing_sources+=("$src")
  done

  for dir in "${source_dirs[@]}"; do
    [[ -d "$dir" ]] || continue
    for src in "$dir"/*(N-.); do
      [[ "${src:e}" == zwc ]] && continue
      existing_sources+=("$src")
    done
  done

  for src in "${existing_sources[@]}"; do
    if [[ -s "$src" && ( ! -s "$src.zwc" || "$src" -nt "$src.zwc" ) ]] && zcompile "$src" &>/dev/null; then
      command chmod 0640 "$src.zwc" 2>/dev/null
    fi
  done
}
_dotfiles_compile_zsh_sources &!
