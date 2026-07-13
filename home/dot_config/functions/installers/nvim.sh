dotfiles_nvim_release_asset() {
  local kernel machine

  kernel="$(uname -s 2>/dev/null)"
  machine="$(uname -m 2>/dev/null)"

  case "$kernel:$machine" in
    Linux:x86_64|Linux:amd64)
      printf '%s %s\n' nvim-linux-x86_64.tar.gz nvim-linux-x86_64
      ;;
    Linux:aarch64|Linux:arm64)
      printf '%s %s\n' nvim-linux-arm64.tar.gz nvim-linux-arm64
      ;;
    Darwin:x86_64|Darwin:amd64)
      printf '%s %s\n' nvim-macos-x86_64.tar.gz nvim-macos-x86_64
      ;;
    Darwin:aarch64|Darwin:arm64)
      printf '%s %s\n' nvim-macos-arm64.tar.gz nvim-macos-arm64
      ;;
    *)
      dotfiles_installer_log "unsupported Neovim release platform: $kernel/$machine"
      return 1
      ;;
  esac
}

dotfiles_install_nvim_release() {
  local release_info asset top_dir workdir archive data_home install_dir next_dir source_dir launcher rc

  if [ "$DOTFILES_INSTALLER_DRY_RUN" -eq 1 ]; then
    dotfiles_installer_log "would download latest Neovim release and install nvim to $DOTFILES_INSTALLER_BIN_DIR/nvim"
    return 0
  fi

  dotfiles_installer_require_command curl || return
  dotfiles_installer_require_command install || return
  dotfiles_installer_require_command tar || return

  release_info="$(dotfiles_nvim_release_asset)" || return
  set -- $release_info
  asset="$1"
  top_dir="$2"

  data_home="${XDG_DATA_HOME:-$HOME/.local/share}"
  install_dir="$data_home/nvim-app"
  next_dir="$install_dir.next.$$"

  workdir="$(dotfiles_installer_mkworkdir)" || return
  archive="$workdir/$asset"
  launcher="$workdir/nvim"
  rc=0

  if dotfiles_installer_download_url "https://github.com/neovim/neovim/releases/latest/download/$asset" "$archive" &&
    dotfiles_installer_extract_archive "$archive" "$workdir"; then
    source_dir="$workdir/$top_dir"
    if [ ! -x "$source_dir/bin/nvim" ]; then
      dotfiles_installer_log "Neovim archive did not contain expected binary: $top_dir/bin/nvim"
      rc=1
    else
      rm -rf "$next_dir"
      mkdir -p "${install_dir%/*}" || rc=$?
      if [ "$rc" -eq 0 ]; then
        mv "$source_dir" "$next_dir" || rc=$?
      fi
      if [ "$rc" -eq 0 ]; then
        rm -rf "$install_dir" && mv "$next_dir" "$install_dir" || rc=$?
      fi
      if [ "$rc" -eq 0 ] && [ "$(uname -s 2>/dev/null)" = Darwin ] && command -v xattr >/dev/null 2>&1; then
        xattr -cr "$install_dir" || true
      fi
      if [ "$rc" -eq 0 ]; then
        {
          printf '%s\n' '#!/bin/sh'
          printf '%s\n' 'app_dir="${XDG_DATA_HOME:-$HOME/.local/share}/nvim-app"'
          printf '%s\n' 'if [ -x "$app_dir/bin/nvim" ]; then'
          printf '%s\n' '  exec "$app_dir/bin/nvim" "$@"'
          printf '%s\n' 'fi'
          printf '%s\n' 'printf "%s\n" "nvim launcher: missing $app_dir/bin/nvim" >&2'
          printf '%s\n' 'exit 127'
        } >"$launcher" || rc=$?
      fi
      if [ "$rc" -eq 0 ]; then
        dotfiles_installer_install_file "$launcher" "$DOTFILES_INSTALLER_BIN_DIR/nvim" || rc=$?
      fi
    fi
  else
    rc=$?
  fi

  rm -rf "$next_dir" "$workdir"
  return "$rc"
}

dotfiles_bootstrap_astronvim() {
  local config_home nvim state_dir stamp_file fingerprint recorded_fingerprint force

  [ "$DOTFILES_INSTALLER_DRY_RUN" -eq 0 ] || return 0

  force=0
  [ "${1:-}" = --force ] && force=1
  config_home="${XDG_CONFIG_HOME:-$HOME/.config}"
  nvim="$DOTFILES_INSTALLER_BIN_DIR/nvim"

  [ -x "$nvim" ] || return 0
  [ -r "$config_home/nvim/init.lua" ] || return 0

  state_dir="${XDG_STATE_HOME:-$HOME/.local/state}/dotfiles"
  stamp_file="$state_dir/astronvim-bootstrap.cksum"
  fingerprint="$({
    printf '%s\n' 'astronvim-bootstrap-v1' '+Lazy! restore' '+MasonToolsInstallSync'
    "$nvim" --version 2>/dev/null | sed -n '1p'
    find "$config_home/nvim" -type f -exec cksum {} \; 2>/dev/null | LC_ALL=C sort
  } | cksum | awk '{ print $1 ":" $2 }')" || return 1

  recorded_fingerprint=
  if [ -r "$stamp_file" ]; then
    IFS= read -r recorded_fingerprint <"$stamp_file" || recorded_fingerprint=
  fi
  if [ "$force" -eq 0 ] && [ -n "$fingerprint" ] && [ "$fingerprint" = "$recorded_fingerprint" ]; then
    return 0
  fi

  dotfiles_installer_run_logged_current "AstroNvim bootstrap" "$nvim" --headless \
    '+Lazy! restore' \
    '+MasonToolsInstallSync' \
    '+qa' || return

  mkdir -p "$state_dir" || return
  printf '%s\n' "$fingerprint" >"$stamp_file.tmp.$$" || return
  mv -f "$stamp_file.tmp.$$" "$stamp_file"
}

dotfiles_nvim_python_provider_ready() {
  command -v python3 >/dev/null 2>&1 &&
    python3 -c 'import pynvim' >/dev/null 2>&1
}

dotfiles_nvim_install_node_provider() {
  local npm_prefix provider

  if [ "$DOTFILES_INSTALLER_FORCE" -eq 0 ] && command -v neovim-node-host >/dev/null 2>&1; then
    dotfiles_installer_log "nvim Node provider already installed"
    return 0
  fi

  dotfiles_installer_require_command npm || return
  npm_prefix="$(npm prefix -g 2>/dev/null)" || {
    dotfiles_installer_log "could not determine npm global prefix"
    return 1
  }
  provider="$npm_prefix/bin/neovim-node-host"

  if [ "$DOTFILES_INSTALLER_FORCE" -eq 0 ] &&
    npm list -g --depth=0 neovim >/dev/null 2>&1 &&
    [ -x "$provider" ]; then
    dotfiles_installer_install_file "$provider" "$DOTFILES_INSTALLER_BIN_DIR/neovim-node-host"
    return
  fi

  dotfiles_installer_run_logged_current "Node Neovim provider" npm install -g neovim || return

  [ -x "$provider" ] || {
    dotfiles_installer_log "Node Neovim provider install completed but $provider is unavailable"
    return 1
  }

  dotfiles_installer_install_file "$provider" "$DOTFILES_INSTALLER_BIN_DIR/neovim-node-host"
}

dotfiles_nvim_install_ruby_provider() {
  local gem_home gem_bin provider

  if [ "$DOTFILES_INSTALLER_FORCE" -eq 0 ] && command -v neovim-ruby-host >/dev/null 2>&1; then
    dotfiles_installer_log "nvim Ruby provider already installed"
    return 0
  fi

  dotfiles_installer_require_command gem || return
  gem_home="$(gem env user_gemhome 2>/dev/null)" || {
    dotfiles_installer_log "could not determine Ruby user gem home"
    return 1
  }
  gem_bin="$gem_home/bin"
  provider="$gem_bin/neovim-ruby-host"

  if [ "$DOTFILES_INSTALLER_FORCE" -eq 1 ] || [ ! -x "$provider" ]; then
    dotfiles_installer_run_logged_current "Ruby Neovim provider" gem install --user-install neovim || return
  fi

  [ -x "$provider" ] || {
    dotfiles_installer_log "Ruby Neovim provider install completed but $provider is unavailable"
    return 1
  }

  dotfiles_installer_install_file "$provider" "$DOTFILES_INSTALLER_BIN_DIR/neovim-ruby-host"
}

dotfiles_bootstrap_nvim_providers() {
  [ "$DOTFILES_INSTALLER_DRY_RUN" -eq 0 ] || {
    dotfiles_installer_log "would install Neovim provider packages for Node and Ruby"
    return 0
  }

  if dotfiles_nvim_python_provider_ready; then
    dotfiles_installer_log "nvim Python provider already installed"
  else
    dotfiles_installer_log "nvim Python provider is unavailable after system dependency installation"
  fi

  dotfiles_nvim_install_node_provider || {
    dotfiles_installer_log "optional Neovim Node provider install failed; continuing"
  }
  dotfiles_nvim_install_ruby_provider || {
    dotfiles_installer_log "optional Neovim Ruby provider install failed; continuing"
  }
  return 0
}

dotfiles_install_nvim() {
  dotfiles_installer_begin nvim nvim "$@" || return
  if [ "$DOTFILES_INSTALLER_HANDLED" -eq 1 ]; then
    [ "$DOTFILES_INSTALLER_CHECK_ONLY" -eq 1 ] && return 0
    dotfiles_bootstrap_nvim_providers
    dotfiles_bootstrap_astronvim
    return
  fi
  dotfiles_install_nvim_release || return
  dotfiles_bootstrap_nvim_providers
  dotfiles_bootstrap_astronvim --force
}
dotfiles_installer_register nvim dotfiles_install_nvim nvim

update_nvim() {
  dotfiles_install_nvim --force "$@"
}

update_astronvim() {
  local nvim

  nvim="$DOTFILES_INSTALLER_BIN_DIR/nvim"
  [ -x "$nvim" ] || nvim="$(command -v nvim 2>/dev/null || true)"
  [ -n "$nvim" ] || {
    printf '%s\n' "update_astronvim: nvim is not installed" >&2
    return 127
  }

  "$nvim" --headless '+AstroUpdate' +qa
}
