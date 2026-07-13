if [[ -z "${BROWSER:-}" ]] && _dotfiles_has_command wslview; then
  export BROWSER=wslview
fi

if _dotfiles_has_command wslview; then
  win-open() {
    wslview "${1:-.}" >/dev/null 2>&1
  }
fi
