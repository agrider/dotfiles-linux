dotfiles_install_go() {
  local go_root workdir metadata version filename checksum archive extract_dir rc

  dotfiles_installer_begin go go "$@" || return

  [ -n "${HOME:-}" ] || {
    dotfiles_installer_log "HOME must be set"
    return 1
  }

  go_root="${DOTFILES_GO_ROOT:-${XDG_DATA_HOME:-$HOME/.local/share}/go}"

  if [ "$DOTFILES_INSTALLER_HANDLED" -eq 1 ]; then
    [ "$DOTFILES_INSTALLER_CHECK_ONLY" -eq 1 ] && return 0
    dotfiles_go_link_tools "$go_root" "$DOTFILES_INSTALLER_BIN_DIR"
    return
  fi

  if [ "$DOTFILES_INSTALLER_DRY_RUN" -eq 1 ]; then
    dotfiles_installer_log "would install latest stable Go release archive to $go_root"
    return 0
  fi

  dotfiles_installer_require_command curl || return
  dotfiles_installer_require_command jq || return
  dotfiles_installer_require_command tar || return

  metadata="$(dotfiles_go_latest_archive_metadata)" || return
  [ -n "$metadata" ] || {
    dotfiles_installer_log "could not find a Go archive for this platform"
    return 1
  }

  set -- $metadata
  version="$1"
  filename="$2"
  checksum="$3"

  [ -n "$version" ] && [ -n "$filename" ] && [ -n "$checksum" ] || {
    dotfiles_installer_log "incomplete Go download metadata"
    return 1
  }

  workdir="$(dotfiles_installer_mkworkdir)" || return
  archive="$workdir/$filename"
  extract_dir="$workdir/extract"
  rc=0

  mkdir -p "$extract_dir" || rc=$?
  if [ "$rc" -eq 0 ]; then
    dotfiles_installer_run_logged_current "Go $version archive download" \
      curl -fsSL --retry 3 --retry-delay 1 -o "$archive" "https://go.dev/dl/$filename" || rc=$?
  fi
  if [ "$rc" -eq 0 ]; then
    dotfiles_go_verify_sha256 "$checksum" "$archive" || rc=$?
  fi
  if [ "$rc" -eq 0 ]; then
    dotfiles_installer_extract_archive "$archive" "$extract_dir" || rc=$?
  fi
  if [ "$rc" -eq 0 ]; then
    if [ -d "$extract_dir/go" ]; then
      mkdir -p "${go_root%/*}" &&
        rm -rf "$go_root.new" &&
        mv "$extract_dir/go" "$go_root.new" &&
        rm -rf "$go_root" &&
        mv "$go_root.new" "$go_root" || rc=$?
    else
      dotfiles_installer_log "Go archive did not contain top-level go directory"
      rc=1
    fi
  fi
  if [ "$rc" -eq 0 ]; then
    dotfiles_go_link_tools "$go_root" "$DOTFILES_INSTALLER_BIN_DIR" || rc=$?
  fi

  rm -rf "$workdir" "$go_root.new"
  return "$rc"
}
dotfiles_installer_register go dotfiles_install_go go

update_go() {
  dotfiles_install_go --force "$@"
}

dotfiles_go_latest_archive_metadata() {
  local go_os go_arch

  go_os="$(dotfiles_go_os)" || return
  go_arch="$(dotfiles_go_arch)" || return

  command curl -fsSL 'https://go.dev/dl/?mode=json' |
    command jq -r --arg os "$go_os" --arg arch "$go_arch" '
      .[] | select(.stable == true) as $release |
      ($release.files[]? |
        select(.kind == "archive" and .os == $os and .arch == $arch) |
        [$release.version, .filename, .sha256] |
        @tsv)
    ' |
    sed -n '1p'
}

dotfiles_go_os() {
  case "$(uname -s 2>/dev/null | tr '[:upper:]' '[:lower:]')" in
    linux) printf '%s\n' linux ;;
    darwin) printf '%s\n' darwin ;;
    freebsd) printf '%s\n' freebsd ;;
    openbsd) printf '%s\n' openbsd ;;
    netbsd) printf '%s\n' netbsd ;;
    *) dotfiles_installer_log "unsupported Go OS: $(uname -s 2>/dev/null)"; return 1 ;;
  esac
}

dotfiles_go_arch() {
  case "$(uname -m 2>/dev/null | tr '[:upper:]' '[:lower:]')" in
    x86_64|amd64) printf '%s\n' amd64 ;;
    aarch64|arm64) printf '%s\n' arm64 ;;
    i386|i686) printf '%s\n' 386 ;;
    armv6l) printf '%s\n' armv6l ;;
    ppc64) printf '%s\n' ppc64 ;;
    ppc64le) printf '%s\n' ppc64le ;;
    riscv64) printf '%s\n' riscv64 ;;
    s390x) printf '%s\n' s390x ;;
    *) dotfiles_installer_log "unsupported Go architecture: $(uname -m 2>/dev/null)"; return 1 ;;
  esac
}

dotfiles_go_verify_sha256() {
  local expected file actual

  expected="$1"
  file="$2"

  if command -v sha256sum >/dev/null 2>&1; then
    actual="$(sha256sum "$file" | awk '{ print $1 }')"
  elif command -v shasum >/dev/null 2>&1; then
    actual="$(shasum -a 256 "$file" | awk '{ print $1 }')"
  else
    dotfiles_installer_log "cannot verify Go archive checksum: missing sha256sum or shasum"
    return 1
  fi

  [ "$actual" = "$expected" ] || {
    dotfiles_installer_log "Go archive checksum mismatch for $file"
    return 1
  }
}

dotfiles_go_link_tools() {
  local go_root bin_dir executable

  go_root="$1"
  bin_dir="$2"

  [ -x "$go_root/bin/go" ] || {
    dotfiles_installer_log "managed Go binary not found at $go_root/bin/go"
    return 1
  }

  mkdir -p "$bin_dir" || return
  for executable in go gofmt; do
    [ -x "$go_root/bin/$executable" ] || continue
    ln -sf "$go_root/bin/$executable" "$bin_dir/$executable" || return
  done
}
