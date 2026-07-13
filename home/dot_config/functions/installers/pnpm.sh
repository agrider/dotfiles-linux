dotfiles_install_pnpm() {
  local dry_run force check_only pnpm_home target wrapper workdir archive extract_dir asset_url rc

  DOTFILES_INSTALLER_TOOL=pnpm
  DOTFILES_INSTALLER_COMMAND=pnpm

  if [ -n "${DOTFILES_INSTALL_BIN_DIR:-}" ]; then
    DOTFILES_INSTALLER_BIN_DIR="$DOTFILES_INSTALL_BIN_DIR"
  else
    [ -n "${HOME:-}" ] || {
      dotfiles_installer_log "HOME must be set or DOTFILES_INSTALL_BIN_DIR must be provided"
      return 1
    }
    DOTFILES_INSTALLER_BIN_DIR="$HOME/.local/bin"
  fi

  dry_run=0
  force=0
  check_only=0

  while [ "$#" -gt 0 ]; do
    case "$1" in
      --check)
        check_only=1
        shift
        ;;
      --dry-run)
        dry_run=1
        shift
        ;;
      --force)
        force=1
        shift
        ;;
      --bin-dir)
        [ "$#" -ge 2 ] || {
          dotfiles_installer_log "--bin-dir requires a value"
          return 2
        }
        DOTFILES_INSTALLER_BIN_DIR="$2"
        shift 2
        ;;
      --)
        shift
        break
        ;;
      *)
        dotfiles_installer_log "unexpected argument for pnpm: $1"
        return 2
        ;;
    esac
  done

  case ":${PATH:-}:" in
    *":$DOTFILES_INSTALLER_BIN_DIR:"*) ;;
    *) PATH="$DOTFILES_INSTALLER_BIN_DIR${PATH:+:$PATH}"; export PATH ;;
  esac

  pnpm_home="${PNPM_HOME:-${XDG_DATA_HOME:-${HOME:-}/.local/share}/pnpm}"
  target="$pnpm_home/pnpm"
  wrapper="$DOTFILES_INSTALLER_BIN_DIR/pnpm"

  if [ "$check_only" -eq 1 ]; then
    if [ -x "$target" ]; then
      printf '%-16s installed %s\n' pnpm "$target"
    elif command -v pnpm >/dev/null 2>&1; then
      printf '%-16s missing from %s (found %s)\n' pnpm "$pnpm_home" "$(command -v pnpm)"
    else
      printf '%-16s missing\n' pnpm
    fi
    return 0
  fi

  if [ "$force" -eq 0 ] && [ -x "$target" ] && [ -x "$wrapper" ]; then
    dotfiles_installer_log "pnpm already managed at $target; use --force to reinstall"
    return 0
  fi

  if [ "$dry_run" -eq 1 ]; then
    dotfiles_installer_log "would install standalone pnpm to $target and create $wrapper"
    return 0
  fi

  dotfiles_installer_require_command curl || return
  dotfiles_installer_require_command jq || return
  dotfiles_installer_require_command tar || return
  dotfiles_installer_require_command install || return

  asset_url="$(dotfiles_pnpm_release_url)" || return
  workdir="$(dotfiles_installer_mkworkdir)" || return
  archive="$workdir/pnpm.tar.gz"
  extract_dir="$workdir/pnpm"
  rc=0

  if dotfiles_installer_download_url "$asset_url" "$archive"; then
    mkdir -p "$extract_dir" "$pnpm_home" "$DOTFILES_INSTALLER_BIN_DIR" || rc=$?
    if [ "$rc" -eq 0 ]; then
      dotfiles_installer_extract_archive "$archive" "$extract_dir" || rc=$?
    fi

    if [ "$rc" -eq 0 ]; then
      if [ -f "$extract_dir/pnpm" ] && [ -d "$extract_dir/dist" ]; then
        rm -rf "$pnpm_home/dist" "$pnpm_home/pnpm" &&
          cp -R "$extract_dir/pnpm" "$extract_dir/dist" "$pnpm_home/" &&
          chmod +x "$target" || rc=$?
      else
        dotfiles_installer_log "pnpm release archive did not contain expected pnpm executable and dist directory"
        rc=1
      fi
    fi
  else
    rc=$?
  fi

  if [ "$rc" -eq 0 ]; then
    cat > "$workdir/pnpm-wrapper" <<EOF
#!/bin/sh
PNPM_HOME="\${PNPM_HOME:-$pnpm_home}"
exec "\$PNPM_HOME/pnpm" "\$@"
EOF
    dotfiles_installer_install_file "$workdir/pnpm-wrapper" "$wrapper" || rc=$?
  fi

  rm -rf "$workdir"
  return "$rc"
}
dotfiles_installer_register pnpm dotfiles_install_pnpm pnpm

update_pnpm() {
  dotfiles_install_pnpm --force "$@"
}

dotfiles_pnpm_release_url() {
  local tag version major platform arch libc_suffix

  tag="$(dotfiles_installer_github_latest_tag pnpm/pnpm)" || return
  [ -n "$tag" ] || {
    dotfiles_installer_log "could not determine latest pnpm release"
    return 1
  }
  version="${tag#v}"
  major="$(printf '%s\n' "$version" | sed -E 's/^([0-9]+).*/\1/')"

  platform="$(uname -s 2>/dev/null | tr '[:upper:]' '[:lower:]')"
  case "$platform" in
    linux) platform=linux ;;
    darwin) platform=darwin ;;
    *)
      dotfiles_installer_log "unsupported pnpm standalone platform: ${platform:-unknown}"
      return 1
      ;;
  esac

  arch="$(uname -m 2>/dev/null | tr '[:upper:]' '[:lower:]')"
  case "$arch" in
    x86_64|amd64) arch=x64 ;;
    aarch64|arm64) arch=arm64 ;;
    *)
      dotfiles_installer_log "unsupported pnpm standalone architecture: ${arch:-unknown}"
      return 1
      ;;
  esac

  if [ "$platform" = darwin ] && [ "$arch" = x64 ] && [ "${major:-0}" -ge 11 ] 2>/dev/null; then
    dotfiles_installer_log "pnpm v$version does not publish a working standalone darwin-x64 binary; install via npm, Homebrew, or Corepack on Intel macOS"
    return 1
  fi

  libc_suffix=
  if [ "$platform" = linux ] && ! dotfiles_pnpm_glibc_available; then
    libc_suffix=-musl
  fi

  printf '%s\n' "https://github.com/pnpm/pnpm/releases/download/$tag/pnpm-$platform-$arch$libc_suffix.tar.gz"
}

dotfiles_pnpm_glibc_available() {
  getconf GNU_LIBC_VERSION >/dev/null 2>&1 || ldd --version >/dev/null 2>&1
}
