# Initialize interactive command-line tools and safe lazy loaders after aliases/functions are available.

_dotfiles_bash_has_tty=0
[ -t 0 ] && [ -t 1 ] && _dotfiles_bash_has_tty=1

if [ "$_dotfiles_bash_has_tty" -eq 1 ] && command -v fzf >/dev/null 2>&1; then
  export FZF_CTRL_R_COMMAND=
  if [ -z "${BLE_VERSION:-}" ]; then
    _dotfiles_source_generated fzf-init fzf --bash || eval "$(fzf --bash)"
  fi
fi

if [ "$_dotfiles_bash_has_tty" -eq 1 ] && command -v atuin >/dev/null 2>&1; then
  _dotfiles_source_generated atuin-init atuin init bash || eval "$(atuin init bash)"
fi

if command -v zoxide >/dev/null 2>&1; then
  _dotfiles_source_generated zoxide-init zoxide init bash --cmd z || eval "$(zoxide init bash --cmd z)"
fi

if [ "$_dotfiles_bash_has_tty" -eq 1 ] && command -v navi >/dev/null 2>&1; then
  _dotfiles_source_generated navi-widget navi widget bash || eval "$(navi widget bash)"
fi

if [ "$_dotfiles_bash_has_tty" -eq 1 ] && command -v fzf >/dev/null 2>&1 && command -v git >/dev/null 2>&1 && [ -r "$XDG_CONFIG_HOME/forgit/forgit.plugin.zsh" ]; then
  . "$XDG_CONFIG_HOME/forgit/forgit.plugin.zsh"
  if [ -n "${FORGIT_INSTALL_DIR:-}" ] && [ -d "$FORGIT_INSTALL_DIR/bin" ]; then
    case ":$PATH:" in
      *":$FORGIT_INSTALL_DIR/bin:"*) ;;
      *) PATH="$FORGIT_INSTALL_DIR/bin:$PATH"; export PATH ;;
    esac
  fi
  [ -r "$XDG_CONFIG_HOME/forgit/completions/git-forgit.bash" ] && . "$XDG_CONFIG_HOME/forgit/completions/git-forgit.bash"
fi

if command -v cat >/dev/null 2>&1; then
  cat() {
    if [ -t 1 ] && [ -n "${TERM:-}" ] && [ "${TERM:-}" != dumb ] && [ "${1:-}" != --help ] && [ "${1:-}" != --version ] && command -v bat >/dev/null 2>&1; then
      command bat --paging=never "$@"
    else
      command cat "$@"
    fi
  }
fi

_dotfiles_grc_wrap() {
  local command_name
  command_name="$1"
  shift

  if [ -t 1 ] && [ -n "${TERM:-}" ] && [ "${TERM:-}" != dumb ] && command -v grc >/dev/null 2>&1; then
    command grc --colour=auto -es "$command_name" "$@"
  else
    command "$command_name" "$@"
  fi
}

if _dotfiles_has_command df; then df() { _dotfiles_grc_wrap df "$@"; }; fi
if _dotfiles_has_command du; then du() { _dotfiles_grc_wrap du "$@"; }; fi
if _dotfiles_has_command journalctl; then journalctl() { _dotfiles_grc_wrap journalctl "$@"; }; fi
if _dotfiles_has_command make; then make() { _dotfiles_grc_wrap make "$@"; }; fi
if _dotfiles_has_command netstat; then netstat() { _dotfiles_grc_wrap netstat "$@"; }; fi
if _dotfiles_has_command ping; then ping() { _dotfiles_grc_wrap ping "$@"; }; fi
if _dotfiles_has_command ps; then ps() { _dotfiles_grc_wrap ps "$@"; }; fi
if _dotfiles_has_command ss; then ss() { _dotfiles_grc_wrap ss "$@"; }; fi
if _dotfiles_has_command traceroute; then traceroute() { _dotfiles_grc_wrap traceroute "$@"; }; fi

update_uv_tools() {
  if ! command -v uv >/dev/null 2>&1; then
    printf '%s\n' "update_uv_tools: uv is not installed" >&2
    return 127
  fi

  uv tool upgrade --all "$@"
}

if [ -s "$NVM_DIR/nvm.sh" ]; then
  _nvm_load() {
    local fn

    for fn in _nvm_load nvm node npm npx corepack yarn pnpm; do
      unset -f "$fn" 2>/dev/null || true
    done
    unset fn

    . "$NVM_DIR/nvm.sh"
    [ -r "$NVM_DIR/bash_completion" ] && . "$NVM_DIR/bash_completion"
  }

  nvm() { _nvm_load; nvm "$@"; }
  node() { _nvm_load; node "$@"; }
  npm() { _nvm_load; npm "$@"; }
  npx() { _nvm_load; npx "$@"; }
  corepack() { _nvm_load; corepack "$@"; }
  yarn() { _nvm_load; yarn "$@"; }
  if ! command -v pnpm >/dev/null 2>&1; then
    pnpm() { _nvm_load; pnpm "$@"; }
  fi
fi

unset _dotfiles_bash_has_tty
