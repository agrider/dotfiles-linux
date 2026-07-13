dotfiles_install_rustup() {
  local rustup_home cargo_home workdir script rc

  dotfiles_installer_begin rustup rustup "$@" || return

  [ -n "${HOME:-}" ] || {
    dotfiles_installer_log "HOME must be set"
    return 1
  }

  rustup_home="$RUSTUP_HOME"
  cargo_home="$CARGO_HOME"

  if [ "$DOTFILES_INSTALLER_HANDLED" -eq 1 ]; then
    [ "$DOTFILES_INSTALLER_CHECK_ONLY" -eq 1 ] && return 0
    dotfiles_rustup_default_stable "$rustup_home" "$cargo_home" || return
    dotfiles_rustup_link_tools "$cargo_home" "$DOTFILES_INSTALLER_BIN_DIR"
    return
  fi

  if [ "$DOTFILES_INSTALLER_DRY_RUN" -eq 1 ]; then
    dotfiles_installer_log "would install rustup with stable Rust into $rustup_home and $cargo_home"
    return 0
  fi

  if [ -x "$cargo_home/bin/rustup" ]; then
    dotfiles_rustup_update_existing "$rustup_home" "$cargo_home" || return
    dotfiles_rustup_link_tools "$cargo_home" "$DOTFILES_INSTALLER_BIN_DIR"
    return
  fi

  dotfiles_installer_require_command curl || return
  dotfiles_installer_require_command sh || return

  workdir="$(dotfiles_installer_mkworkdir)" || return
  script="$workdir/rustup-init.sh"
  rc=0

  if dotfiles_installer_download_url https://sh.rustup.rs "$script"; then
    dotfiles_installer_run_logged_current "official rustup installer" \
      sh "$script" -y --no-modify-path --profile default --default-toolchain stable || rc=$?
  else
    rc=$?
  fi

  if [ "$rc" -eq 0 ]; then
    dotfiles_rustup_default_stable "$rustup_home" "$cargo_home" || rc=$?
  fi

  if [ "$rc" -eq 0 ]; then
    dotfiles_rustup_ensure_components "$rustup_home" "$cargo_home" || rc=$?
  fi

  if [ "$rc" -eq 0 ]; then
    dotfiles_rustup_link_tools "$cargo_home" "$DOTFILES_INSTALLER_BIN_DIR" || rc=$?
  fi

  rm -rf "$workdir"
  return "$rc"
}
dotfiles_installer_register rustup dotfiles_install_rustup rustup

update_rustup() {
  dotfiles_install_rustup --force "$@"
}

dotfiles_rustup_update_existing() {
  local rustup_home cargo_home rc

  rustup_home="$1"
  cargo_home="$2"
  rc=0

  dotfiles_installer_run_logged_current "rustup self update" \
    "$cargo_home/bin/rustup" self update || rc=$?
  if [ "$rc" -eq 0 ]; then
    dotfiles_installer_run_logged_current "rustup update stable" \
      "$cargo_home/bin/rustup" update stable || rc=$?
  fi
  if [ "$rc" -eq 0 ]; then
    dotfiles_rustup_default_stable "$rustup_home" "$cargo_home" || rc=$?
  fi
  if [ "$rc" -eq 0 ]; then
    dotfiles_rustup_ensure_components "$rustup_home" "$cargo_home" || rc=$?
  fi
  return "$rc"
}

dotfiles_rustup_default_stable() {
  local rustup_home cargo_home

  rustup_home="$1"
  cargo_home="$2"

  [ -x "$cargo_home/bin/rustup" ] || {
    dotfiles_installer_log "rustup installer did not create $cargo_home/bin/rustup"
    return 1
  }

  dotfiles_installer_run_logged_current "rustup default stable" \
    "$cargo_home/bin/rustup" default stable
}

dotfiles_rustup_ensure_components() {
  local rustup_home cargo_home

  rustup_home="$1"
  cargo_home="$2"

  [ -x "$cargo_home/bin/rustup" ] || {
    dotfiles_installer_log "rustup installer did not create $cargo_home/bin/rustup"
    return 1
  }

  dotfiles_installer_run_logged_current "rustup components" \
    "$cargo_home/bin/rustup" component add rustfmt clippy rust-src rust-analyzer
}

dotfiles_rustup_link_tools() {
  local cargo_home bin_dir executable

  cargo_home="$1"
  bin_dir="$2"

  mkdir -p "$bin_dir" || return
  for executable in rustup cargo rustc rustdoc rustfmt cargo-clippy clippy-driver rust-analyzer; do
    [ -x "$cargo_home/bin/$executable" ] || continue
    ln -sf "$cargo_home/bin/$executable" "$bin_dir/$executable" || return
  done

  [ -x "$bin_dir/rustup" ] && [ -x "$bin_dir/cargo" ] && [ -x "$bin_dir/rustc" ] || {
    dotfiles_installer_log "rustup install did not expose rustup, cargo, and rustc in $bin_dir"
    return 1
  }
}
