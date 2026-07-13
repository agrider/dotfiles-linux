dotfiles_install_blesh() {
  local dry_run force check_only prefix target workdir archive rc

  DOTFILES_INSTALLER_TOOL=blesh
  DOTFILES_INSTALLER_COMMAND=ble.sh

  if [ -n "${DOTFILES_INSTALL_BIN_DIR:-}" ]; then
    DOTFILES_INSTALLER_BIN_DIR="$DOTFILES_INSTALL_BIN_DIR"
  else
    [ -n "${HOME:-}" ] || {
      dotfiles_installer_log "HOME must be set or DOTFILES_INSTALL_BIN_DIR must be provided"
      return 1
    }
    DOTFILES_INSTALLER_BIN_DIR="$HOME/.local/bin"
  fi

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
        DOTFILES_INSTALLER_BIN_DIR="$2"
        shift 2
        ;;
      --)
        shift
        break
        ;;
      *)
        dotfiles_installer_log "unexpected argument for blesh: $1"
        return 2
        ;;
    esac
  done

  case ":${PATH:-}:" in
    *":$DOTFILES_INSTALLER_BIN_DIR:"*) ;;
    *) PATH="$DOTFILES_INSTALLER_BIN_DIR${PATH:+:$PATH}"; export PATH ;;
  esac

  prefix="$(dotfiles_installer_prefix_for_bin_dir)"
  target="$prefix/share/blesh/ble.sh"

  if [ "$check_only" -eq 1 ]; then
    if [ -r "$target" ]; then
      printf '%-16s installed %s\n' blesh "$target"
    elif [ -r /usr/share/blesh/ble.sh ]; then
      printf '%-16s missing from %s (found /usr/share/blesh/ble.sh)\n' blesh "$prefix/share/blesh"
    else
      printf '%-16s missing\n' blesh
    fi
    return 0
  fi

  if [ "$force" -eq 0 ] && [ -r "$target" ]; then
    dotfiles_installer_log "blesh already managed at $target; use --force to reinstall"
    return 0
  fi

  if [ "$dry_run" -eq 1 ]; then
    dotfiles_installer_log "would install ble.sh nightly to $target"
    return 0
  fi

  dotfiles_installer_require_command bash || return
  dotfiles_installer_require_command curl || return
  dotfiles_installer_require_command tar || return
  dotfiles_installer_require_command xz || return

  workdir="$(dotfiles_installer_mkworkdir)" || return
  archive="$workdir/ble-nightly.tar.xz"
  rc=0

  if dotfiles_installer_download_url https://github.com/akinomyoga/ble.sh/releases/download/nightly/ble-nightly.tar.xz "$archive" &&
    dotfiles_installer_extract_archive "$archive" "$workdir"; then
    if [ -f "$workdir/ble-nightly/ble.sh" ]; then
      dotfiles_installer_run_logged_current "nightly installer script" bash "$workdir/ble-nightly/ble.sh" --install "$prefix/share" || rc=$?
      if [ "$rc" -eq 0 ] && [ ! -r "$target" ]; then
        dotfiles_installer_log "ble.sh installer completed but $target is unavailable"
        rc=1
      fi
    else
      dotfiles_installer_log "could not find ble.sh in upstream nightly archive"
      rc=1
    fi
  else
    rc=$?
  fi

  rm -rf "$workdir"
  return "$rc"
}
dotfiles_installer_register blesh dotfiles_install_blesh blesh

update_blesh() {
  local dry_run check_only prefix target

  DOTFILES_INSTALLER_TOOL=blesh
  DOTFILES_INSTALLER_COMMAND=ble.sh

  if [ -n "${DOTFILES_INSTALL_BIN_DIR:-}" ]; then
    DOTFILES_INSTALLER_BIN_DIR="$DOTFILES_INSTALL_BIN_DIR"
  else
    [ -n "${HOME:-}" ] || {
      dotfiles_installer_log "HOME must be set or DOTFILES_INSTALL_BIN_DIR must be provided"
      return 1
    }
    DOTFILES_INSTALLER_BIN_DIR="$HOME/.local/bin"
  fi

  dry_run=0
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
        shift
        ;;
      --bin-dir)
        [ "$#" -ge 2 ] || {
          dotfiles_installer_log "--bin-dir requires a value"
          return 2
        }
        DOTFILES_INSTALLER_BIN_DIR="$2"
        shift 2
        ;;
      --)
        shift
        break
        ;;
      *)
        dotfiles_installer_log "unexpected argument for blesh update: $1"
        return 2
        ;;
    esac
  done

  prefix="$(dotfiles_installer_prefix_for_bin_dir)"
  target="$prefix/share/blesh/ble.sh"

  if [ "$check_only" -eq 1 ]; then
    dotfiles_install_blesh --check --bin-dir "$DOTFILES_INSTALLER_BIN_DIR"
    return
  fi

  if [ ! -r "$target" ]; then
    if [ "$dry_run" -eq 1 ]; then
      dotfiles_installer_log "would install ble.sh nightly to $target"
      return 0
    fi
    dotfiles_installer_log "blesh is not managed at $target; installing instead"
    dotfiles_install_blesh --bin-dir "$DOTFILES_INSTALLER_BIN_DIR"
    return
  fi

  DOTFILES_INSTALLER_DRY_RUN="$dry_run"
  dotfiles_installer_run_logged_current "built-in updater" bash "$target" --update
}
