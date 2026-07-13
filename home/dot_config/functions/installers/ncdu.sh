dotfiles_install_ncdu() {
  local workdir archive url found rc

  dotfiles_installer_begin ncdu ncdu "$@" || return
  [ "$DOTFILES_INSTALLER_HANDLED" -eq 1 ] && return 0

  if [ "$DOTFILES_INSTALLER_DRY_RUN" -eq 1 ]; then
    dotfiles_installer_log "would download latest ncdu static binary to $DOTFILES_INSTALLER_BIN_DIR/ncdu"
    return 0
  fi

  dotfiles_installer_require_command curl || return
  dotfiles_installer_require_command find || return
  dotfiles_installer_require_command sed || return
  dotfiles_installer_require_command tar || return

  url="$(dotfiles_ncdu_linux_static_url)" || return
  workdir="$(dotfiles_installer_mkworkdir)" || return
  archive="$workdir/ncdu.tar.gz"
  rc=0

  if dotfiles_installer_download_url "$url" "$archive" &&
    command tar -xzf "$archive" -C "$workdir"; then
    found="$(command find "$workdir" -type f -name ncdu -perm -u+x -print | sed -n '1p')"
    if [ -n "$found" ]; then
      dotfiles_installer_install_file "$found" "$DOTFILES_INSTALLER_BIN_DIR/ncdu" || rc=$?
    else
      dotfiles_installer_log "could not find ncdu in upstream static archive"
      rc=1
    fi
  else
    rc=$?
  fi

  rm -rf "$workdir"
  return "$rc"
}
dotfiles_installer_register ncdu dotfiles_install_ncdu ncdu

update_ncdu() {
  dotfiles_install_ncdu --force "$@"
}

dotfiles_ncdu_linux_static_url() {
  local machine pattern page path

  machine="$(uname -m 2>/dev/null | tr '[:upper:]' '[:lower:]')"
  case "$machine" in
    x86_64|amd64)
      pattern='ncdu-[0-9][^"]*-linux-x86_64\.tar\.gz'
      ;;
    aarch64|arm64)
      pattern='ncdu-[0-9][^"]*-linux-aarch64\.tar\.gz'
      ;;
    *)
      dotfiles_installer_log "unsupported ncdu static binary platform: ${machine:-unknown}"
      return 1
      ;;
  esac

  page="$(command curl -fsSL https://dev.yorhel.nl/ncdu)" || return
  path="$(printf '%s\n' "$page" | sed -n "s|.*href=\"\\([^\"]*$pattern\\)\".*|\\1|p" | sed -n '1p')"
  [ -n "$path" ] || {
    dotfiles_installer_log "could not find upstream ncdu static binary download for ${machine:-unknown}"
    return 1
  }

  case "$path" in
    http://*|https://*) printf '%s\n' "$path" ;;
    /*) printf '%s\n' "https://dev.yorhel.nl$path" ;;
    *) printf '%s\n' "https://dev.yorhel.nl/$path" ;;
  esac
}
