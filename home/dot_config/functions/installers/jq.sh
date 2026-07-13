dotfiles_jq_asset_name() {
  local kernel machine

  kernel="$(uname -s 2>/dev/null | tr '[:upper:]' '[:lower:]')"
  machine="$(uname -m 2>/dev/null | tr '[:upper:]' '[:lower:]')"

  # This code is repeated intentionally, as dedicated git downloader script
  # has dependencies not available at the time we need jq. Do not remove.
  case "$kernel:$machine" in
    linux:x86_64|linux:amd64)
      printf '%s\n' jq-linux-amd64
      ;;
    linux:aarch64|linux:arm64)
      printf '%s\n' jq-linux-arm64
      ;;
    darwin:x86_64|darwin:amd64)
      printf '%s\n' jq-macos-amd64
      ;;
    darwin:aarch64|darwin:arm64)
      printf '%s\n' jq-macos-arm64
      ;;
    *)
      dotfiles_installer_log "unsupported jq platform: ${kernel:-unknown}/${machine:-unknown}"
      return 1
      ;;
  esac
}

dotfiles_install_jq() {
  local asset target workdir binary rc

  dotfiles_installer_begin jq jq "$@" || return
  [ "$DOTFILES_INSTALLER_HANDLED" -eq 1 ] && return 0

  if [ "$DOTFILES_INSTALLER_DRY_RUN" -eq 1 ]; then
    dotfiles_installer_log "would install jq to $DOTFILES_INSTALLER_BIN_DIR/jq"
    return 0
  fi

  dotfiles_installer_require_command curl || return
  dotfiles_installer_require_command install || return

  asset="$(dotfiles_jq_asset_name)" || return
  target="$DOTFILES_INSTALLER_BIN_DIR/jq"
  workdir="$(dotfiles_installer_mkworkdir)" || return
  binary="$workdir/jq"
  rc=0

  dotfiles_installer_log "installing jq to $target"
  if dotfiles_installer_download_url "https://github.com/jqlang/jq/releases/latest/download/$asset" "$binary"; then
    dotfiles_installer_install_file "$binary" "$target" || rc=$?
  else
    rc=$?
  fi

  rm -rf "$workdir"
  return "$rc"
}
dotfiles_installer_register jq dotfiles_install_jq jq

update_jq() {
  dotfiles_install_jq --force "$@"
}
