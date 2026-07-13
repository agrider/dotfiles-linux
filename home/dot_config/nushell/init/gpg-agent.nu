# gpg-agent integration.

def --env _dotfiles_gpg_agent_setup [] {
  if (which gpgconf | is-empty) {
    return
  }

  let tty_result = (^tty | complete)
  let tty_stdout = ($tty_result.stdout | str trim)
  if (($tty_result.exit_code == 0) and ($tty_stdout != "") and ($tty_stdout != "not a tty")) {
    $env.GPG_TTY = $tty_stdout
  }

  ^gpgconf --launch gpg-agent | complete | ignore

  let ssh_result = (^gpgconf --list-dirs agent-ssh-socket | complete)
  let ssh_sock = ($ssh_result.stdout | str trim)
  if (($env.DOTFILES_IS_WSL? | default "0") == "1") {
    if (($ssh_sock != "") and (($env.SSH_AUTH_SOCK? | default "") == $ssh_sock)) {
      hide-env SSH_AUTH_SOCK
    }
  } else if (($ssh_result.exit_code == 0) and ($ssh_sock != "") and ($ssh_sock | path exists)) {
    $env.SSH_AUTH_SOCK = $ssh_sock
  }

  if (which gpg-connect-agent | is-not-empty) {
    ^gpg-connect-agent updatestartuptty /bye | complete | ignore
  }
}

_dotfiles_gpg_agent_setup
hide _dotfiles_gpg_agent_setup
