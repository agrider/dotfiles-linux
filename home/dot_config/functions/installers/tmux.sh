dotfiles_install_tmux() {
  local workdir archive tag source_url source_dir rc

  dotfiles_installer_begin tmux tmux "$@" || return
  [ "$DOTFILES_INSTALLER_HANDLED" -eq 1 ] && return 0

  if [ "$DOTFILES_INSTALLER_DRY_RUN" -eq 1 ]; then
    dotfiles_installer_log "would download, build, and install tmux to $DOTFILES_INSTALLER_BIN_DIR/tmux"
    return 0
  fi

  dotfiles_installer_require_command cc || return
  dotfiles_installer_require_command curl || return
  dotfiles_installer_require_command jq || return
  dotfiles_installer_require_command install || return
  dotfiles_installer_require_command make || return
  dotfiles_installer_require_command pkg-config || return
  dotfiles_installer_require_command bison || return
  dotfiles_installer_require_command find || return
  dotfiles_installer_require_command sed || return
  dotfiles_installer_require_command tar || return

  workdir="$(dotfiles_installer_mkworkdir)" || return
  archive="$workdir/source.tar.gz"
  rc=0

  tag="$(dotfiles_installer_github_latest_tag tmux/tmux)" || tag=
  if [ -z "$tag" ]; then
    dotfiles_installer_log "could not determine latest tmux release tag"
    rc=1
  else
    source_url="https://github.com/tmux/tmux/releases/download/$tag/tmux-$tag.tar.gz"
  fi

  if [ "$rc" -eq 0 ] &&
    dotfiles_installer_download_url "$source_url" "$archive" &&
    command tar -xzf "$archive" -C "$workdir"; then
    source_dir="$(command find "$workdir" -mindepth 1 -maxdepth 1 -type d -print | sed -n '1p')"
    if [ -n "$source_dir" ]; then
      if [ -f "$source_dir/configure" ]; then
        dotfiles_installer_run_logged_current "source build" sh -c '
          cd "$1" &&
            sh ./configure --prefix="$2/prefix" &&
            make &&
            install -m 0755 tmux "$3"
        ' sh "$source_dir" "$workdir" "$DOTFILES_INSTALLER_BIN_DIR/tmux" || rc=$?
      else
        dotfiles_installer_log "tmux release source archive did not include configure"
        rc=1
      fi
    else
      dotfiles_installer_log "could not find extracted tmux source directory"
      rc=1
    fi
  else
    rc=$?
  fi

  rm -rf "$workdir"
  return "$rc"
}
dotfiles_installer_register tmux dotfiles_install_tmux tmux

update_tmux() {
  dotfiles_install_tmux --force "$@"
}
