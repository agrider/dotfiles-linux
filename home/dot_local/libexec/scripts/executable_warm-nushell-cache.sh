#!/bin/sh
set -eu

if [ -z "${HOME:-}" ]; then
  printf '%s\n' "warm-nushell-cache.sh: HOME must be set" >&2
  exit 1
fi

if ! command -v nu >/dev/null 2>&1; then
  exit 0
fi

export XDG_CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"
export XDG_CACHE_HOME="${XDG_CACHE_HOME:-$HOME/.cache}"
export XDG_DATA_HOME="${XDG_DATA_HOME:-$HOME/.local/share}"
export XDG_STATE_HOME="${XDG_STATE_HOME:-$HOME/.local/state}"

config_dir="$XDG_CONFIG_HOME/nushell"
warm_script="$config_dir/warm-cache.nu"

[ -r "$warm_script" ] || exit 0

nu --no-config-file --error-style plain "$warm_script"
