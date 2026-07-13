#!/bin/sh
set -u

if [ -z "${HOME:-}" ]; then
  printf '%s\n' "warm-shell-cache.sh: HOME must be set" >&2
  exit 1
fi

export XDG_CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"
export XDG_CACHE_HOME="${XDG_CACHE_HOME:-$HOME/.cache}"
export XDG_DATA_HOME="${XDG_DATA_HOME:-$HOME/.local/share}"
export XDG_STATE_HOME="${XDG_STATE_HOME:-$HOME/.local/state}"
export PATH="$HOME/.local/bin:$PATH"

rc=0
for shell_name in zsh bash fish; do
  if command -v "$shell_name" >/dev/null 2>&1; then
    TERM=xterm-256color "$shell_name" -i -c exit </dev/null >/dev/null 2>&1 || rc=1
  fi
done

nu_cache_warmer="$HOME/.local/libexec/scripts/warm-nushell-cache.sh"
if [ -x "$nu_cache_warmer" ]; then
  "$nu_cache_warmer" || rc=1
fi

exit "$rc"
