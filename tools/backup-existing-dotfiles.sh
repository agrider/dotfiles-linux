#!/bin/sh
set -eu

program=${0##*/}

if [ -z "${HOME:-}" ]; then
  printf '%s\n' "$program: HOME must be set" >&2
  exit 1
fi

if [ "$#" -ne 1 ]; then
  printf '%s\n' "usage: $program CHEZMOI_WORKING_TREE" >&2
  exit 2
fi

if ! command -v chezmoi >/dev/null 2>&1; then
  printf '%s\n' "$program: chezmoi is required" >&2
  exit 1
fi

source_root=$(CDPATH= cd -- "$1" && pwd -P)
state_root="${XDG_STATE_HOME:-$HOME/.local/state}/dotfiles"
backup_root="${DOTFILES_BACKUP_DIR:-$state_root/backups}"
marker="${DOTFILES_BACKUP_MARKER:-$state_root/first-install-backup-complete}"

umask 077
mkdir -p "$state_root"

if [ "${DOTFILES_BACKUP_EXISTING:-1}" = 0 ]; then
  printf '%s\n' disabled >"$marker"
  printf '%s\n' "$program: first-install backup disabled by DOTFILES_BACKUP_EXISTING=0" >&2
  exit 0
fi

if [ -r "$marker" ] && [ "${DOTFILES_BACKUP_FORCE:-0}" != 1 ]; then
  previous_backup=$(sed -n '1p' "$marker")
  printf '%s\n' "$program: first-install backup already completed: $previous_backup" >&2
  exit 0
fi

timestamp=$(date -u +%Y%m%dT%H%M%SZ)
backup_dir="$backup_root/$timestamp"
sequence=2
while [ -e "$backup_dir" ]; do
  backup_dir="$backup_root/$timestamp-$sequence"
  sequence=$((sequence + 1))
done

mkdir -p "$backup_dir/home"
status_file="$backup_dir/chezmoi-status.txt"
manifest_file="$backup_dir/manifest.tsv"
metadata_file="$backup_dir/metadata.txt"

workdir=$(mktemp -d "${TMPDIR:-/tmp}/dotfiles-backup.XXXXXX")
trap 'rm -rf "$workdir"' EXIT HUP INT TERM

chezmoi \
  --source "$source_root" \
  --persistent-state "$workdir/chezmoistate.boltdb" \
  --no-tty \
  status \
  --exclude=scripts \
  --path-style=absolute >"$status_file"

: >"$manifest_file"
backed_up=0
while IFS= read -r status_line || [ -n "$status_line" ]; do
  [ "${#status_line}" -ge 4 ] || continue
  target_status=${status_line#?}
  target_status=${target_status%"${target_status#?}"}
  [ "$target_status" != " " ] || continue
  target=${status_line#???}

  case "$target" in
    "$HOME"/*) relative=${target#"$HOME"/} ;;
    *)
      printf '%s\n' "$program: refusing to back up target outside HOME: $target" >&2
      exit 1
      ;;
  esac

  if [ ! -e "$target" ] && [ ! -L "$target" ]; then
    continue
  fi

  backup_target="$backup_dir/home/$relative"
  if [ -d "$target" ] && [ ! -L "$target" ]; then
    mkdir -p "$backup_target"
    entry_type=directory
  else
    mkdir -p "$(dirname -- "$backup_target")"
    cp -a -- "$target" "$backup_target"
    if [ -L "$target" ]; then
      entry_type=symlink
    elif [ -f "$target" ]; then
      entry_type=file
    else
      entry_type=other
    fi
  fi

  printf '%s\t%s\t%s\n' "$target_status" "$entry_type" "$relative" >>"$manifest_file"
  backed_up=$((backed_up + 1))
done <"$status_file"

{
  printf 'created_at=%s\n' "$timestamp"
  printf 'hostname=%s\n' "$(hostname 2>/dev/null || printf unknown)"
  printf 'home=%s\n' "$HOME"
  printf 'source=%s\n' "$source_root"
  printf 'entries=%s\n' "$backed_up"
} >"$metadata_file"

printf '%s\n' "$backup_dir" >"$marker"
printf '%s\n' "$program: backed up $backed_up existing target(s) to $backup_dir" >&2
