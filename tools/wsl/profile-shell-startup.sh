#!/usr/bin/env bash
set -Eeuo pipefail

DEFAULT_RUNS=20
DEFAULT_ZPROF_LINES=80

usage() {
  cat <<'USAGE'
Usage: profile-shell-startup.sh [options]

Profile shell startup for the current user, or re-run as a WSL test user. The
script records repeated interactive startup timings. For zsh, it also records a
zprof report.

Options:
  --user NAME          Run the profile as NAME. On WSL, wsl.exe is used first;
                       otherwise the script falls back to sudo/su.
  --shell SHELL        Shell to profile. Accepts a command name or absolute
                       path. Defaults to zsh.
  --runs N            Number of startup timing runs. Defaults to 20.
  --zprof-lines N     Number of zprof output lines to keep. Defaults to 80.
  --log FILE          Log file. Defaults to ../../logs/dotfiles-SHELL-profile-USER-TIME.log.
  -h, --help          Show this help.

Environment:
  DOTFILES_PROFILE_SHELL    Shell to profile. Compatibility fallback:
                            DOTFILES_ZSH_PROFILE_SHELL.
  DOTFILES_PROFILE_LOG
  DOTFILES_PROFILE_RUNS
  DOTFILES_PROFILE_LINES
  DOTFILES_SUDO_PASSWORD    Password for the invoking user's sudo prompt when
                            --user is used from a noninteractive session.
  DOTFILES_TARGET_PASSWORD  Password for the target user when falling back to
                            su instead of sudo.
  DOTFILES_TEST_PASSWORD    Compatibility fallback for DOTFILES_TARGET_PASSWORD.
                            For --user, sudo normally asks for the invoking
                            user's password, while su asks for the target
                            user's password.
USAGE
}

die() {
  printf '%s\n' "profile-shell-startup.sh: $*" >&2
  exit 1
}

validate_count() {
  case "$2" in
    ''|*[!0-9]*)
      die "$1 must be a positive integer"
      ;;
  esac
  [ "$2" -gt 0 ] || die "$1 must be a positive integer"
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

resolve_shell() {
  case "$1" in
    */*)
      [ -x "$1" ] && printf '%s\n' "$1"
      ;;
    *)
      command -v "$1" 2>/dev/null || true
      ;;
  esac
}

build_startup_command() {
  local shell_path shell_name

  shell_path="$1"
  shell_name="$2"

  case "$shell_name" in
    nu|nushell)
      startup_command=("$shell_path" --login -i -c exit)
      ;;
    *)
      startup_command=("$shell_path" -i -c exit)
      ;;
  esac
}

timestamp() {
  date '+%Y%m%d-%H%M%S'
}

shell_quote() {
  local value

  value="$1"
  printf "'%s'" "${value//\'/\'\\\'\'}"
}

normalize_log_file() {
  local file dir

  file="$1"
  dir="$(dirname -- "$file")"
  mkdir -p -- "$dir"
  CDPATH= cd -- "$dir"
  printf '%s/%s\n' "$PWD" "$(basename -- "$file")"
}

prepare_shared_log_file() {
  local file

  file="$1"
  : >"$file" || die "could not create log file: $file"
  chmod 0666 "$file" 2>/dev/null || true
}

print_stats() {
  awk '
    NR == 1 || $1 < min { min = $1 }
    NR == 1 || $1 > max { max = $1 }
    { sum += $1 }
    END {
      if (NR == 0) {
        print "  no timing samples"
        exit 1
      }
      printf "  runs: %d\n", NR
      printf "  avg: %.3f seconds\n", sum / NR
      printf "  min: %.3f seconds\n", min
      printf "  max: %.3f seconds\n", max
    }
  ' "$1"
}

target_user=
profile_shell="${DOTFILES_PROFILE_SHELL:-${DOTFILES_ZSH_PROFILE_SHELL:-zsh}}"
runs="${DOTFILES_PROFILE_RUNS:-${DOTFILES_ZSH_PROFILE_RUNS:-$DEFAULT_RUNS}}"
zprof_lines="${DOTFILES_PROFILE_LINES:-${DOTFILES_ZSH_PROFILE_LINES:-$DEFAULT_ZPROF_LINES}}"
log_file="${DOTFILES_PROFILE_LOG:-${DOTFILES_ZSH_PROFILE_LOG:-}}"
script_dir="$(CDPATH= cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
repo_root="$(CDPATH= cd -- "$script_dir/../.." && pwd -P)"
script_path="$script_dir/$(basename -- "${BASH_SOURCE[0]}")"

while [ "$#" -gt 0 ]; do
  case "$1" in
    --user)
      [ "$#" -ge 2 ] || die "--user requires a value"
      target_user="$2"
      shift 2
      ;;
    --shell)
      [ "$#" -ge 2 ] || die "--shell requires a value"
      profile_shell="$2"
      shift 2
      ;;
    --runs)
      [ "$#" -ge 2 ] || die "--runs requires a value"
      runs="$2"
      shift 2
      ;;
    --zprof-lines)
      [ "$#" -ge 2 ] || die "--zprof-lines requires a value"
      zprof_lines="$2"
      shift 2
      ;;
    --log)
      [ "$#" -ge 2 ] || die "--log requires a value"
      log_file="$2"
      shift 2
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

validate_count "--runs" "$runs"
validate_count "--zprof-lines" "$zprof_lines"
validate_shell_request "$profile_shell"
profile_shell_command="$(shell_command_name "$profile_shell")"
profile_shell_label="${profile_shell_command//[^a-zA-Z0-9_-]/-}"

if [ -n "$target_user" ]; then
  validate_user "$target_user"
  if [ "$(id -un)" != "$target_user" ]; then
    sudo_password="${DOTFILES_SUDO_PASSWORD:-}"
    target_password="${DOTFILES_TARGET_PASSWORD:-${DOTFILES_TEST_PASSWORD:-${DOTFILES_SUDO_PASSWORD:-}}}"
    [ -n "$log_file" ] || log_file="$repo_root/logs/dotfiles-$profile_shell_label-profile-$target_user-$(timestamp).log"
    log_file="$(normalize_log_file "$log_file")"
    prepare_shared_log_file "$log_file"

    if [ -n "${WSL_DISTRO_NAME:-}" ] && command -v wsl.exe >/dev/null 2>&1 && command -v wslpath >/dev/null 2>&1; then
      wsl_cwd="$(wslpath -w "$PWD")" || die "could not convert working directory for wsl.exe: $PWD"
      if wsl.exe -d "$WSL_DISTRO_NAME" -u "$target_user" --cd "$wsl_cwd" -- \
        "$script_path" --shell "$profile_shell" --runs "$runs" --zprof-lines "$zprof_lines" --log "$log_file"; then
        exit 0
      fi
      printf '%s\n' "profile-shell-startup.sh: wsl.exe user switch failed; falling back to sudo/su" >&2
    fi

    sudo_args=(
      sudo -H -u "$target_user" env
      DOTFILES_PROFILE_LOG="$log_file"
      DOTFILES_PROFILE_SHELL="$profile_shell"
      DOTFILES_PROFILE_RUNS="$runs"
      DOTFILES_PROFILE_LINES="$zprof_lines"
      "$script_path"
    )

    if sudo -n -H -u "$target_user" true >/dev/null 2>&1; then
      exec "${sudo_args[@]}"
    fi

    if [ -n "$sudo_password" ]; then
      if printf '%s\n' "$sudo_password" | sudo -S -p '' -v >/dev/null 2>&1; then
        exec "${sudo_args[@]}"
      fi
    fi

    if [ -n "$target_password" ] && command -v su >/dev/null 2>&1; then
      su_command="DOTFILES_PROFILE_LOG=$(shell_quote "$log_file") DOTFILES_PROFILE_SHELL=$(shell_quote "$profile_shell") DOTFILES_PROFILE_RUNS=$(shell_quote "$runs") DOTFILES_PROFILE_LINES=$(shell_quote "$zprof_lines") $(shell_quote "$script_path")"
      printf '%s\n' "$target_password" | su - "$target_user" -c "$su_command" ||
        die "su authentication failed for --user $target_user; provide the target user's password in DOTFILES_TARGET_PASSWORD"
      exit 0
    fi

    die "switching to $target_user requires passwordless sudo, DOTFILES_SUDO_PASSWORD for sudo, or DOTFILES_TARGET_PASSWORD for su"
  fi
fi

profile_user="$(id -un)"
[ -n "$log_file" ] || log_file="$repo_root/logs/dotfiles-$profile_shell_label-profile-$profile_user-$(timestamp).log"
log_file="$(normalize_log_file "$log_file")"
profile_shell_path="$(resolve_shell "$profile_shell")"
if [ -z "$profile_shell_path" ] && [ "$profile_shell" != "$profile_shell_command" ]; then
  profile_shell_path="$(resolve_shell "$profile_shell_command")"
fi
[ -n "$profile_shell_path" ] || die "$profile_shell is required"
build_startup_command "$profile_shell_path" "$profile_shell_command"

tmpdir="$(mktemp -d "${TMPDIR:-/tmp}/dotfiles-shell-profile.XXXXXX")"
exec 3>&1
cleanup() {
  local rc=$?
  rm -rf "$tmpdir"

  if [ "$rc" -eq 0 ]; then
    printf '%s\n' "profile-shell-startup.sh: complete: $log_file" >&3
  else
    printf '%s\n' "profile-shell-startup.sh: failed with exit $rc; see $log_file" >&3
  fi
}
trap cleanup EXIT

printf '%s\n' "profile-shell-startup.sh: writing log to $log_file" >&3
exec >>"$log_file" 2>&1

printf '%s\n' "# Shell startup profile"
printf '%s\n' "date: $(date -Is)"
printf '%s\n' "user: $profile_user"
printf '%s\n' "home: ${HOME:-}"
printf '%s\n' "login_shell: ${SHELL:-}"
printf '%s\n' "profile_shell_request: $profile_shell"
printf '%s\n' "profile_shell: $profile_shell_path"

/usr/bin/time -f '%e' true >/dev/null 2>&1 || die "/usr/bin/time with -f is required"

case "$profile_shell_command" in
  zsh)
    printf '%s\n' "shell_version: $("$profile_shell_path" --version)"
    ;;
  bash)
    printf '%s\n' "shell_version: $("$profile_shell_path" --version | sed -n '1p')"
    ;;
  fish)
    printf '%s\n' "shell_version: $("$profile_shell_path" --version)"
    ;;
  nu|nushell)
    printf '%s\n' "shell_version: $("$profile_shell_path" --version | sed -n '1p')"
    ;;
  *)
    printf '%s\n' "shell_version: unknown"
    ;;
esac
printf '%s\n' "runs: $runs"
printf '\n%s\n' "## Startup state"
case "$profile_shell_command" in
  zsh)
    "$profile_shell_path" -i -c '
      print -r -- "ZDOTDIR=${ZDOTDIR:-}"
      print -r -- "XDG_CONFIG_HOME=${XDG_CONFIG_HOME:-}"
      print -r -- "XDG_CACHE_HOME=${XDG_CACHE_HOME:-}"
      print -r -- "XDG_DATA_HOME=${XDG_DATA_HOME:-}"
      print -r -- "DOTFILES_ZINIT_AVAILABLE=${DOTFILES_ZINIT_AVAILABLE:-unset}"
      print -r -- "ZINIT_HOME=${ZINIT_HOME:-unset}"
      if (( ${+ZINIT} )); then
        print -r -- "ZINIT_COMPLETIONS_DIR=${ZINIT[COMPLETIONS_DIR]:-unset}"
      else
        print -r -- "ZINIT_COMPLETIONS_DIR=unset"
      fi
      print -r -- "commands: starship=${+commands[starship]} fzf=${+commands[fzf]} atuin=${+commands[atuin]} zoxide=${+commands[zoxide]} navi=${+commands[navi]}"
    ' || true
    ;;
  bash)
    "$profile_shell_path" -i -c '
      printf "%s\n" "BASH_VERSION=${BASH_VERSION:-}"
      printf "%s\n" "XDG_CONFIG_HOME=${XDG_CONFIG_HOME:-}"
      printf "%s\n" "XDG_CACHE_HOME=${XDG_CACHE_HOME:-}"
      printf "%s\n" "XDG_DATA_HOME=${XDG_DATA_HOME:-}"
      for command_name in starship fzf atuin zoxide navi ble-attach; do
        if command -v "$command_name" >/dev/null 2>&1; then
          printf "%s=1 " "$command_name"
        else
          printf "%s=0 " "$command_name"
        fi
      done
      printf "\n"
    ' || true
    ;;
  fish)
    "$profile_shell_path" -i -c '
      printf "XDG_CONFIG_HOME=%s\n" "$XDG_CONFIG_HOME"
      printf "XDG_CACHE_HOME=%s\n" "$XDG_CACHE_HOME"
      printf "XDG_DATA_HOME=%s\n" "$XDG_DATA_HOME"
      if contains -- "$HOME/.local/bin" $PATH
        printf "%s\n" "PATH_HAS_LOCAL=1"
      else
        printf "%s\n" "PATH_HAS_LOCAL=0"
      end
      for command_name in starship fzf atuin zoxide navi nvim
        if command -q "$command_name"
          printf "%s=1 " "$command_name"
        else
          printf "%s=0 " "$command_name"
        end
      end
      printf "\n"
      functions -q z; and printf "%s\n" "z_function=1"; or printf "%s\n" "z_function=0"
      test -n "$STARSHIP_SESSION"; and printf "%s\n" "STARSHIP_SESSION=1"; or printf "%s\n" "STARSHIP_SESSION=0"
    ' || true
    ;;
  nu|nushell)
    "$profile_shell_path" --login -i -c '
      print $"XDG_CONFIG_HOME=($env.XDG_CONFIG_HOME? | default "")"
      print $"XDG_CACHE_HOME=($env.XDG_CACHE_HOME? | default "")"
      print $"XDG_DATA_HOME=($env.XDG_DATA_HOME? | default "")"
      let local_bin = ($env.HOME | path join ".local" "bin")
      let path_has_local = ($env.PATH | any {|entry| $entry == $local_bin })
      print $"PATH_HAS_LOCAL=(if $path_has_local { 1 } else { 0 })"
      let starship = if ((which starship | length) > 0) { 1 } else { 0 }
      let fzf = if ((which fzf | length) > 0) { 1 } else { 0 }
      let atuin = if ((which atuin | length) > 0) { 1 } else { 0 }
      let zoxide = if ((which zoxide | length) > 0) { 1 } else { 0 }
      let navi = if ((which navi | length) > 0) { 1 } else { 0 }
      let nvim = if ((which nvim | length) > 0) { 1 } else { 0 }
      print $"commands: starship=($starship) fzf=($fzf) atuin=($atuin) zoxide=($zoxide) navi=($navi) nvim=($nvim)"
      let z_available = if ((which z | length) > 0) { 1 } else { 0 }
      print $"z_available=($z_available)"
      let starship_session = if (($env.STARSHIP_SESSION? | default "") != "") { 1 } else { 0 }
      print $"STARSHIP_SESSION=($starship_session)"
    ' || true
    ;;
  *)
    "${startup_command[@]}" >/dev/null 2>&1 || true
    printf '%s\n' "startup_state: shell-specific state collection not implemented for $profile_shell_command"
    ;;
esac

times_file="$tmpdir/times"
printf '\n%s\n' "## Timings"
for ((i = 1; i <= runs; i++)); do
  /usr/bin/time -f '%e' -o "$times_file" -a "${startup_command[@]}" >/dev/null 2>/dev/null
done
print_stats "$times_file"

if [ "$profile_shell_command" = zsh ]; then
  profile_zdotdir="$tmpdir/zdotdir"
  mkdir -p "$profile_zdotdir"
  cat >"$profile_zdotdir/.zshenv" <<'EOF'
zmodload zsh/zprof 2>/dev/null || true
unset ZDOTDIR
if [[ -r "$HOME/.zshenv" ]]; then
  source "$HOME/.zshenv"
else
  export XDG_CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"
  export XDG_CACHE_HOME="${XDG_CACHE_HOME:-$HOME/.cache}"
  export XDG_DATA_HOME="${XDG_DATA_HOME:-$HOME/.local/share}"
  export XDG_STATE_HOME="${XDG_STATE_HOME:-$HOME/.local/state}"
  export ZDOTDIR="${ZDOTDIR:-$XDG_CONFIG_HOME/zsh}"
fi
EOF

  printf '\n%s\n' "## zprof"
  ZDOTDIR="$profile_zdotdir" "$profile_shell_path" -i -c 'zprof' 2>/dev/null | sed -n "1,${zprof_lines}p" || true
else
  printf '\n%s\n' "## Deep profile"
  printf '%s\n' "No deep profiler is configured for $profile_shell_command."
fi

printf '\n%s\n' "profile_log: $log_file"
