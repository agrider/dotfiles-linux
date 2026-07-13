dotfiles_ollama_arch() {
  case "$(uname -m 2>/dev/null)" in
    x86_64|amd64)
      printf '%s\n' amd64
      ;;
    aarch64|arm64)
      printf '%s\n' arm64
      ;;
    *)
      dotfiles_installer_log "unsupported ollama architecture: $(uname -m 2>/dev/null || printf unknown)"
      return 1
      ;;
  esac
}

dotfiles_ollama_has_amd_gpu() {
  case "$(uname -s 2>/dev/null)" in
    Linux)
      ;;
    *)
      return 1
      ;;
  esac

  if command -v lspci >/dev/null 2>&1 && [ -n "$(lspci -d '1002:' 2>/dev/null)" ]; then
    return 0
  fi

  return 1
}

dotfiles_ollama_download_package() {
  local package_name prefix workdir archive version_query url

  package_name="$1"
  prefix="$2"
  workdir="$3"

  version_query=
  [ -z "${OLLAMA_VERSION:-}" ] || version_query="?version=$OLLAMA_VERSION"
  url="https://ollama.com/download/${package_name}.tar.zst${version_query}"
  archive="$workdir/${package_name}.tar.zst"

  dotfiles_installer_download_url "$url" "$archive" || return
  dotfiles_installer_run_logged_current "extract $package_name" \
    sh -c 'zstd -dc "$1" | tar -xf - -C "$2"' sh "$archive" "$prefix"
}

dotfiles_install_ollama() {
  local arch prefix workdir rc

  dotfiles_installer_begin ollama ollama "$@" || return
  [ "$DOTFILES_INSTALLER_HANDLED" -eq 1 ] && return 0

  case "$(uname -s 2>/dev/null)" in
    Linux)
      ;;
    *)
      dotfiles_installer_log "ollama managed install currently supports Linux only"
      return 1
      ;;
  esac

  if [ "$DOTFILES_INSTALLER_DRY_RUN" -eq 1 ]; then
    dotfiles_installer_log "would download and extract Ollama to $(dotfiles_installer_prefix_for_bin_dir)"
    dotfiles_installer_log "would install ollama to $DOTFILES_INSTALLER_BIN_DIR/ollama"
    return 0
  fi

  dotfiles_installer_require_command curl || return
  dotfiles_installer_require_command tar || return
  dotfiles_installer_require_command zstd || return

  arch="$(dotfiles_ollama_arch)" || return
  prefix="$(dotfiles_installer_prefix_for_bin_dir)" || return
  workdir="$(dotfiles_installer_mkworkdir)" || return
  rc=0

  mkdir -p "$prefix/bin" "$prefix/lib" || rc=$?
  if [ "$rc" -eq 0 ]; then
    rm -rf -- "$prefix/lib/ollama" || rc=$?
  fi

  if [ "$rc" -eq 0 ]; then
    dotfiles_ollama_download_package "ollama-linux-$arch" "$prefix" "$workdir" || rc=$?
  fi

  if [ "$rc" -eq 0 ] && [ "$arch" = amd64 ] && dotfiles_ollama_has_amd_gpu; then
    dotfiles_installer_log "AMD GPU detected; installing Ollama ROCm support package"
    dotfiles_ollama_download_package "ollama-linux-$arch-rocm" "$prefix" "$workdir" || rc=$?
  fi

  if [ "$rc" -eq 0 ]; then
    dotfiles_installer_ensure_managed_command ollama || rc=$?
  fi

  rm -rf "$workdir"
  return "$rc"
}
dotfiles_installer_register ollama dotfiles_install_ollama ollama

update_ollama() {
  dotfiles_install_ollama --force "$@"
}
