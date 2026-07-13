dotfiles_installer_nvtop_check_linux_gpu_deps() {
  case "$(uname -s 2>/dev/null)" in
    Linux)
      ;;
    *)
      return 0
      ;;
  esac

  if ! pkg-config --exists libdrm; then
    dotfiles_installer_log "nvtop Linux GPU support requires libdrm development headers"
    return 1
  fi

  if ! pkg-config --exists libsystemd && ! pkg-config --exists libudev; then
    dotfiles_installer_log "nvtop Linux GPU support requires libsystemd or libudev development headers"
    return 1
  fi
}

dotfiles_install_nvtop() {
  local workdir archive source_dir install_prefix rc

  dotfiles_installer_begin nvtop nvtop "$@" || return
  [ "$DOTFILES_INSTALLER_HANDLED" -eq 1 ] && return 0

  if [ "$DOTFILES_INSTALLER_DRY_RUN" -eq 1 ]; then
    dotfiles_installer_log "would download, build, and install nvtop to $DOTFILES_INSTALLER_BIN_DIR/nvtop"
    return 0
  fi

  dotfiles_installer_require_command cc || return
  dotfiles_installer_require_command c++ || return
  dotfiles_installer_require_command cmake || return
  dotfiles_installer_require_command ninja || return
  dotfiles_installer_require_command pkg-config || return
  dotfiles_installer_require_command find || return
  dotfiles_installer_require_command sed || return
  dotfiles_installer_require_command tar || return
  dotfiles_installer_nvtop_check_linux_gpu_deps || return

  workdir="$(dotfiles_installer_mkworkdir)" || return
  archive="$workdir/source.tar.gz"
  install_prefix="$(dotfiles_installer_prefix_for_bin_dir)"
  rc=0

  if dotfiles_installer_download_github_source Syllo/nvtop "$archive" &&
    command tar -xzf "$archive" -C "$workdir"; then
    source_dir="$(command find "$workdir" -mindepth 1 -maxdepth 1 -type d -print | sed -n '1p')"
    if [ -n "$source_dir" ]; then
      dotfiles_installer_run_logged_current "source build" sh -c '
        cd "$1" || exit

        case "$(uname -s 2>/dev/null)" in
          Darwin)
            cmake -B build -DCMAKE_INSTALL_PREFIX="$2" -DCMAKE_BUILD_TYPE=Release -DBUILD_TESTING=OFF -DAPPLE_SUPPORT=ON -DNVIDIA_SUPPORT=OFF -DAMDGPU_SUPPORT=OFF -DRADEON_SUPPORT=OFF -DINTEL_SUPPORT=OFF -GNinja
            ;;
          Linux)
            cmake -B build -DCMAKE_INSTALL_PREFIX="$2" -DCMAKE_BUILD_TYPE=Release -DBUILD_TESTING=OFF -DNVIDIA_SUPPORT=ON -DAMDGPU_SUPPORT=ON -DRADEON_SUPPORT=ON -DINTEL_SUPPORT=ON -GNinja
            ;;
          *)
            cmake -B build -DCMAKE_INSTALL_PREFIX="$2" -DCMAKE_BUILD_TYPE=Release -DBUILD_TESTING=OFF -GNinja
            ;;
        esac &&
          ninja -C build install
      ' sh "$source_dir" "$install_prefix" || rc=$?
      if [ "$rc" -eq 0 ]; then
        dotfiles_installer_ensure_managed_command nvtop || rc=$?
      fi
    else
      dotfiles_installer_log "could not find extracted nvtop source directory"
      rc=1
    fi
  else
    rc=$?
  fi

  rm -rf "$workdir"
  return "$rc"
}
dotfiles_installer_register nvtop dotfiles_install_nvtop nvtop

update_nvtop() {
  dotfiles_install_nvtop --force "$@"
}
