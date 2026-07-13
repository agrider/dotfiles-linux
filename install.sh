#!/bin/sh
set -eu

if [ -z "${HOME:-}" ]; then
  printf '%s\n' "install.sh: HOME must be set" >&2
  exit 1
fi

export PATH="${HOME}/.local/bin:${PATH}"
script_dir=$(CDPATH= cd "$(dirname "$0")" && pwd -P)

if ! command -v chezmoi >/dev/null 2>&1; then
  # The /lb installer writes to ./.local/bin, so run it from HOME.
  if command -v curl >/dev/null 2>&1; then
    (cd "$HOME" && sh -c "$(curl -fsLS https://get.chezmoi.io/lb)")
  elif command -v wget >/dev/null 2>&1; then
    (cd "$HOME" && sh -c "$(wget -qO- https://get.chezmoi.io/lb)")
  else
    printf '%s\n' "install.sh: install curl or wget to bootstrap chezmoi" >&2
    exit 1
  fi
fi

backup_before_apply=1
for arg do
  case "$arg" in
    -n|--dry-run|--dry-run=true)
      backup_before_apply=0
      ;;
  esac
done

if [ "$backup_before_apply" -eq 1 ]; then
  "$script_dir/tools/backup-existing-dotfiles.sh" "$script_dir"
fi

chezmoi --source "$script_dir" init --apply "$@"

printf '\n%s\n' "Dotfiles installation completed successfully."
printf '%s\n' "Restart the current shell to load the managed environment and initialize shell plugins:"
printf '%s\n' '  exec env SHELL="$(command -v zsh)" "$(command -v zsh)" -il'
printf '%s\n' "Alternatively, log out and back in to start the configured default shell."
