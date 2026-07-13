DOTFILES_WSLVIEW_COMMAND=
if [ -x "$HOME/.local/bin/wslview" ]; then
  DOTFILES_WSLVIEW_COMMAND="$HOME/.local/bin/wslview"
elif _dotfiles_find_command wslview; then
  DOTFILES_WSLVIEW_COMMAND="$DOTFILES_COMMAND_PATH"
fi

if [ -n "$DOTFILES_WSLVIEW_COMMAND" ]; then
  [ -n "${BROWSER:-}" ] || export BROWSER=wslview
  win-open() {
    "$DOTFILES_WSLVIEW_COMMAND" "${1:-.}" >/dev/null 2>&1
  }
fi
