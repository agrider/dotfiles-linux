#!/usr/bin/env bash
set -Eeuo pipefail

DEFAULT_USER="dotfiles-test"
MARKER_FILE=".dotfiles-wsl-test-user"

usage() {
  cat <<'USAGE'
Usage: teardown-test-user.sh [options]

Remove the disposable WSL user created by setup-test-user.sh. The script only
removes a user whose home contains the setup marker file. Repo logs are left
untouched.

Options:
  --user NAME  Test user to remove. Defaults to dotfiles-test.
  --kill       Kill running processes owned by the test user before removal.
  -h, --help   Show this help.

Environment override:
  DOTFILES_TEST_USER
USAGE
}

die() {
  printf '%s\n' "teardown-test-user.sh: $*" >&2
  exit 1
}

log() {
  printf '%s\n' "==> $*"
}

safe_home_path() {
  case "$1" in
    ''|/|/home|/home/|.)
      return 1
      ;;
    /*)
      return 0
      ;;
    *)
      return 1
      ;;
  esac
}

as_root() {
  if [ "${EUID:-$(id -u)}" -eq 0 ]; then
    "$@"
  else
    sudo "$@"
  fi
}

validate_user() {
  case "$1" in
    ''|*[!a-zA-Z0-9_-]*|[0-9-]*)
      die "invalid user name: $1"
      ;;
  esac
}

remove_test_group_if_unused() {
  if getent group "$test_user" >/dev/null 2>&1; then
    log "removing test group if unused: $test_user"
    as_root groupdel "$test_user" 2>/dev/null || true
  fi
}

test_user="${DOTFILES_TEST_USER:-$DEFAULT_USER}"
kill_processes=0

while [ "$#" -gt 0 ]; do
  case "$1" in
    --user)
      [ "$#" -ge 2 ] || die "--user requires a value"
      test_user="$2"
      shift 2
      ;;
    --kill)
      kill_processes=1
      shift
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      die "unknown option: $1"
      ;;
  esac
done

validate_user "$test_user"

passwd_entry="$(getent passwd "$test_user" || true)"
if [ -z "$passwd_entry" ]; then
  orphan_home="/home/$test_user"
  orphan_marker="$orphan_home/$MARKER_FILE"
  if as_root test -f "$orphan_marker" &&
    as_root grep -qx 'tool=dotfiles-wsl-test-user' "$orphan_marker"; then
    safe_home_path "$orphan_home" || die "refusing to remove unsafe orphan home path: $orphan_home"
    log "user does not exist; removing marked orphan home: $orphan_home"
    as_root rm -rf --one-file-system "$orphan_home"
    remove_test_group_if_unused
    log "removed orphan home for $test_user; repo logs were not touched"
    exit 0
  fi

  log "user does not exist: $test_user"
  exit 0
fi

test_home="$(printf '%s\n' "$passwd_entry" | cut -d: -f6)"
[ -n "$test_home" ] || die "could not determine home for $test_user"

marker="$test_home/$MARKER_FILE"
as_root test -f "$marker" || die "refusing to remove $test_user; missing marker: $marker"
as_root grep -qx 'tool=dotfiles-wsl-test-user' "$marker" ||
  die "refusing to remove $test_user; marker does not match setup-test-user.sh"
safe_home_path "$test_home" || die "refusing to remove unsafe home path: $test_home"

if command -v pgrep >/dev/null 2>&1 && pgrep -u "$test_user" >/dev/null 2>&1; then
  if [ "$kill_processes" -eq 1 ]; then
    log "killing processes owned by $test_user"
    as_root pkill -TERM -u "$test_user" || true
    sleep 2
    if pgrep -u "$test_user" >/dev/null 2>&1; then
      as_root pkill -KILL -u "$test_user" || true
    fi
  else
    die "$test_user has running processes; exit its shells or rerun with --kill"
  fi
fi

log "removing test user: $test_user"
if command -v deluser >/dev/null 2>&1; then
  as_root deluser "$test_user"
else
  as_root userdel "$test_user"
fi

if [ -e "$test_home" ]; then
  log "removing marked test home: $test_home"
  as_root rm -rf --one-file-system "$test_home"
fi

remove_test_group_if_unused

log "removed $test_user; repo logs were not touched"
