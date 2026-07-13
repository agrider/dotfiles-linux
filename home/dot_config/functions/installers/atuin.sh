dotfiles_atuin_file_references_legacy_env() {
  local file line

  file="$1"
  [ -r "$file" ] || return 1

  while IFS= read -r line || [ -n "$line" ]; do
    case "$line" in
      *'.atuin/bin/env.fish'*) return 0 ;;
    esac
  done <"$file"

  return 1
}

dotfiles_atuin_remove_legacy_shell_env() {
  local fish_conf_dir file

  fish_conf_dir="${XDG_CONFIG_HOME:-$HOME/.config}/fish/conf.d"
  for file in "$fish_conf_dir/atuin.env.fish" "$fish_conf_dir/atuin.fish"; do
    if dotfiles_atuin_file_references_legacy_env "$file"; then
      rm -f -- "$file" || return
      dotfiles_installer_log "removed legacy Atuin Fish environment fragment: $file"
    fi
  done

  rm -f -- "$HOME/.atuin/bin/env" "$HOME/.atuin/bin/env.fish" || return
  rmdir "$HOME/.atuin/bin" "$HOME/.atuin" 2>/dev/null || true
}

dotfiles_install_atuin() {
  local workdir script fallback rc

  dotfiles_installer_begin atuin atuin "$@" || return
  [ "$DOTFILES_INSTALLER_HANDLED" -eq 1 ] && return 0

  if [ "$DOTFILES_INSTALLER_DRY_RUN" -eq 1 ]; then
    dotfiles_installer_log "would run Atuin binary installer and install atuin to $DOTFILES_INSTALLER_BIN_DIR/atuin"
    return 0
  fi

  dotfiles_installer_require_command curl || return
  dotfiles_installer_require_command sh || return
  dotfiles_installer_require_command install || return

  workdir="$(dotfiles_installer_mkworkdir)" || return
  script="$workdir/atuin-installer.sh"
  fallback="$HOME/.atuin/bin/atuin"
  rc=0

  if dotfiles_installer_download_url https://github.com/atuinsh/atuin/releases/latest/download/atuin-installer.sh "$script"; then
    dotfiles_installer_run_logged_current "official installer script" env CARGO_DIST_FORCE_INSTALL_DIR="$DOTFILES_INSTALLER_BIN_DIR" sh "$script" || rc=$?
    if [ "$rc" -eq 0 ]; then
      if [ ! -x "$DOTFILES_INSTALLER_BIN_DIR/atuin" ] && [ -x "$fallback" ]; then
        dotfiles_installer_install_file "$fallback" "$DOTFILES_INSTALLER_BIN_DIR/atuin" || rc=$?
        if [ "$rc" -eq 0 ]; then
          rm -f "$fallback"
          rmdir "$HOME/.atuin/bin" "$HOME/.atuin" 2>/dev/null || true
        fi
      fi
      if [ "$rc" -eq 0 ]; then
        dotfiles_installer_ensure_managed_command atuin || rc=$?
      fi
      if [ "$rc" -eq 0 ]; then
        dotfiles_atuin_remove_legacy_shell_env || rc=$?
      fi
    fi
  else
    rc=$?
  fi

  rm -rf "$workdir"
  return "$rc"
}
dotfiles_installer_register atuin dotfiles_install_atuin atuin

update_atuin() {
  dotfiles_install_atuin --force "$@"
}
