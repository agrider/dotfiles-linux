# Initialize interactive command-line tools and safe lazy loaders after aliases/functions are available. Prompt setup and syntax highlighting belong in later init files.
if (( DOTFILES_ZSH_HAS_TTY )) && _dotfiles_has_command fzf; then
  export FZF_CTRL_R_COMMAND=
  _dotfiles_source_generated fzf-init fzf --zsh || eval "$(fzf --zsh)"
fi

if (( DOTFILES_ZSH_HAS_TTY )) && _dotfiles_has_command atuin; then
  _dotfiles_source_generated atuin-init atuin init zsh || eval "$(atuin init zsh)"
fi

if _dotfiles_has_command zoxide; then
  _dotfiles_source_generated zoxide-init zoxide init zsh --cmd z || eval "$(zoxide init zsh --cmd z)"
fi

if (( DOTFILES_ZSH_HAS_TTY )) && _dotfiles_has_command navi; then
  _dotfiles_source_generated navi-widget navi widget zsh || eval "$(navi widget zsh)"
fi

if (( DOTFILES_ZSH_HAS_TTY && DOTFILES_ZINIT_AVAILABLE )) && _dotfiles_has_command fzf && _dotfiles_has_command git; then
  _dotfiles_zinit_delayed_light 1 wfxr/forgit
fi

if _dotfiles_has_command cat; then
  cat() {
    if [[ -t 1 && -n "${TERM:-}" && "${TERM:-}" != dumb && "${1:-}" != --help && "${1:-}" != --version ]] && _dotfiles_has_command bat; then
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

  if [[ -t 1 && -n "${TERM:-}" && "${TERM:-}" != dumb ]] && _dotfiles_has_command grc; then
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
  if ! _dotfiles_has_command uv; then
    print -ru2 -- "update_uv_tools: uv is not installed"
    return 127
  fi

  uv tool upgrade --all "$@"
}

if [[ -s "$NVM_DIR/nvm.sh" ]]; then
  _nvm_load() {
    local fn
    for fn in _nvm_load nvm node npm npx corepack yarn pnpm; do
      (( $+functions[$fn] )) && unset -f "$fn"
    done
    unset fn
    source "$NVM_DIR/nvm.sh"
    if [[ -r "$NVM_DIR/bash_completion" ]]; then
      autoload -Uz bashcompinit
      bashcompinit
      source "$NVM_DIR/bash_completion"
    fi
  }

  nvm() { _nvm_load; nvm "$@"; }
  node() { _nvm_load; node "$@"; }
  npm() { _nvm_load; npm "$@"; }
  npx() { _nvm_load; npx "$@"; }
  corepack() { _nvm_load; corepack "$@"; }
  yarn() { _nvm_load; yarn "$@"; }
  if ! _dotfiles_has_command pnpm; then
    pnpm() { _nvm_load; pnpm "$@"; }
  fi
fi
