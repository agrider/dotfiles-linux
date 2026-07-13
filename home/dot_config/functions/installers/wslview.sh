dotfiles_install_wslview() {
  dotfiles_installer_begin wslview wslview "$@" || return

  if [ "$DOTFILES_INSTALLER_HANDLED" -eq 1 ]; then
    return 0
  fi

  if [ -x "$DOTFILES_INSTALLER_BIN_DIR/wslview" ]; then
    dotfiles_installer_log "wslview is managed by chezmoi at $DOTFILES_INSTALLER_BIN_DIR/wslview"
    return 0
  fi

  if [ "$DOTFILES_INSTALLER_DRY_RUN" -eq 1 ]; then
    dotfiles_installer_log "would use the chezmoi-managed wslview wrapper at $DOTFILES_INSTALLER_BIN_DIR/wslview"
    return 0
  fi

  dotfiles_installer_log "wslview wrapper is missing; run chezmoi apply to install it"
  return 1
}
dotfiles_installer_register wslview dotfiles_install_wslview wslview

update_wslview() {
  dotfiles_install_wslview "$@"
}
