# Run final Bash integrations that must happen after widgets and prompt setup.

if [ -n "${BLE_VERSION:-}" ]; then
  ble-attach
fi

if declare -F _dotfiles_apply_keybinds >/dev/null 2>&1; then
  _dotfiles_apply_keybinds
fi

if [ -t 0 ] && [ -t 1 ] && command -v direnv >/dev/null 2>&1; then
  _dotfiles_source_generated direnv-hook direnv hook bash || eval "$(direnv hook bash)"
fi
