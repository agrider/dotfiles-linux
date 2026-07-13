#!/bin/sh
set -u

if [ -z "${HOME:-}" ]; then
  printf '%s\n' "install-tools.sh: HOME must be set" >&2
  exit 1
fi

installers="${XDG_CONFIG_HOME:-$HOME/.config}/functions/installers/_installers.sh"
if [ ! -r "$installers" ]; then
  printf '%s\n' "install-tools.sh: missing installer registry: $installers" >&2
  exit 1
fi

. "$installers"
_dotfiles_installers_refresh_registry || {
  printf '%s\n' "install-tools.sh: could not refresh installer registry" >&2
  exit 1
}

warm_shell_cache=1
for arg in "$@"; do
  case "$arg" in
    --check|--list|--dry-run|-h|--help)
      warm_shell_cache=0
      ;;
  esac
done

install_rc=0
_dotfiles_install_tools_main "$@" || install_rc=$?

warm_rc=0
if [ "$warm_shell_cache" -eq 1 ]; then
  shell_cache_warmer="$HOME/.local/libexec/scripts/warm-shell-cache.sh"
  if [ -x "$shell_cache_warmer" ]; then
    "$shell_cache_warmer" || warm_rc=$?
  fi
fi

if [ "$install_rc" -ne 0 ]; then
  exit "$install_rc"
fi
exit "$warm_rc"
