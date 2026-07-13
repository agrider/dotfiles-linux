dotfiles_gdu_release_asset() {
  local kernel machine os arch

  kernel="$(uname -s 2>/dev/null)"
  machine="$(uname -m 2>/dev/null)"

  case "$kernel" in
    Linux) os=linux ;;
    Darwin) os=darwin ;;
    *)
      dotfiles_installer_log "unsupported gdu release platform: ${kernel:-unknown}/${machine:-unknown}"
      return 1
      ;;
  esac

  case "$machine" in
    x86_64|amd64) arch=amd64 ;;
    aarch64|arm64) arch=arm64 ;;
    *)
      dotfiles_installer_log "unsupported gdu release architecture: ${machine:-unknown}"
      return 1
      ;;
  esac

  printf 'gdu_%s_%s.tgz gdu_%s_%s\n' "$os" "$arch" "$os" "$arch"
}

dotfiles_install_gdu() {
  local asset_info archive_name binary_name workdir archive found rc

  dotfiles_installer_begin gdu gdu "$@" || return
  [ "$DOTFILES_INSTALLER_HANDLED" -eq 1 ] && return 0

  if [ "$DOTFILES_INSTALLER_DRY_RUN" -eq 1 ]; then
    dotfiles_installer_log "would download latest gdu release to $DOTFILES_INSTALLER_BIN_DIR/gdu"
    return 0
  fi

  dotfiles_installer_require_command curl || return
  dotfiles_installer_require_command install || return
  dotfiles_installer_require_command tar || return

  asset_info="$(dotfiles_gdu_release_asset)" || return
  set -- $asset_info
  archive_name="$1"
  binary_name="$2"

  workdir="$(dotfiles_installer_mkworkdir)" || return
  archive="$workdir/$archive_name"
  rc=0

  if dotfiles_installer_download_url "https://github.com/dundee/gdu/releases/latest/download/$archive_name" "$archive" &&
    dotfiles_installer_extract_archive "$archive" "$workdir"; then
    found="$(command find "$workdir" -type f -name "$binary_name" -print | sed -n '1p')"
    if [ -n "$found" ]; then
      dotfiles_installer_install_file "$found" "$DOTFILES_INSTALLER_BIN_DIR/gdu" || rc=$?
    else
      dotfiles_installer_log "could not find $binary_name in gdu release archive"
      rc=1
    fi
  else
    rc=$?
  fi

  rm -rf "$workdir"
  return "$rc"
}
dotfiles_installer_register gdu dotfiles_install_gdu gdu

update_gdu() {
  dotfiles_install_gdu --force "$@"
}
