#!/usr/bin/env bash
set -Eeuo pipefail

DEFAULT_USER="dotfiles-test"
MARKER_FILE=".dotfiles-wsl-test-user"

usage() {
  cat <<'USAGE'
Usage: setup-test-user.sh [options]

Create a disposable WSL user, copy this chezmoi working tree into that user's
home, run chezmoi init --apply as that user, and then open a login shell.

Options:
  --user NAME              Test user to create. Defaults to dotfiles-test.
  --password PASSWORD      Password for the disposable test user. Defaults to
                            the test user name; override with
                            DOTFILES_TEST_PASSWORD.
  --shell SHELL            Login shell to test. Accepts a command name or
                            absolute path. Defaults to zsh; override with
                            DOTFILES_TEST_SHELL.
  --source DIR             Chezmoi working tree or source state to copy.
                            Defaults to this repository, then
                            ~/.local/share/chezmoi, then ~/.config/chezmoi.
  --target-source RELPATH  Source path inside the test home. Defaults to
                            .local/share/chezmoi.
  --log FILE               Log file. Defaults to
                            ../../logs/TIME/dotfiles-wsl-test-USER.log.
  --skip-install-tools     Run chezmoi with DOTFILES_INSTALL_TOOLS=0.
  --no-login               Do not open an interactive login shell after setup.
  -h, --help               Show this help.

Environment overrides:
  DOTFILES_TEST_USER
  DOTFILES_TEST_PASSWORD
  DOTFILES_TEST_SHELL
  DOTFILES_TEST_SOURCE
  DOTFILES_TEST_TARGET_SOURCE_REL
  DOTFILES_TEST_LOG
  DOTFILES_INSTALL_TOOLS
  DOTFILES_INSTALL_TOOL_ARGS
  DOTFILES_INSTALL_SUDO_PASSWORD
USAGE
}

die() {
  printf '%s\n' "setup-test-user.sh: $*" >&2
  exit 1
}

log() {
  printf '%s\n' "==> $*"
}

shell_quote_command() {
  local arg first

  first=1
  for arg in "$@"; do
    if [ "$first" -eq 0 ]; then
      printf ' '
    fi
    printf '%q' "$arg"
    first=0
  done
  printf '\n'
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

validate_shell_request() {
  case "$1" in
    ''|*[!a-zA-Z0-9_+./-]*)
      die "invalid shell: $1"
      ;;
  esac
}

shell_command_name() {
  case "$1" in
    nushell)
      printf '%s\n' nu
      ;;
    */*)
      basename -- "$1"
      ;;
    *)
      printf '%s\n' "$1"
      ;;
  esac
}

resolve_shell_on_host() {
  case "$1" in
    */*)
      [ -x "$1" ] && printf '%s\n' "$1"
      ;;
    *)
      command -v "$1" 2>/dev/null || true
      ;;
  esac
}

fallback_shell() {
  if [ -x /bin/bash ]; then
    printf '%s\n' /bin/bash
  elif [ -x /usr/bin/bash ]; then
    printf '%s\n' /usr/bin/bash
  elif [ -x /bin/sh ]; then
    printf '%s\n' /bin/sh
  else
    die "could not find a fallback shell such as bash or sh"
  fi
}

run_as_test_user() {
  if [ "${EUID:-$(id -u)}" -eq 0 ]; then
    command -v runuser >/dev/null 2>&1 || die "runuser is required when running setup as root"
    runuser -u "$test_user" -- "$@"
  else
    sudo -H -u "$test_user" "$@"
  fi
}

sudo_group() {
  if getent group sudo >/dev/null 2>&1; then
    printf '%s\n' sudo
  elif getent group wheel >/dev/null 2>&1; then
    printf '%s\n' wheel
  else
    return 1
  fi
}

is_wsl() {
  [ -n "${WSL_DISTRO_NAME:-}" ] ||
    [ -n "${WSL_INTEROP:-}" ] ||
    { [ -r /proc/sys/kernel/osrelease ] && grep -qi microsoft /proc/sys/kernel/osrelease; }
}

copy_failed_installer_logs() {
  local failed_log dest copied expected_prefix line output_path base
  local -a failed_logs

  [ -n "${log_file:-}" ] && [ -f "$log_file" ] || return 0
  [ -n "${run_log_dir:-}" ] || return 0
  [ -n "${test_home:-}" ] || return 0

  failed_logs=()
  while IFS= read -r line; do
    [ -n "$line" ] || continue
    failed_logs+=("$line")
  done < <(
    sed -n 's/^dotfiles-install: Failed installing .* (exit [0-9][0-9]*; log: \(.*\))$/\1/p' "$log_file" |
      sort -u
  )

  [ "${#failed_logs[@]}" -gt 0 ] || return 0

  dest="$run_log_dir/failed-installers"
  mkdir -p -- "$dest" || return 0

  copied=0
  expected_prefix="$test_home/.local/state/dotfiles/installers/"
  for failed_log in "${failed_logs[@]}"; do
    case "$failed_log" in
      "$expected_prefix"*.log) ;;
      *)
        log "skipping unexpected failed installer log path: $failed_log"
        continue
        ;;
    esac

    base="$(basename -- "$failed_log")"
    output_path="$dest/$base"
    if as_root test -r "$failed_log" && as_root cat "$failed_log" >"$output_path"; then
      chmod 0644 "$output_path" 2>/dev/null || true
      copied=$((copied + 1))
    else
      log "could not copy failed installer log: $failed_log"
    fi
  done

  if [ "$copied" -gt 0 ]; then
    log "copied failed installer logs to $dest"
  fi
}

print_recovery_commands() {
  local retry_command login_command install_script chezmoi_command
  local -a retry_parts login_parts chezmoi_parts

  [ -n "${test_user:-}" ] || return 0
  [ -n "${test_home:-}" ] || getent passwd "$test_user" >/dev/null 2>&1 || return 0

  if [ -n "${test_home:-}" ]; then
    if [ "${installer_retry_available:-0}" -eq 1 ]; then
      install_script="$test_home/.local/libexec/scripts/install-tools.sh"
      retry_parts=(
        sudo -H -u "$test_user" env
        "HOME=$test_home"
        "USER=$test_user"
        "LOGNAME=$test_user"
        "PATH=$test_home/.local/bin:/usr/local/bin:/usr/bin:/bin"
      )

      if [ "$test_password" = "$test_user" ]; then
        retry_parts+=("DOTFILES_INSTALL_SUDO_PASSWORD=$test_password")
      fi

      retry_parts+=("$install_script")
      retry_command="$(shell_quote_command "${retry_parts[@]}")"
      if [ "${DOTFILES_INSTALL_TOOL_ARGS+x}" ]; then
        retry_command="$retry_command $DOTFILES_INSTALL_TOOL_ARGS"
      fi
      log "installer retry command: $retry_command"

      if [ "$test_password" != "$test_user" ]; then
        log "installer retry note: set DOTFILES_INSTALL_SUDO_PASSWORD if privileged installers need the custom disposable password"
      fi
    else
      log "installer retry command unavailable because install-tools was not reached"
    fi

    if [ -n "${target_source:-}" ]; then
      chezmoi_parts=(
        sudo -H -u "$test_user" env
        "HOME=$test_home"
        "USER=$test_user"
        "LOGNAME=$test_user"
        "PATH=$test_home/.local/bin:/usr/local/bin:/usr/bin:/bin"
        "$test_home/.local/bin/chezmoi"
        --source "$target_source"
        --force
        apply
      )
      chezmoi_command="$(shell_quote_command "${chezmoi_parts[@]}")"
      log "chezmoi apply retry command: $chezmoi_command"
    fi
  fi

  if getent passwd "$test_user" >/dev/null 2>&1; then
    login_parts=(sudo -iu "$test_user")
    login_command="$(shell_quote_command "${login_parts[@]}")"
    log "login command: $login_command"
  else
    log "login command unavailable because test user does not exist: $test_user"
  fi
}

print_failure_help_once() {
  local rc

  rc="${1:-1}"
  [ "${failure_help_printed:-0}" -eq 0 ] || return 0
  failure_help_printed=1

  copy_failed_installer_logs || true
  print_recovery_commands "$rc" || true
}

on_exit() {
  local rc

  rc=$?
  if [ "$rc" -ne 0 ]; then
    set +e
    print_failure_help_once "$rc"
  fi
}

script_dir="$(CDPATH= cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
repo_root="$(CDPATH= cd -- "$script_dir/../.." && pwd -P)"

test_user="${DOTFILES_TEST_USER:-$DEFAULT_USER}"
test_password="${DOTFILES_TEST_PASSWORD:-}"
requested_shell="${DOTFILES_TEST_SHELL:-zsh}"
source_dir="${DOTFILES_TEST_SOURCE:-}"
target_source_rel="${DOTFILES_TEST_TARGET_SOURCE_REL:-.local/share/chezmoi}"
log_file="${DOTFILES_TEST_LOG:-}"
run_log_dir=
test_home=
target_source=
failure_help_printed=0
installer_retry_available=0
skip_install_tools=0
open_login=1

trap on_exit EXIT

while [ "$#" -gt 0 ]; do
  case "$1" in
    --user)
      [ "$#" -ge 2 ] || die "--user requires a value"
      test_user="$2"
      shift 2
      ;;
    --password)
      [ "$#" -ge 2 ] || die "--password requires a value"
      test_password="$2"
      shift 2
      ;;
    --shell)
      [ "$#" -ge 2 ] || die "--shell requires a value"
      requested_shell="$2"
      shift 2
      ;;
    --source)
      [ "$#" -ge 2 ] || die "--source requires a value"
      source_dir="$2"
      shift 2
      ;;
    --target-source)
      [ "$#" -ge 2 ] || die "--target-source requires a value"
      target_source_rel="$2"
      shift 2
      ;;
    --log)
      [ "$#" -ge 2 ] || die "--log requires a value"
      log_file="$2"
      shift 2
      ;;
    --skip-install-tools)
      skip_install_tools=1
      shift
      ;;
    --no-login)
      open_login=0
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
validate_shell_request "$requested_shell"
if [ -z "$test_password" ]; then
  test_password="$test_user"
fi

case "$target_source_rel" in
  ''|.|/*|*..*)
    die "--target-source must be a non-empty relative path without '..': $target_source_rel"
    ;;
esac

if ! is_wsl; then
  die "this script is intended to run inside WSL"
fi

requested_shell_command="$(shell_command_name "$requested_shell")"
initial_shell_path="$(resolve_shell_on_host "$requested_shell")"
if [ -z "$initial_shell_path" ]; then
  initial_shell_path="$(fallback_shell)"
  requested_shell_deferred=1
else
  requested_shell_deferred=0
fi

chezmoi_host="$(command -v chezmoi || true)"
[ -n "$chezmoi_host" ] || die "chezmoi is not installed for the initiating user"

if [ -z "$source_dir" ]; then
  if [ -f "$repo_root/.chezmoiroot" ]; then
    source_dir="$repo_root"
  elif [ -d "$HOME/.local/share/chezmoi" ]; then
    source_dir="$HOME/.local/share/chezmoi"
  elif [ -d "$HOME/.config/chezmoi" ]; then
    source_dir="$HOME/.config/chezmoi"
  else
    die "could not find a chezmoi source directory; pass --source DIR"
  fi
fi

source_dir="$(CDPATH= cd -- "$source_dir" && pwd -P)"
[ -d "$source_dir" ] || die "source directory does not exist: $source_dir"
source_state_dir="$source_dir"
if [ -f "$source_dir/.chezmoiroot" ]; then
  IFS= read -r source_state_rel < "$source_dir/.chezmoiroot" || true
  case "$source_state_rel" in
    ''|.|/*|*..*) die "invalid .chezmoiroot in source directory: $source_dir" ;;
  esac
  source_state_dir="$source_dir/$source_state_rel"
fi
[ -d "$source_state_dir/dot_config" ] || die "source directory does not look like this chezmoi source: $source_dir"

timestamp="$(date +%Y%m%d-%H%M%S)"
if [ -z "$log_file" ]; then
  run_log_dir="$repo_root/logs/$timestamp"
  run_log_sequence=2
  while [ -e "$run_log_dir" ]; do
    run_log_dir="$repo_root/logs/$timestamp-$run_log_sequence"
    run_log_sequence=$((run_log_sequence + 1))
  done
  log_file="$run_log_dir/dotfiles-wsl-test-$test_user.log"
fi
log_file="$(mkdir -p -- "$(dirname -- "$log_file")" && CDPATH= cd -- "$(dirname -- "$log_file")" && printf '%s/%s\n' "$PWD" "$(basename -- "$log_file")")"
run_log_dir="$(CDPATH= cd -- "$(dirname -- "$log_file")" && pwd -P)"

exec 3>&1 4>&2
exec > >(tee -a "$log_file") 2>&1

log "log file: $log_file"
log "run log directory: $run_log_dir"
log "repo root: $repo_root"
log "source working tree: $source_dir"
log "source state: $source_state_dir"
log "test user: $test_user"
log "requested login shell: $requested_shell"
if [ "$requested_shell_deferred" -eq 1 ]; then
  log "requested shell is not installed yet; using fallback shell for bootstrap: $initial_shell_path"
else
  log "initial login shell: $initial_shell_path"
fi

if getent passwd "$test_user" >/dev/null; then
  die "user already exists: $test_user; run teardown-test-user.sh first or choose --user"
fi

log "creating user with shell: $initial_shell_path"
as_root useradd --create-home --shell "$initial_shell_path" --user-group "$test_user"
test_sudo_group="$(sudo_group)" || die "could not find a sudo-capable group such as sudo or wheel"
as_root usermod --append --groups "$test_sudo_group" "$test_user"
printf '%s:%s\n' "$test_user" "$test_password" | as_root chpasswd
log "added $test_user to $test_sudo_group; sudo password defaults to the test user name unless overridden"

passwd_entry="$(getent passwd "$test_user")"
test_home="$(printf '%s\n' "$passwd_entry" | cut -d: -f6)"
[ -n "$test_home" ] || die "could not determine home for $test_user"

target_source="$test_home/$target_source_rel"
case "$target_source" in
  "$test_home"/*) ;;
  *) die "refusing target source outside test home: $target_source" ;;
esac

log "copying source to $target_source"
as_root mkdir -p "$(dirname -- "$target_source")"
as_root rm -rf "$target_source"
as_root mkdir -p "$target_source"
tar -C "$source_dir" --exclude='./.git' --exclude='./logs' -cf - . |
  as_root tar -C "$target_source" -xf -

log "installing current chezmoi binary for test user"
as_root mkdir -p "$test_home/.local/bin"
as_root install -m 0755 "$chezmoi_host" "$test_home/.local/bin/chezmoi"

log "writing safety marker"
as_root tee "$test_home/$MARKER_FILE" >/dev/null <<EOF_MARKER
tool=dotfiles-wsl-test-user
user=$test_user
created_at=$timestamp
created_from=$repo_root
source=$source_dir
target_source=$target_source
log=$log_file
run_log_dir=$run_log_dir
requested_shell=$requested_shell
initial_shell=$initial_shell_path
EOF_MARKER

as_root chown -R "$test_user:$test_user" "$test_home"

env_args=()
if [ "$skip_install_tools" -eq 1 ]; then
  env_args+=(DOTFILES_INSTALL_TOOLS=0)
elif [ "${DOTFILES_INSTALL_TOOLS+x}" ]; then
  env_args+=(DOTFILES_INSTALL_TOOLS="$DOTFILES_INSTALL_TOOLS")
fi

if [ "${DOTFILES_INSTALL_TOOL_ARGS+x}" ]; then
  env_args+=(DOTFILES_INSTALL_TOOL_ARGS="$DOTFILES_INSTALL_TOOL_ARGS")
fi

if [ "${DOTFILES_INSTALL_SUDO_PASSWORD+x}" ]; then
  env_args+=(DOTFILES_INSTALL_SUDO_PASSWORD="$DOTFILES_INSTALL_SUDO_PASSWORD")
elif [ ! -t 0 ] || [ ! -t 2 ]; then
  env_args+=(DOTFILES_INSTALL_SUDO_PASSWORD="$test_password")
  log "no full TTY detected; passing disposable test password through DOTFILES_INSTALL_SUDO_PASSWORD"
fi

log "running chezmoi init --apply as $test_user"
set +e
run_as_test_user env \
  HOME="$test_home" \
  USER="$test_user" \
  LOGNAME="$test_user" \
  PATH="$test_home/.local/bin:/usr/local/bin:/usr/bin:/bin" \
  "${env_args[@]}" \
  "$test_home/.local/bin/chezmoi" \
  --source "$target_source" \
  --force \
  init --apply
init_rc=$?
set -e
if [ "$skip_install_tools" -eq 0 ] && [ "${DOTFILES_INSTALL_TOOLS:-1}" != "0" ]; then
  installer_retry_available=1
fi

if [ "$init_rc" -eq 0 ]; then
  log "chezmoi init --apply completed successfully"
else
  log "chezmoi init --apply exited with status $init_rc"
fi

final_shell_path="$initial_shell_path"
resolved_test_shell="$(
  run_as_test_user env \
    HOME="$test_home" \
    USER="$test_user" \
    LOGNAME="$test_user" \
    PATH="$test_home/.local/bin:/usr/local/bin:/usr/bin:/bin" \
    sh -c '
      case "$1" in
        */*) [ -x "$1" ] && printf "%s\n" "$1" ;;
        *) command -v "$1" 2>/dev/null || true ;;
      esac
    ' sh "$requested_shell"
)"

if [ -z "$resolved_test_shell" ] && [ "$requested_shell" != "$requested_shell_command" ]; then
  resolved_test_shell="$(
    run_as_test_user env \
      HOME="$test_home" \
      USER="$test_user" \
      LOGNAME="$test_user" \
      PATH="$test_home/.local/bin:/usr/local/bin:/usr/bin:/bin" \
      sh -c 'command -v "$1" 2>/dev/null || true' sh "$requested_shell_command"
  )"
fi

shell_rc=0
if [ -n "$resolved_test_shell" ]; then
  final_shell_path="$resolved_test_shell"
  if [ "$final_shell_path" != "$initial_shell_path" ]; then
    log "setting final login shell for $test_user: $final_shell_path"
    as_root usermod --shell "$final_shell_path" "$test_user"
  else
    log "final login shell already set: $final_shell_path"
  fi
else
  shell_rc=1
  log "requested shell is still unavailable after chezmoi apply: $requested_shell"
  log "not opening a fallback login shell; this test run did not provision the requested shell"
fi

as_root tee -a "$test_home/$MARKER_FILE" >/dev/null <<EOF_MARKER
final_shell=$final_shell_path
shell_ready=$((shell_rc == 0 ? 1 : 0))
EOF_MARKER

if [ "$init_rc" -ne 0 ]; then
  log "not opening login shell because chezmoi init --apply did not complete"
  log "leaving test user in place for inspection; log file remains at $log_file"
  print_failure_help_once "$init_rc"
  exit "$init_rc"
fi

if [ "$open_login" -eq 0 ]; then
  log "leaving test user in place; log file remains at $log_file"
  exit "$shell_rc"
fi

if [ "$shell_rc" -ne 0 ]; then
  log "leaving test user in place for inspection; log file remains at $log_file"
  print_failure_help_once "$shell_rc"
  exit "$shell_rc"
fi

log "opening login shell as $test_user using $final_shell_path; exit that shell to return"
log "interactive session output will append to $log_file"

exec 1>&3 2>&4
exec 3>&- 4>&-

if command -v script >/dev/null 2>&1; then
  script_command=(script -q -a -f -c "su - $test_user" "$log_file")
  if [ "${EUID:-$(id -u)}" -eq 0 ]; then
    exec "${script_command[@]}"
  fi

  exec sudo -- "${script_command[@]}"
fi

printf '%s\n' "setup-test-user.sh: 'script' command not found; final shell will not be transcripted" >&2
if [ "${EUID:-$(id -u)}" -eq 0 ]; then
  exec su - "$test_user"
fi

exec sudo -- su - "$test_user"
