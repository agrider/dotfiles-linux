#!/bin/sh
set -u

program="${DOTFILES_WSLVIEW_PROGRAM:-wslview}"

usage() {
  cat <<USAGE
Usage: $program [TARGET...]

Open URLs or paths with the Windows default handler from WSL.
USAGE
}

dotfiles_wslview_is_uri() {
  case "$1" in
    http://*|https://*|file://*|mailto:*|ftp://*|ssh://*|vscode://*|obsidian://*)
      return 0
      ;;
    [A-Za-z]:\\*)
      return 0
      ;;
    *)
      return 1
      ;;
  esac
}

dotfiles_wslview_target() {
  dotfiles_wslview_target_value="${1:-.}"

  if dotfiles_wslview_is_uri "$dotfiles_wslview_target_value"; then
    printf '%s\n' "$dotfiles_wslview_target_value"
    return 0
  fi

  if command -v wslpath >/dev/null 2>&1; then
    case "$dotfiles_wslview_target_value" in
      /*|.|..|./*|../*)
        dotfiles_wslview_converted="$(wslpath -aw "$dotfiles_wslview_target_value" 2>/dev/null)" && {
          printf '%s\n' "$dotfiles_wslview_converted"
          return 0
        }
        ;;
    esac
  fi

  printf '%s\n' "$dotfiles_wslview_target_value"
}

dotfiles_wslview_open_one() {
  dotfiles_wslview_open_target="$(dotfiles_wslview_target "$1")" || return

  if command -v powershell.exe >/dev/null 2>&1; then
    powershell.exe -NoProfile -NonInteractive \
      -Command '& { param([string]$Target) Start-Process -FilePath $Target }' \
      "$dotfiles_wslview_open_target" >/dev/null 2>&1
  elif command -v explorer.exe >/dev/null 2>&1; then
    explorer.exe "$dotfiles_wslview_open_target" >/dev/null 2>&1
  elif command -v cmd.exe >/dev/null 2>&1; then
    cmd.exe /C start "" "$dotfiles_wslview_open_target" >/dev/null 2>&1
  else
    printf '%s\n' "$program: no Windows interop opener found" >&2
    return 127
  fi
}

while [ "$#" -gt 0 ]; do
  case "$1" in
    -h|--help)
      usage
      exit 0
      ;;
    --version)
      printf '%s\n' "$program managed by dotfiles"
      exit 0
      ;;
    --)
      shift
      break
      ;;
    -*)
      printf '%s\n' "$program: unsupported option: $1" >&2
      usage >&2
      exit 2
      ;;
    *)
      break
      ;;
  esac
done

if [ "$#" -eq 0 ]; then
  set -- .
fi

rc=0
for target in "$@"; do
  dotfiles_wslview_open_one "$target" || rc=$?
done

exit "$rc"
