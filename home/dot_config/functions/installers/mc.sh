dotfiles_install_mc() {
  local url workdir binary rc

  dotfiles_installer_begin mc mc "$@" || return
  [ "$DOTFILES_INSTALLER_HANDLED" -eq 0 ] || return 0

  if [ "$DOTFILES_INSTALLER_DRY_RUN" -eq 1 ]; then
    dotfiles_installer_log "would download MinIO Client mc to $DOTFILES_INSTALLER_BIN_DIR/mc"
    return 0
  fi

  dotfiles_installer_require_command curl || return
  dotfiles_installer_require_command install || return

  url="$(dotfiles_mc_download_url)" || return
  workdir="$(dotfiles_installer_mkworkdir)" || return
  binary="$workdir/mc"
  rc=0

  if dotfiles_installer_download_url "$url" "$binary"; then
    dotfiles_installer_install_file "$binary" "$DOTFILES_INSTALLER_BIN_DIR/mc" || rc=$?
  else
    rc=$?
  fi

  rm -rf "$workdir"
  return "$rc"
}
dotfiles_installer_register mc dotfiles_install_mc mc

update_mc() {
  dotfiles_install_mc --force "$@"
}

dotfiles_mc_download_url() {
  local kernel machine os arch

  kernel="$(uname -s 2>/dev/null | tr '[:upper:]' '[:lower:]')"
  machine="$(uname -m 2>/dev/null | tr '[:upper:]' '[:lower:]')"

  case "$kernel" in
    linux) os=linux ;;
    darwin) os=darwin ;;
    *)
      dotfiles_installer_log "unsupported MinIO Client platform: ${kernel:-unknown}"
      return 1
      ;;
  esac

  case "$machine" in
    x86_64|amd64) arch=amd64 ;;
    aarch64|arm64) arch=arm64 ;;
    *)
      dotfiles_installer_log "unsupported MinIO Client architecture: ${machine:-unknown}"
      return 1
      ;;
  esac

  printf '%s\n' "https://dl.min.io/client/mc/release/$os-$arch/mc"
}
