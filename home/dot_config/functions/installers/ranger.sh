dotfiles_install_ranger() {
  local workdir archive source_dir install_prefix install_dir ranger_wrapper rifle_wrapper rc

  dotfiles_installer_begin ranger ranger "$@" || return
  [ "$DOTFILES_INSTALLER_HANDLED" -eq 1 ] && return 0

  if [ "$DOTFILES_INSTALLER_DRY_RUN" -eq 1 ]; then
    dotfiles_installer_log "would download ranger stable release, install its source tree, and create wrappers in $DOTFILES_INSTALLER_BIN_DIR"
    return 0
  fi

  dotfiles_installer_require_command curl || return
  dotfiles_installer_require_command find || return
  dotfiles_installer_require_command install || return
  dotfiles_installer_require_command python3 || return
  dotfiles_installer_require_command sed || return
  dotfiles_installer_require_command tar || return

  workdir="$(dotfiles_installer_mkworkdir)" || return
  archive="$workdir/ranger-stable.tar.gz"
  install_prefix="$(dotfiles_installer_prefix_for_bin_dir)"
  install_dir="$install_prefix/share/ranger"
  ranger_wrapper="$workdir/ranger"
  rifle_wrapper="$workdir/rifle"
  rc=0

  if dotfiles_installer_download_url https://ranger.github.io/ranger-stable.tar.gz "$archive" &&
    dotfiles_installer_extract_archive "$archive" "$workdir"; then
    source_dir="$(command find "$workdir" -mindepth 1 -maxdepth 1 -type d -name 'ranger-*' -print | sed -n '1p')"
    if [ -n "$source_dir" ]; then
      rm -rf "$install_dir" &&
        mkdir -p "$install_dir" &&
        cp -R "$source_dir/." "$install_dir/" || rc=$?

      if [ "$rc" -eq 0 ]; then
        cat > "$ranger_wrapper" <<'EOF'
#!/bin/sh
script_dir=${0%/*}
prefix=${script_dir%/bin}

if [ -r "$prefix/share/ranger/ranger.py" ]; then
  exec python3 "$prefix/share/ranger/ranger.py" "$@"
else
  data_home=${XDG_DATA_HOME:-${HOME:+$HOME/.local/share}}
fi

if [ -n "${data_home:-}" ] && [ -r "$data_home/ranger/ranger.py" ]; then
  exec python3 "$data_home/ranger/ranger.py" "$@"
else
  printf '%s\n' "ranger wrapper could not find ranger.py" >&2
  exit 127
fi
EOF
        cat > "$rifle_wrapper" <<'EOF'
#!/bin/sh
script_dir=${0%/*}
prefix=${script_dir%/bin}

if [ -r "$prefix/share/ranger/ranger/ext/rifle.py" ]; then
  exec python3 "$prefix/share/ranger/ranger/ext/rifle.py" "$@"
else
  data_home=${XDG_DATA_HOME:-${HOME:+$HOME/.local/share}}
fi

if [ -n "${data_home:-}" ] && [ -r "$data_home/ranger/ranger/ext/rifle.py" ]; then
  exec python3 "$data_home/ranger/ranger/ext/rifle.py" "$@"
else
  printf '%s\n' "rifle wrapper could not find rifle.py" >&2
  exit 127
fi
EOF
        dotfiles_installer_install_file "$ranger_wrapper" "$DOTFILES_INSTALLER_BIN_DIR/ranger" &&
          dotfiles_installer_install_file "$rifle_wrapper" "$DOTFILES_INSTALLER_BIN_DIR/rifle" || rc=$?
      fi
    else
      dotfiles_installer_log "could not find extracted ranger source directory"
      rc=1
    fi
  else
    rc=$?
  fi

  rm -rf "$workdir"
  return "$rc"
}
dotfiles_installer_register ranger dotfiles_install_ranger ranger

update_ranger() {
  dotfiles_install_ranger --force "$@"
}
