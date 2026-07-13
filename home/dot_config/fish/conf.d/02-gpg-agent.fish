# gpg-agent integration.

if status is-interactive; and command -q gpgconf
  function _dotfiles_gpg_agent_setup
    set -l tty_path (tty 2>/dev/null)
    if test $status -eq 0; and test -n "$tty_path"; and test "$tty_path" != "not a tty"
      set -gx GPG_TTY "$tty_path"
    end

    command gpgconf --launch gpg-agent >/dev/null 2>&1

    set -l ssh_sock (command gpgconf --list-dirs agent-ssh-socket 2>/dev/null)
    if test "$DOTFILES_IS_WSL" = 1
      if set -q SSH_AUTH_SOCK; and test "$SSH_AUTH_SOCK" = "$ssh_sock"
        set -e SSH_AUTH_SOCK
      end
    else if test -S "$ssh_sock"
      set -gx SSH_AUTH_SOCK "$ssh_sock"
    end

    if command -q gpg-connect-agent
      command gpg-connect-agent updatestartuptty /bye >/dev/null 2>&1
    end
  end

  _dotfiles_gpg_agent_setup
  functions -e _dotfiles_gpg_agent_setup
end
