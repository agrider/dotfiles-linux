dotfiles_install_htop() {
  local workdir archive asset_url source_dir install_prefix rc

  dotfiles_installer_begin htop htop "$@" || return
  [ "$DOTFILES_INSTALLER_HANDLED" -eq 1 ] && return 0

  if [ "$DOTFILES_INSTALLER_DRY_RUN" -eq 1 ]; then
    dotfiles_installer_log "would download, build, and install latest htop release to $DOTFILES_INSTALLER_BIN_DIR/htop"
    return 0
  fi

  dotfiles_installer_require_command cc || return
  dotfiles_installer_require_command make || return
  dotfiles_installer_require_command pkg-config || return
  dotfiles_installer_require_command curl || return
  dotfiles_installer_require_command jq || return
  dotfiles_installer_require_command find || return
  dotfiles_installer_require_command sed || return
  dotfiles_installer_require_command tar || return
  dotfiles_installer_require_command xz || return

  workdir="$(dotfiles_installer_mkworkdir)" || return
  archive="$workdir/htop.tar.xz"
  install_prefix="$(dotfiles_installer_prefix_for_bin_dir)"
  rc=0

  asset_url="$(dotfiles_installer_github_asset_url htop-dev/htop --ext .tar.xz --match htop)" || asset_url=
  if [ -z "$asset_url" ]; then
    dotfiles_installer_log "no matching htop release source archive found"
    rm -rf "$workdir"
    return 1
  fi

  if dotfiles_installer_download_url "$asset_url" "$archive" &&
    dotfiles_installer_extract_archive "$archive" "$workdir"; then
    source_dir="$(command find "$workdir" -mindepth 1 -maxdepth 1 -type d -print | sed -n '1p')"
    if [ -n "$source_dir" ]; then
      dotfiles_installer_run_logged_current "source build" sh -c '
        cd "$1" &&
          sh ./configure --prefix="$2" &&
          make &&
          make install
      ' sh "$source_dir" "$install_prefix" || rc=$?
      if [ "$rc" -eq 0 ]; then
        dotfiles_installer_ensure_managed_command htop || rc=$?
      fi
    else
      dotfiles_installer_log "could not find extracted htop source directory"
      rc=1
    fi
  else
    rc=$?
  fi

  rm -rf "$workdir"
  return "$rc"
}
dotfiles_installer_register htop dotfiles_install_htop htop

update_htop() {
  dotfiles_install_htop --force "$@"
}
