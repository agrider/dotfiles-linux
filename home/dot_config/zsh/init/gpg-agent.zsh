# gpg-agent integration.

_dotfiles_has_command gpgconf || return

_dotfiles_gpg_agent_setup() {
  local tty_path ssh_sock

  tty_path="$(tty 2>/dev/null)" || tty_path=
  if [[ -n "$tty_path" && "$tty_path" != "not a tty" ]]; then
    typeset -gx GPG_TTY="$tty_path"
  fi

  command gpgconf --launch gpg-agent >/dev/null 2>&1 || :

  ssh_sock="$(command gpgconf --list-dirs agent-ssh-socket 2>/dev/null)" || ssh_sock=
  if [[ "$DOTFILES_IS_WSL" == 1 ]]; then
    [[ "${SSH_AUTH_SOCK:-}" == "$ssh_sock" ]] && unset SSH_AUTH_SOCK
  elif [[ -S "$ssh_sock" ]]; then
    typeset -gx SSH_AUTH_SOCK="$ssh_sock"
  fi

  if _dotfiles_has_command gpg-connect-agent; then
    command gpg-connect-agent updatestartuptty /bye >/dev/null 2>&1 || :
  fi
}

_dotfiles_gpg_agent_setup
unfunction _dotfiles_gpg_agent_setup
