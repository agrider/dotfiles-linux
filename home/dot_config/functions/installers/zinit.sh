dotfiles_install_zinit() {
  local dry_run force check_only zinit_home parent

  DOTFILES_INSTALLER_TOOL=zinit
  DOTFILES_INSTALLER_COMMAND=zinit

  dry_run=0
  force=0
  check_only=0

  while [ "$#" -gt 0 ]; do
    case "$1" in
      --check)
        check_only=1
        shift
        ;;
      --dry-run)
        dry_run=1
        shift
        ;;
      --force)
        force=1
        shift
        ;;
      --bin-dir)
        [ "$#" -ge 2 ] || {
          dotfiles_installer_log "--bin-dir requires a value"
          return 2
        }
        shift 2
        ;;
      --)
        shift
        break
        ;;
      *)
        dotfiles_installer_log "unexpected argument for zinit: $1"
        return 2
        ;;
    esac
  done

  [ -n "${HOME:-}" ] || {
    dotfiles_installer_log "HOME must be set"
    return 1
  }

  zinit_home="${ZINIT_HOME:-${XDG_DATA_HOME:-$HOME/.local/share}/zinit/zinit.git}"

  if [ "$check_only" -eq 1 ]; then
    if [ -r "$zinit_home/zinit.zsh" ]; then
      printf '%-16s installed %s\n' zinit "$zinit_home/zinit.zsh"
    else
      printf '%-16s missing\n' zinit
    fi
    return 0
  fi

  if [ "$force" -eq 0 ] && [ -r "$zinit_home/zinit.zsh" ]; then
    dotfiles_installer_log "zinit already managed at $zinit_home; use --force to update"
    return 0
  fi

  if [ "$dry_run" -eq 1 ]; then
    dotfiles_installer_log "would clone or update zinit at $zinit_home"
    return 0
  fi

  dotfiles_installer_require_command git || return

  parent="${zinit_home%/*}"
  mkdir -p "$parent" || return

  if [ -d "$zinit_home/.git" ]; then
    dotfiles_installer_run_logged_current "git update" git -C "$zinit_home" pull --ff-only || return
  elif [ -e "$zinit_home" ]; then
    dotfiles_installer_log "$zinit_home exists but is not a git checkout"
    return 1
  else
    dotfiles_installer_run_logged_current "git clone" git clone --depth 1 -- https://github.com/zdharma-continuum/zinit.git "$zinit_home" || return
  fi

  [ -r "$zinit_home/zinit.zsh" ] || {
    dotfiles_installer_log "zinit install completed but $zinit_home/zinit.zsh is unavailable"
    return 1
  }
}
dotfiles_installer_register zinit dotfiles_install_zinit zinit

update_zinit() {
  dotfiles_install_zinit --force "$@"
}
