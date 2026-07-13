#!/bin/sh

if ! command -v ranger >/dev/null 2>&1; then
  printf '%s\n' 'ranger-zoxide: ranger is not installed' >&2
  exit 127
fi

if [ "$#" -eq 0 ]; then
  exec ranger
fi

case "$1" in
  -*) exec ranger "$@" ;;
esac

if [ -d "$1" ]; then
  exec ranger "$@"
fi

if ! command -v zoxide >/dev/null 2>&1; then
  printf '%s\n' 'ranger-zoxide: zoxide is not installed' >&2
  exit 127
fi

target=$(zoxide query -- "$@") || exit $?
if [ -z "$target" ]; then
  printf '%s\n' 'ranger-zoxide: zoxide returned an empty path' >&2
  exit 1
fi

exec ranger "$target"
