dotfiles_apt_fast_command() {
  local apt_command

  for apt_command in apt-get apt; do
    if dotfiles_installer_system_command_path "$apt_command" >/dev/null 2>&1; then
      dotfiles_installer_system_command_path "$apt_command"
      return 0
    fi
  done

  return 1
}

dotfiles_apt_fast_installed() {
  [ -x /usr/local/sbin/apt-fast ] &&
    [ -r /etc/apt-fast.conf ] &&
    [ -x "$DOTFILES_INSTALLER_BIN_DIR/apt-fast" ] &&
    command -v aria2c >/dev/null 2>&1
}

dotfiles_apt_fast_status() {
  local apt_command command_path

  if ! apt_command="$(dotfiles_apt_fast_command)"; then
    printf '%-16s skipped apt not available\n' apt-fast
    return 0
  fi

  if dotfiles_apt_fast_installed; then
    printf '%-16s installed %s\n' apt-fast "$DOTFILES_INSTALLER_BIN_DIR/apt-fast"
  elif command_path="$(command -v apt-fast 2>/dev/null)"; then
    printf '%-16s incomplete (found %s; apt=%s)\n' apt-fast "$command_path" "$apt_command"
  else
    printf '%-16s missing (apt=%s)\n' apt-fast "$apt_command"
  fi
}

dotfiles_apt_fast_install_aria2() {
  local package_file apt_command

  package_file="${DOTFILES_INSTALLER_SYSTEM_PACKAGES_FILE:-${XDG_CONFIG_HOME:-$HOME/.config}/dotfiles/system-packages.yaml}"
  apt_command="$1"

  if command -v aria2c >/dev/null 2>&1; then
    return 0
  fi

  dotfiles_installer_prepare_privileged "apt package install for aria2" || return
  dotfiles_installer_run_logged_current "aria2 apt package" \
    dotfiles_installer_install_system_packages "$package_file" apt "$apt_command" aria2
}

dotfiles_apt_fast_source_dir() {
  local workdir found candidate candidate_dir

  workdir="$1"
  found="$(
    command find "$workdir" -type f -name apt-fast -print |
      while IFS= read -r candidate; do
        candidate_dir="${candidate%/*}"
        if [ -r "$candidate_dir/apt-fast.conf" ]; then
          printf '%s\n' "$candidate"
          break
        fi
      done
  )" || return
  [ -n "$found" ] || return 1
  printf '%s\n' "${found%/*}"
}

dotfiles_apt_fast_write_config() {
  local source_config target_config apt_command

  source_config="$1"
  target_config="$2"
  apt_command="$3"

  cat "$source_config" >"$target_config" || return
  {
    printf '\n'
    printf '# Managed by dotfiles installer.\n'
    printf '_APTMGR=%s\n' "$apt_command"
    printf 'DOWNLOADBEFORE=true\n'
  } >>"$target_config"
}

dotfiles_apt_fast_install_system_files() {
  local source_dir config_file

  source_dir="$1"
  config_file="$2"

  dotfiles_installer_run_privileged install -d -m 0755 /usr/local/sbin || return
  dotfiles_installer_run_privileged install -m 0755 "$source_dir/apt-fast" /usr/local/sbin/apt-fast || return
  dotfiles_installer_run_privileged install -m 0644 "$config_file" /etc/apt-fast.conf || return
  dotfiles_installer_run_privileged install -d -m 0755 /usr/local/share/man/man8 /usr/local/share/man/man5 || return

  if [ -r "$source_dir/man/apt-fast.8" ]; then
    dotfiles_installer_run_privileged install -m 0644 "$source_dir/man/apt-fast.8" /usr/local/share/man/man8/apt-fast.8 || return
  fi
  if [ -r "$source_dir/man/apt-fast.conf.5" ]; then
    dotfiles_installer_run_privileged install -m 0644 "$source_dir/man/apt-fast.conf.5" /usr/local/share/man/man5/apt-fast.conf.5 || return
  fi
}

dotfiles_apt_fast_install_path_entry() {
  mkdir -p "$DOTFILES_INSTALLER_BIN_DIR" || return
  ln -sf /usr/local/sbin/apt-fast "$DOTFILES_INSTALLER_BIN_DIR/apt-fast"
}

dotfiles_apt_fast_install_completions() {
  local source_dir zsh_dir bash_dir fish_dir installed

  source_dir="$1"
  installed=0
  zsh_dir="${XDG_DATA_HOME:-$HOME/.local/share}/zsh/completions"
  bash_dir="${BASH_COMPLETION_USER_DIR:-${XDG_DATA_HOME:-$HOME/.local/share}/bash-completion}/completions"
  fish_dir="${XDG_DATA_HOME:-$HOME/.local/share}/fish/vendor_completions.d"

  if [ -r "$source_dir/completions/zsh/_apt-fast" ]; then
    mkdir -p "$zsh_dir" || return
    install -m 0644 "$source_dir/completions/zsh/_apt-fast" "$zsh_dir/_apt-fast" || return
    installed=1
  fi
  if [ -r "$source_dir/completions/bash/apt-fast" ]; then
    mkdir -p "$bash_dir" || return
    install -m 0644 "$source_dir/completions/bash/apt-fast" "$bash_dir/apt-fast" || return
    installed=1
  fi
  if [ -r "$source_dir/completions/fish/apt-fast.fish" ]; then
    mkdir -p "$fish_dir" || return
    install -m 0644 "$source_dir/completions/fish/apt-fast.fish" "$fish_dir/apt-fast.fish" || return
    installed=1
  fi

  [ "$installed" -eq 0 ] || dotfiles_installer_log "installed shell completions for apt-fast"
}

dotfiles_install_apt_fast() {
  local dry_run force check_only apt_command workdir archive source_dir config_file rc

  DOTFILES_INSTALLER_TOOL=apt_fast
  DOTFILES_INSTALLER_COMMAND=apt-fast
  dotfiles_installer_export_managed_environment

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
        dotfiles_installer_log "unexpected argument for apt_fast: $1"
        return 2
        ;;
    esac
  done

  case ":${PATH:-}:" in
    *":$DOTFILES_INSTALLER_BIN_DIR:"*) ;;
    *) PATH="$DOTFILES_INSTALLER_BIN_DIR${PATH:+:$PATH}"; export PATH ;;
  esac

  DOTFILES_INSTALLER_DRY_RUN="$dry_run"
  DOTFILES_INSTALLER_FORCE="$force"
  DOTFILES_INSTALLER_CHECK_ONLY="$check_only"
  DOTFILES_INSTALLER_HANDLED=0

  if [ "$check_only" -eq 1 ]; then
    dotfiles_apt_fast_status
    return 0
  fi

  if ! apt_command="$(dotfiles_apt_fast_command)"; then
    dotfiles_installer_log "apt-fast skipped; apt-get/apt is not available"
    return 0
  fi

  if [ "$force" -eq 0 ] && dotfiles_apt_fast_installed; then
    dotfiles_installer_log "apt-fast already managed at $DOTFILES_INSTALLER_BIN_DIR/apt-fast; use --force to reinstall"
    return 0
  fi

  if [ "$dry_run" -eq 1 ]; then
    dotfiles_installer_log "would install aria2 with $apt_command"
    dotfiles_installer_log "would install apt-fast to /usr/local/sbin/apt-fast and /etc/apt-fast.conf"
    dotfiles_installer_log "would link $DOTFILES_INSTALLER_BIN_DIR/apt-fast to /usr/local/sbin/apt-fast"
    dotfiles_installer_log "would install apt-fast shell completions into user-level XDG completion directories"
    return 0
  fi

  dotfiles_installer_require_command curl || return
  dotfiles_installer_require_command find || return
  dotfiles_installer_require_command install || return
  dotfiles_installer_require_command tar || return

  dotfiles_apt_fast_install_aria2 "$apt_command" || return

  workdir="$(dotfiles_installer_mkworkdir)" || return
  archive="$workdir/apt-fast.tar.gz"
  rc=0

  if dotfiles_installer_download_url "https://github.com/ilikenwf/apt-fast/archive/refs/heads/master.tar.gz" "$archive" &&
    dotfiles_installer_extract_archive "$archive" "$workdir"; then
    source_dir="$(dotfiles_apt_fast_source_dir "$workdir")" || {
      dotfiles_installer_log "could not find apt-fast in upstream source archive"
      rc=1
    }
    if [ "$rc" -eq 0 ]; then
      config_file="$workdir/apt-fast.conf"
      dotfiles_apt_fast_write_config "$source_dir/apt-fast.conf" "$config_file" "$apt_command" &&
        dotfiles_installer_run_logged_current "manual system install" \
          dotfiles_apt_fast_install_system_files "$source_dir" "$config_file" &&
        dotfiles_apt_fast_install_path_entry &&
        dotfiles_apt_fast_install_completions "$source_dir" || rc=$?
    fi
  else
    rc=$?
  fi

  rm -rf "$workdir"
  return "$rc"
}
dotfiles_installer_register apt_fast dotfiles_install_apt_fast apt-fast

update_apt_fast() {
  dotfiles_install_apt_fast --force "$@"
}
