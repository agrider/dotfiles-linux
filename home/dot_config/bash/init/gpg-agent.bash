# gpg-agent integration.

command -v gpgconf >/dev/null 2>&1 || return 0

_dotfiles_gpg_agent_setup() {
  local tty_path ssh_sock

  tty_path="$(tty 2>/dev/null)" || tty_path=
  if [ -n "$tty_path" ] && [ "$tty_path" != "not a tty" ]; then
    export GPG_TTY="$tty_path"
  fi

  command gpgconf --launch gpg-agent >/dev/null 2>&1 || :

  ssh_sock="$(command gpgconf --list-dirs agent-ssh-socket 2>/dev/null)" || ssh_sock=
  if [ "$DOTFILES_IS_WSL" = 1 ]; then
    if [ "${SSH_AUTH_SOCK:-}" = "$ssh_sock" ]; then
      unset SSH_AUTH_SOCK
    fi
  elif [ -S "$ssh_sock" ]; then
    export SSH_AUTH_SOCK="$ssh_sock"
  fi

  if command -v gpg-connect-agent >/dev/null 2>&1; then
    command gpg-connect-agent updatestartuptty /bye >/dev/null 2>&1 || :
  fi
}

_dotfiles_gpg_agent_setup
unset -f _dotfiles_gpg_agent_setup
