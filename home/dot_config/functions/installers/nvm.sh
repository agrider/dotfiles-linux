dotfiles_install_nvm() {
  local dry_run force check_only nvm_dir workdir archive source_dir rc node_version

  DOTFILES_INSTALLER_TOOL=nvm
  DOTFILES_INSTALLER_COMMAND=nvm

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
        dotfiles_installer_log "unexpected argument for nvm: $1"
        return 2
        ;;
    esac
  done

  [ -n "${HOME:-}" ] || {
    dotfiles_installer_log "HOME must be set"
    return 1
  }

  nvm_dir="${NVM_DIR:-${XDG_CONFIG_HOME:-$HOME/.config}/nvm}"
  node_version="${DOTFILES_NVM_DEFAULT_VERSION:-lts/*}"

  if [ "$check_only" -eq 1 ]; then
    if [ -r "$nvm_dir/nvm.sh" ] && [ -x "$DOTFILES_INSTALLER_BIN_DIR/node" ]; then
      printf '%-16s installed %s\n' nvm "$nvm_dir/nvm.sh"
      printf '%-16s installed %s\n' node "$DOTFILES_INSTALLER_BIN_DIR/node"
    elif [ -r "$nvm_dir/nvm.sh" ]; then
      printf '%-16s installed %s\n' nvm "$nvm_dir/nvm.sh"
      printf '%-16s missing default node link in %s\n' node "$DOTFILES_INSTALLER_BIN_DIR"
    else
      printf '%-16s missing\n' nvm
    fi
    return 0
  fi

  if [ "$dry_run" -eq 1 ]; then
    dotfiles_installer_log "would install latest nvm release to $nvm_dir, install Node $node_version, and link Node tools into $DOTFILES_INSTALLER_BIN_DIR"
    return 0
  fi

  dotfiles_installer_require_command bash || return

  if [ "$force" -eq 0 ] && [ -r "$nvm_dir/nvm.sh" ]; then
    dotfiles_nvm_link_default_node "$nvm_dir" "$DOTFILES_INSTALLER_BIN_DIR" && return
    dotfiles_nvm_ensure_default_node "$nvm_dir" "$node_version" "$DOTFILES_INSTALLER_BIN_DIR"
    return
  fi

  dotfiles_installer_require_command curl || return
  dotfiles_installer_require_command jq || return
  dotfiles_installer_require_command find || return
  dotfiles_installer_require_command install || return
  dotfiles_installer_require_command sed || return
  dotfiles_installer_require_command tar || return

  workdir="$(dotfiles_installer_mkworkdir)" || return
  archive="$workdir/nvm.tar.gz"
  rc=0

  if dotfiles_installer_download_github_source nvm-sh/nvm "$archive" &&
    dotfiles_installer_extract_archive "$archive" "$workdir"; then
    source_dir="$(command find "$workdir" -mindepth 1 -maxdepth 1 -type d -print | sed -n '1p')"
    if [ -n "$source_dir" ] && [ -r "$source_dir/nvm.sh" ]; then
      mkdir -p "$nvm_dir" &&
        cp -R "$source_dir/." "$nvm_dir/" || rc=$?

      if [ "$rc" -eq 0 ] && [ ! -r "$nvm_dir/nvm.sh" ]; then
        dotfiles_installer_log "nvm install completed but $nvm_dir/nvm.sh is unavailable"
        rc=1
      fi
    else
      dotfiles_installer_log "could not find nvm.sh in upstream nvm source archive"
      rc=1
    fi
  else
    rc=$?
  fi

  if [ "$rc" -eq 0 ]; then
    dotfiles_nvm_ensure_default_node "$nvm_dir" "$node_version" "$DOTFILES_INSTALLER_BIN_DIR" || rc=$?
  fi

  rm -rf "$workdir"
  return "$rc"
}
dotfiles_installer_register nvm dotfiles_install_nvm nvm

update_nvm() {
  dotfiles_install_nvm --force "$@"
}

dotfiles_nvm_link_default_node() {
  local nvm_dir bin_dir

  nvm_dir="$1"
  bin_dir="$2"

  [ -r "$nvm_dir/nvm.sh" ] || return 1

  command bash -c '
    set -e

    nvm_dir=$1
    bin_dir=$2
    export NVM_DIR=$nvm_dir

    . "$NVM_DIR/nvm.sh"
    nvm use --silent default >/dev/null

    node_path=$(command -v node)
    node_bin_dir=${node_path%/*}

    mkdir -p "$bin_dir"
    for executable in node npm npx corepack; do
      [ -x "$node_bin_dir/$executable" ] || continue
      ln -sf "$node_bin_dir/$executable" "$bin_dir/$executable"
    done
  ' dotfiles-nvm "$nvm_dir" "$bin_dir"
}

dotfiles_nvm_ensure_default_node() {
  local nvm_dir node_version bin_dir

  nvm_dir="$1"
  node_version="$2"
  bin_dir="$3"

  [ -r "$nvm_dir/nvm.sh" ] || {
    dotfiles_installer_log "nvm is unavailable at $nvm_dir/nvm.sh"
    return 1
  }

  command bash -c '
    set -e

    nvm_dir=$1
    node_version=$2
    bin_dir=$3
    export NVM_DIR=$nvm_dir

    . "$NVM_DIR/nvm.sh"
    nvm install "$node_version"
    nvm alias default "$node_version"
    nvm use --silent default >/dev/null

    node_path=$(command -v node)
    node_bin_dir=${node_path%/*}

    mkdir -p "$bin_dir"
    for executable in node npm npx corepack; do
      [ -x "$node_bin_dir/$executable" ] || continue
      ln -sf "$node_bin_dir/$executable" "$bin_dir/$executable"
    done
  ' dotfiles-nvm "$nvm_dir" "$node_version" "$bin_dir" || {
    dotfiles_installer_log "nvm installed Node $node_version but node is not available"
    return 1
  }
}
