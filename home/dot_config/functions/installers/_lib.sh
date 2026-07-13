[ "${_DOTFILES_INSTALLER_LIB_LOADED:-}" = 1 ] && return 0
_DOTFILES_INSTALLER_LIB_LOADED=1

# Installer files register dotfiles_install_<tool> functions with:
# dotfiles_installer_register <tool> <function> <command> [description]
# Registered functions accept: --check, --dry-run, --force, --bin-dir DIR.
DOTFILES_INSTALLER_TOOLS="${DOTFILES_INSTALLER_TOOLS:-}"

DOTFILES_INSTALLER_TOOL=
DOTFILES_INSTALLER_COMMAND=
DOTFILES_INSTALLER_BIN_DIR=
DOTFILES_INSTALLER_DRY_RUN=0
DOTFILES_INSTALLER_FORCE=0
DOTFILES_INSTALLER_CHECK_ONLY=0
DOTFILES_INSTALLER_HANDLED=0
DOTFILES_INSTALL_PRIVILEGE_MODE="${DOTFILES_INSTALL_PRIVILEGE_MODE:-}"
DOTFILES_INSTALLER_SUDO_KEEPALIVE_PID=

dotfiles_installer_sudo_keepalive_interval() {
  local interval

  interval="${DOTFILES_INSTALLER_SUDO_KEEPALIVE_INTERVAL:-60}"
  case "$interval" in
    ''|*[!0-9]*) interval=60 ;;
  esac
  [ "$interval" -gt 0 ] 2>/dev/null || interval=60
  printf '%s\n' "$interval"
}

dotfiles_installer_start_sudo_keepalive() {
  local interval pid

  [ "${DOTFILES_INSTALLER_SUDO_KEEPALIVE:-0}" = 1 ] || return 0
  [ "$(id -u 2>/dev/null || printf 1)" -eq 0 ] && return 0
  command -v sudo >/dev/null 2>&1 || return 0

  pid="${DOTFILES_INSTALLER_SUDO_KEEPALIVE_PID:-}"
  if [ -n "$pid" ] && kill -0 "$pid" 2>/dev/null; then
    return 0
  fi

  interval="$(dotfiles_installer_sudo_keepalive_interval)" || return
  (
    while :; do
      sleep "$interval" || exit 0
      command sudo -n -v >/dev/null 2>&1 || exit 0
    done
  ) &
  DOTFILES_INSTALLER_SUDO_KEEPALIVE_PID=$!
}

dotfiles_installer_stop_sudo_keepalive() {
  local pid

  pid="${DOTFILES_INSTALLER_SUDO_KEEPALIVE_PID:-}"
  [ -n "$pid" ] || return 0

  kill "$pid" 2>/dev/null || true
  wait "$pid" 2>/dev/null || true
  DOTFILES_INSTALLER_SUDO_KEEPALIVE_PID=
}

dotfiles_installer_prepend_path() {
  local dir

  dir="$1"
  [ -n "$dir" ] || return 0

  case ":${PATH:-}:" in
    *":$dir:"*) ;;
    *) PATH="$dir${PATH:+:$PATH}" ;;
  esac
}

dotfiles_installer_export_managed_environment() {
  [ -n "${HOME:-}" ] || return 0

  XDG_CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"
  XDG_CACHE_HOME="${XDG_CACHE_HOME:-$HOME/.cache}"
  XDG_DATA_HOME="${XDG_DATA_HOME:-$HOME/.local/share}"
  XDG_STATE_HOME="${XDG_STATE_HOME:-$HOME/.local/state}"

  CLAUDE_CONFIG_DIR="${CLAUDE_CONFIG_DIR:-$XDG_DATA_HOME/claude}"
  CODEX_HOME="${CODEX_HOME:-$XDG_DATA_HOME/codex}"
  DOCKER_CONFIG="${DOCKER_CONFIG:-$XDG_CONFIG_HOME/docker}"
  NPM_CONFIG_CACHE="${NPM_CONFIG_CACHE:-$XDG_CACHE_HOME/npm}"
  NVM_DIR="${NVM_DIR:-$XDG_CONFIG_HOME/nvm}"
  PASSWORD_STORE_DIR="${PASSWORD_STORE_DIR:-$XDG_DATA_HOME/password-store}"
  PNPM_HOME="${PNPM_HOME:-$XDG_DATA_HOME/pnpm}"
  GOROOT="${GOROOT:-${DOTFILES_GO_ROOT:-$XDG_DATA_HOME/go}}"
  GOPATH="${GOPATH:-$XDG_DATA_HOME/go-workspace}"
  CARGO_HOME="${CARGO_HOME:-$XDG_DATA_HOME/cargo}"
  RUSTUP_HOME="${RUSTUP_HOME:-$XDG_DATA_HOME/rustup}"
  UV_TOOL_BIN_DIR="${UV_TOOL_BIN_DIR:-$HOME/.local/bin}"
  UV_NO_MODIFY_PATH="${UV_NO_MODIFY_PATH:-1}"

  dotfiles_installer_prepend_path "$HOME/.local/bin"
  dotfiles_installer_prepend_path "$PNPM_HOME"
  dotfiles_installer_prepend_path "$PNPM_HOME/bin"
  dotfiles_installer_prepend_path "$CARGO_HOME/bin"
  dotfiles_installer_prepend_path "$GOROOT/bin"
  dotfiles_installer_prepend_path "$GOPATH/bin"

  export XDG_CONFIG_HOME XDG_CACHE_HOME XDG_DATA_HOME XDG_STATE_HOME
  export CLAUDE_CONFIG_DIR CODEX_HOME DOCKER_CONFIG
  export NPM_CONFIG_CACHE PASSWORD_STORE_DIR
  export NVM_DIR PNPM_HOME GOROOT GOPATH CARGO_HOME RUSTUP_HOME
  export UV_TOOL_BIN_DIR UV_NO_MODIFY_PATH PATH
}

dotfiles_installer_log() {
  printf '%s\n' "dotfiles-install: $*" >&2
}

dotfiles_installer_positive_integer_or_default() {
  local value fallback

  value="$1"
  fallback="$2"

  case "$value" in
    ''|*[!0-9]*)
      value="$fallback"
      ;;
  esac

  [ "$value" -gt 0 ] 2>/dev/null || value="$fallback"
  printf '%s\n' "$value"
}

dotfiles_installer_normalize_privilege_mode() {
  case "$1" in
    best-effort|best_effort|best|auto|attempt)
      printf '%s\n' best-effort
      ;;
    require|required|strict|yes|true|1)
      printf '%s\n' require
      ;;
    never|none|no|false|0|skip)
      printf '%s\n' never
      ;;
    *)
      dotfiles_installer_log "invalid privilege mode: $1"
      return 2
      ;;
  esac
}

dotfiles_installer_privilege_file_mode() {
  local file line mode

  [ -n "${HOME:-}" ] || return 1

  file="${DOTFILES_INSTALL_PRIVILEGE_FILE:-$HOME/.dotfiles-install-privileged}"
  [ -e "$file" ] || return 1
  [ -r "$file" ] || {
    dotfiles_installer_log "privilege mode file is not readable: $file"
    return 2
  }

  mode=
  while IFS= read -r line || [ -n "$line" ]; do
    set -- $line
    [ "$#" -gt 0 ] || continue
    case "$1" in
      \#*) continue ;;
    esac
    mode="$1"
    break
  done <"$file"

  [ -n "$mode" ] || mode=require
  dotfiles_installer_normalize_privilege_mode "$mode"
}

dotfiles_installer_resolve_privilege_mode() {
  local requested mode rc

  requested="${1:-}"

  if [ -n "$requested" ]; then
    dotfiles_installer_normalize_privilege_mode "$requested"
    return
  fi

  if [ -n "${DOTFILES_INSTALL_PRIVILEGE_MODE:-}" ]; then
    dotfiles_installer_normalize_privilege_mode "$DOTFILES_INSTALL_PRIVILEGE_MODE"
    return
  fi

  if [ -n "${DOTFILES_INSTALL_PRIVILEGED:-}" ]; then
    dotfiles_installer_normalize_privilege_mode "$DOTFILES_INSTALL_PRIVILEGED"
    return
  fi

  if mode="$(dotfiles_installer_privilege_file_mode)"; then
    printf '%s\n' "$mode"
  else
    rc=$?
    case "$rc" in
      1)
        printf '%s\n' best-effort
        ;;
      *)
        return "$rc"
        ;;
    esac
  fi
}

dotfiles_installer_configure_privilege_mode() {
  local mode

  mode="$(dotfiles_installer_resolve_privilege_mode "${1:-}")" || return
  DOTFILES_INSTALL_PRIVILEGE_MODE="$mode"
  export DOTFILES_INSTALL_PRIVILEGE_MODE
}

dotfiles_installer_privilege_skips_unavailable() {
  case "${DOTFILES_INSTALL_PRIVILEGE_MODE:-$(dotfiles_installer_resolve_privilege_mode)}" in
    best-effort|never)
      return 0
      ;;
    *)
      return 1
      ;;
  esac
}

dotfiles_installer_has_tty() {
  [ -t 0 ] || [ -t 1 ] || [ -t 2 ]
}

dotfiles_installer_log_slug() {
  local value slug

  value="$1"
  if command -v tr >/dev/null 2>&1; then
    slug="$(printf '%s' "$value" | tr '[:upper:]' '[:lower:]' | tr -cs '[:alnum:]_.-' '-')"
    slug="${slug#-}"
    slug="${slug%-}"
    [ -n "$slug" ] || slug=step
    printf '%s\n' "$slug"
  else
    printf '%s\n' step
  fi
}

dotfiles_installer_log_dir() {
  if [ -n "${DOTFILES_INSTALLER_LOG_DIR:-}" ]; then
    printf '%s\n' "$DOTFILES_INSTALLER_LOG_DIR"
  elif [ -n "${XDG_STATE_HOME:-}" ]; then
    printf '%s\n' "$XDG_STATE_HOME/dotfiles/installers"
  elif [ -n "${HOME:-}" ]; then
    printf '%s\n' "$HOME/.local/state/dotfiles/installers"
  else
    printf '%s\n' "${TMPDIR:-/tmp}/dotfiles-install-logs"
  fi
}

dotfiles_installer_log_file() {
  local tool method log_dir stamp sequence tool_slug method_slug log_file

  tool="${1:-installer}"
  method="${2:-step}"
  log_dir="$(dotfiles_installer_log_dir)" || return
  mkdir -p "$log_dir" || return

  stamp="$(date +%Y%m%d-%H%M%S 2>/dev/null || printf '%s' "$$")"
  tool_slug="$(dotfiles_installer_log_slug "$tool")"
  method_slug="$(dotfiles_installer_log_slug "$method")"
  sequence=1

  while [ "$sequence" -le 9999 ]; do
    log_file="$log_dir/$stamp-$$-$sequence-$tool_slug-$method_slug.log"
    if [ ! -e "$log_file" ]; then
      printf '%s\n' "$log_file"
      return 0
    fi
    sequence=$((sequence + 1))
  done

  dotfiles_installer_log "could not allocate installer log file for $tool"
  return 1
}

dotfiles_installer_rotate_logs() {
  local current tool max log_dir tool_slug oldest candidate

  current="$1"
  tool="$2"
  max="${DOTFILES_INSTALLER_LOG_MAX:-5}"

  case "$max" in
    ''|*[!0-9]*)
      max=5
      ;;
  esac
  [ "$max" -gt 0 ] || max=5

  log_dir="${current%/*}"
  tool_slug="$(dotfiles_installer_log_slug "$tool")"

  set -- "$log_dir"/*-"$tool_slug"-*.log
  [ -e "$1" ] || return 0

  while [ "$#" -gt "$max" ]; do
    oldest=
    for candidate do
      [ "$candidate" = "$current" ] && continue
      oldest="$candidate"
      break
    done

    [ -n "$oldest" ] || return 0
    rm -f -- "$oldest" || return

    set -- "$log_dir"/*-"$tool_slug"-*.log
    [ -e "$1" ] || return 0
  done
}

dotfiles_installer_run_logged() {
  local tool method log_file rc

  tool="$1"
  method="$2"
  shift 2

  if [ "${DOTFILES_INSTALLER_DRY_RUN:-0}" -eq 1 ]; then
    dotfiles_installer_log "Would install $tool via $method"
    return 0
  fi

  log_file="$(dotfiles_installer_log_file "$tool" "$method")" || return
  : >| "$log_file" || return
  dotfiles_installer_rotate_logs "$log_file" "$tool" || return
  dotfiles_installer_log "Installing $tool via $method (log: $log_file)"

  if "$@" >| "$log_file" 2>&1; then
    dotfiles_installer_log "Installed $tool via $method (log: $log_file)"
    return 0
  else
    rc=$?
  fi

  dotfiles_installer_log "Failed installing $tool via $method (exit $rc; log: $log_file)"
  return "$rc"
}

dotfiles_installer_run_logged_current() {
  local method

  method="$1"
  shift
  dotfiles_installer_run_logged "${DOTFILES_INSTALLER_TOOL:-installer}" "$method" "$@"
}

dotfiles_installer_run_logged_retry_current() {
  local method attempts delay attempt rc retry_method

  method="$1"
  shift

  attempts="$(dotfiles_installer_positive_integer_or_default "${DOTFILES_INSTALLER_SCRIPT_RETRY_ATTEMPTS:-${DOTFILES_INSTALLER_RETRY_ATTEMPTS:-3}}" 3)" || return
  delay="$(dotfiles_installer_positive_integer_or_default "${DOTFILES_INSTALLER_SCRIPT_RETRY_DELAY:-${DOTFILES_INSTALLER_RETRY_DELAY:-5}}" 5)" || return

  attempt=1
  while [ "$attempt" -le "$attempts" ]; do
    if [ "$attempts" -gt 1 ]; then
      retry_method="$method attempt $attempt of $attempts"
    else
      retry_method="$method"
    fi

    dotfiles_installer_run_logged_current "$retry_method" "$@"
    rc=$?
    if [ "$rc" -eq 0 ]; then
      return 0
    fi

    [ "$attempt" -lt "$attempts" ] || return "$rc"
    dotfiles_installer_log "${DOTFILES_INSTALLER_TOOL:-installer} $method failed on attempt $attempt of $attempts; retrying in ${delay}s"
    sleep "$delay"
    attempt=$((attempt + 1))
    delay=$((delay * 2))
  done

  return "$rc"
}

dotfiles_installer_register() {
  local tool function_name command_name description

  tool="$1"
  function_name="$2"
  command_name="${3:-$1}"
  description="${4:-}"

  case "$tool" in
    *[!A-Za-z0-9_]*|'')
      dotfiles_installer_log "invalid installer tool name: $tool"
      return 2
      ;;
  esac

  eval "DOTFILES_INSTALLER_${tool}_FUNCTION=\$function_name"
  eval "DOTFILES_INSTALLER_${tool}_COMMAND=\$command_name"
  eval "DOTFILES_INSTALLER_${tool}_DESCRIPTION=\$description"

  case " $DOTFILES_INSTALLER_TOOLS " in
    *" $tool "*) ;;
    *) DOTFILES_INSTALLER_TOOLS="${DOTFILES_INSTALLER_TOOLS:+$DOTFILES_INSTALLER_TOOLS }$tool" ;;
  esac
}

dotfiles_installer_get_function() {
  eval "printf '%s\n' \"\${DOTFILES_INSTALLER_${1}_FUNCTION:-}\""
}

dotfiles_installer_registered() {
  [ -n "$(dotfiles_installer_get_function "$1")" ]
}

dotfiles_installer_list() {
  local tool

  for tool in $DOTFILES_INSTALLER_TOOLS; do
    printf '%s\n' "$tool"
  done
}

dotfiles_installer_manifest_list() {
  local manifest section

  manifest="$1"
  section="$2"

  [ -r "$manifest" ] || {
    dotfiles_installer_log "missing install config: $manifest"
    return 1
  }

  awk -v section="$section" '
    function trim(value) {
      sub(/^[[:space:]]*/, "", value)
      sub(/[[:space:]]*$/, "", value)
      return value
    }
    function emit(value) {
      value = trim(value)
      gsub(/^["\047]|["\047]$/, "", value)
      if (value != "") {
        print value
      }
    }
    {
      line = $0
      sub(/#.*/, "", line)
      clean = trim(line)

      if (clean == "") {
        next
      }

      prefix = section ":"
      if (substr(clean, 1, length(prefix)) == prefix) {
        rest = trim(substr(clean, length(prefix) + 1))
        if (rest ~ /^\[[[:space:]]*\]$/) {
          in_section = 0
          next
        }

        if (rest ~ /^\[/) {
          sub(/^\[/, "", rest)
          sub(/\][[:space:]]*$/, "", rest)
          split(rest, values, ",")
          for (i in values) {
            emit(values[i])
          }
          in_section = 0
          next
        }

        if (rest == "") {
          in_section = 1
          next
        }

        emit(rest)
        in_section = 0
        next
      }

      if (in_section && line ~ /^[[:space:]]*-[[:space:]]*/) {
        sub(/^[[:space:]]*-[[:space:]]*/, "", line)
        emit(line)
        next
      }

      if (line !~ /^[[:space:]]/) {
        in_section = 0
      }
    }
  ' "$manifest"
}

dotfiles_installer_default_tools() {
  local manifest

  manifest="$1"
  dotfiles_installer_manifest_tool_names "$manifest"
}

dotfiles_installer_manifest_tools() {
  local manifest

  manifest="$1"
  [ -r "$manifest" ] || {
    dotfiles_installer_log "missing install config: $manifest"
    return 1
  }

  awk '
    function trim(value) {
      sub(/^[[:space:]]*/, "", value)
      sub(/[[:space:]]*$/, "", value)
      return value
    }
    function clean_scalar(value) {
      value = trim(value)
      gsub(/^["\047]|["\047]$/, "", value)
      return value
    }
    function emit() {
      if (current_name != "") {
        method = current_method == "" ? "installer" : current_method
        print current_name " " method
      }
      current_name = ""
      current_method = ""
    }
    {
      line = $0
      sub(/#.*/, "", line)
      clean = trim(line)

      if (clean == "") {
        next
      }

      indent = line
      sub(/[^[:space:]].*$/, "", indent)
      level = length(indent)

      if (level == 0) {
        if (in_section) {
          emit()
        }
        in_section = clean == "dependencies:"
        next
      }

      if (!in_section) {
        next
      }

      if (level == 2 && clean ~ /^-[[:space:]]*name:[[:space:]]*/) {
        emit()
        current_name = clean
        sub(/^-[[:space:]]*name:[[:space:]]*/, "", current_name)
        current_name = clean_scalar(current_name)
        next
      }

      if (current_name != "" && level == 4 && clean ~ /^method:[[:space:]]*/) {
        current_method = clean
        sub(/^method:[[:space:]]*/, "", current_method)
        current_method = clean_scalar(current_method)
        next
      }
    }
    END {
      if (in_section) {
        emit()
      }
    }
  ' "$manifest"
}

dotfiles_installer_manifest_tool_names() {
  dotfiles_installer_manifest_tools "$1" | awk '{ print $1 }'
}

dotfiles_installer_manifest_node_exists() {
  local manifest tool

  manifest="$1"
  tool="$2"
  dotfiles_installer_manifest_tools "$manifest" | awk -v tool="$tool" '$1 == tool { found = 1 } END { exit found ? 0 : 1 }'
}

dotfiles_installer_dependency_method() {
  local manifest tool

  manifest="$1"
  tool="$2"
  dotfiles_installer_manifest_tools "$manifest" | awk -v tool="$tool" '$1 == tool { print $2; found = 1; exit } END { exit found ? 0 : 1 }'
}

dotfiles_installer_manifest_field() {
  local manifest tool field

  manifest="$1"
  tool="$2"
  field="$3"

  [ -r "$manifest" ] || {
    dotfiles_installer_log "missing install config: $manifest"
    return 1
  }

  awk -v tool="$tool" -v field="$field" '
    function trim(value) {
      sub(/^[[:space:]]*/, "", value)
      sub(/[[:space:]]*$/, "", value)
      return value
    }
    function clean_scalar(value) {
      value = trim(value)
      gsub(/^["\047]|["\047]$/, "", value)
      return value
    }
    {
      line = $0
      sub(/#.*/, "", line)
      clean = trim(line)

      if (clean == "") {
        next
      }

      indent = line
      sub(/[^[:space:]].*$/, "", indent)
      level = length(indent)

      if (level == 0) {
        in_section = clean == "dependencies:"
        in_target = 0
        next
      }

      if (!in_section) {
        next
      }

      if (level == 2 && clean ~ /^-[[:space:]]*name:[[:space:]]*/) {
        current_name = clean
        sub(/^-[[:space:]]*name:[[:space:]]*/, "", current_name)
        current_name = clean_scalar(current_name)
        in_target = current_name == tool
        next
      }

      if (!in_target) {
        next
      }

      if (level == 4) {
        key = clean
        sub(/:.*/, "", key)
        value = clean
        sub(/^[^:]+:[[:space:]]*/, "", value)
        if (key == field && value != "") {
          print clean_scalar(value)
          found = 1
          exit
        }
      }
    }
    END { exit found ? 0 : 1 }
  ' "$manifest"
}

dotfiles_installer_manifest_installer_field() {
  local manifest tool field

  manifest="$1"
  tool="$2"
  field="$3"

  [ -r "$manifest" ] || {
    dotfiles_installer_log "missing install config: $manifest"
    return 1
  }

  awk -v tool="$tool" -v field="$field" '
    function trim(value) {
      sub(/^[[:space:]]*/, "", value)
      sub(/[[:space:]]*$/, "", value)
      return value
    }
    function clean_scalar(value) {
      value = trim(value)
      gsub(/^["\047]|["\047]$/, "", value)
      return value
    }
    {
      line = $0
      sub(/#.*/, "", line)
      clean = trim(line)

      if (clean == "") {
        next
      }

      indent = line
      sub(/[^[:space:]].*$/, "", indent)
      level = length(indent)

      if (level == 0) {
        in_section = clean == "dependencies:"
        in_target = 0
        in_installer = 0
        next
      }

      if (!in_section) {
        next
      }

      if (level == 2 && clean ~ /^-[[:space:]]*name:[[:space:]]*/) {
        current_name = clean
        sub(/^-[[:space:]]*name:[[:space:]]*/, "", current_name)
        current_name = clean_scalar(current_name)
        in_target = current_name == tool
        in_installer = 0
        next
      }

      if (!in_target) {
        next
      }

      if (level == 4) {
        key = clean
        sub(/:.*/, "", key)
        in_installer = key == "installer"
        next
      }

      if (in_installer && level == 6) {
        key = clean
        sub(/:.*/, "", key)
        value = clean
        sub(/^[^:]+:[[:space:]]*/, "", value)
        if (key == field && value != "") {
          print clean_scalar(value)
          found = 1
          exit
        }
      }
    }
    END { exit found ? 0 : 1 }
  ' "$manifest"
}

dotfiles_installer_manifest_installer_env_entries() {
  local manifest tool

  manifest="$1"
  tool="$2"

  [ -r "$manifest" ] || {
    dotfiles_installer_log "missing install config: $manifest"
    return 1
  }

  awk -v tool="$tool" '
    function trim(value) {
      sub(/^[[:space:]]*/, "", value)
      sub(/[[:space:]]*$/, "", value)
      return value
    }
    function clean_scalar(value) {
      value = trim(value)
      gsub(/^["\047]|["\047]$/, "", value)
      return value
    }
    {
      line = $0
      sub(/#.*/, "", line)
      clean = trim(line)

      if (clean == "") {
        next
      }

      indent = line
      sub(/[^[:space:]].*$/, "", indent)
      level = length(indent)

      if (level == 0) {
        in_section = clean == "dependencies:"
        in_target = 0
        in_installer = 0
        in_env = 0
        next
      }

      if (!in_section) {
        next
      }

      if (level == 2 && clean ~ /^-[[:space:]]*name:[[:space:]]*/) {
        current_name = clean
        sub(/^-[[:space:]]*name:[[:space:]]*/, "", current_name)
        current_name = clean_scalar(current_name)
        in_target = current_name == tool
        in_installer = 0
        in_env = 0
        next
      }

      if (!in_target) {
        next
      }

      if (level == 4) {
        key = clean
        sub(/:.*/, "", key)
        in_installer = key == "installer"
        in_env = 0
        next
      }

      if (in_installer && level == 6) {
        key = clean
        sub(/:.*/, "", key)
        in_env = key == "env"
        next
      }

      if (in_env && level == 8) {
        key = clean
        sub(/:.*/, "", key)
        value = clean
        sub(/^[^:]+:[[:space:]]*/, "", value)
        if (key != "" && value != "") {
          print key "=" clean_scalar(value)
        }
      }
    }
  ' "$manifest"
}

dotfiles_installer_manifest_dependency_entries() {
  local manifest

  manifest="$1"
  [ -r "$manifest" ] || {
    dotfiles_installer_log "missing install config: $manifest"
    return 1
  }

  awk '
    function trim(value) {
      sub(/^[[:space:]]*/, "", value)
      sub(/[[:space:]]*$/, "", value)
      return value
    }
    function clean_scalar(value) {
      value = trim(value)
      gsub(/^["\047]|["\047]$/, "", value)
      return value
    }
    function emit(tool, dependency, optional) {
      dependency = clean_scalar(dependency)
      if (tool != "" && dependency != "") {
        print tool " " dependency " " optional
      }
    }
    function emit_inline(tool, value, optional, values, count, i) {
      value = trim(value)
      if (value !~ /^\[/) {
        if (value != "") {
          emit(tool, value, optional)
        }
        return
      }
      gsub(/^\[/, "", value)
      gsub(/\]$/, "", value)
      gsub(/["\047]/, "", value)
      count = split(value, values, ",")
      for (i = 1; i <= count; i++) {
        if (trim(values[i]) != "") {
          emit(tool, values[i], optional)
        }
      }
    }
    {
      line = $0
      sub(/#.*/, "", line)
      clean = trim(line)

      if (clean == "") {
        next
      }

      indent = line
      sub(/[^[:space:]].*$/, "", indent)
      level = length(indent)

      if (level == 0) {
        in_section = clean == "dependencies:"
        current_tool = ""
        list = ""
        next
      }

      if (!in_section) {
        next
      }

      if (level == 2 && clean ~ /^-[[:space:]]*name:[[:space:]]*/) {
        current_tool = clean
        sub(/^-[[:space:]]*name:[[:space:]]*/, "", current_tool)
        current_tool = clean_scalar(current_tool)
        list = ""
        next
      }

      if (current_tool == "") {
        next
      }

      if (level == 4 && clean ~ /^depends_on:[[:space:]]*/) {
        value = clean
        sub(/^depends_on:[[:space:]]*/, "", value)
        list = "depends_on"
        emit_inline(current_tool, value, 0)
        next
      }

      if (level == 4 && clean ~ /^optional_deps:[[:space:]]*/) {
        value = clean
        sub(/^optional_deps:[[:space:]]*/, "", value)
        list = "optional_deps"
        emit_inline(current_tool, value, 1)
        next
      }

      if (level <= 4) {
        list = ""
      }

      if (level == 6 && list != "" && clean ~ /^-[[:space:]]*/) {
        dep = clean
        sub(/^-[[:space:]]*/, "", dep)
        emit(current_tool, dep, list == "optional_deps" ? 1 : 0)
        next
      }
    }
  ' "$manifest"
}

dotfiles_installer_manifest_dependencies() {
  dotfiles_installer_manifest_dependency_entries "$1" | awk '$3 != 1 { print $1 " " $2 }'
}

dotfiles_installer_manifest_system_dependencies() {
  dotfiles_installer_manifest_tools "$1" | awk '$2 == "system" { print $1 }'
}

dotfiles_installer_dependencies_for() {
  local manifest tool

  manifest="$1"
  tool="$2"

  dotfiles_installer_manifest_dependency_entries "$manifest" | awk -v tool="$tool" '$1 == tool && $3 != 1 { print $2 }'
}

dotfiles_installer_optional_dependencies_for() {
  local manifest tool

  manifest="$1"
  tool="$2"

  dotfiles_installer_manifest_dependency_entries "$manifest" | awk -v tool="$tool" '$1 == tool && $3 == 1 { print $2 }'
}

dotfiles_installer_is_system_dependency() {
  local manifest tool method

  manifest="$1"
  tool="$2"
  method="$(dotfiles_installer_dependency_method "$manifest" "$tool" 2>/dev/null)" || return 1
  [ "$method" = system ]
}

dotfiles_installer_bootstrap_dependencies() {
  dotfiles_installer_manifest_list "$1" bootstrap_dependencies
}

dotfiles_installer_is_bootstrap_dependency() {
  local manifest tool

  manifest="$1"
  tool="$2"
  dotfiles_installer_bootstrap_dependencies "$manifest" | grep -Fxq "$tool"
}

dotfiles_installer_expand_dependency_tool() {
  local manifest tool dep method

  manifest="$1"
  tool="$2"

  case " $DOTFILES_INSTALLER_DEP_EXPANDED " in
    *" $tool "*) return 0 ;;
  esac

  case " $DOTFILES_INSTALLER_DEP_RESOLVING " in
    *" $tool "*)
      dotfiles_installer_log "installer dependency cycle includes: $tool"
      return 2
      ;;
  esac

  if dotfiles_installer_manifest_node_exists "$manifest" "$tool"; then
    method="$(dotfiles_installer_dependency_method "$manifest" "$tool")" || return
  elif dotfiles_installer_is_bootstrap_dependency "$manifest" "$tool"; then
    method=system
  else
    dotfiles_installer_log "dependency references unsupported tool or system dependency: $tool"
    return 2
  fi

  case "$method" in
    installer)
      dotfiles_installer_registered "$tool" || {
        dotfiles_installer_log "dependency references unsupported installer: $tool"
        return 2
      }
      ;;
    system|cargo|go|npm|uv)
      ;;
    *)
      dotfiles_installer_log "dependency $tool has unsupported install method: $method"
      return 2
      ;;
  esac

  DOTFILES_INSTALLER_DEP_RESOLVING="${DOTFILES_INSTALLER_DEP_RESOLVING:+$DOTFILES_INSTALLER_DEP_RESOLVING }$tool"

  case "$method" in
    cargo)
      [ "$tool" = rustup ] || dotfiles_installer_expand_dependency_tool "$manifest" rustup || return
      ;;
    go)
      [ "$tool" = go ] || dotfiles_installer_expand_dependency_tool "$manifest" go || return
      ;;
    npm)
      [ "$tool" = nvm ] || dotfiles_installer_expand_dependency_tool "$manifest" nvm || return
      ;;
    uv)
      [ "$tool" = uv ] || dotfiles_installer_expand_dependency_tool "$manifest" uv || return
      ;;
  esac

  for dep in $(dotfiles_installer_dependencies_for "$manifest" "$tool"); do
    dotfiles_installer_expand_dependency_tool "$manifest" "$dep" || return
  done

  DOTFILES_INSTALLER_DEP_EXPANDED="${DOTFILES_INSTALLER_DEP_EXPANDED:+$DOTFILES_INSTALLER_DEP_EXPANDED }$tool"
  DOTFILES_INSTALLER_DEP_ORDER="${DOTFILES_INSTALLER_DEP_ORDER:+$DOTFILES_INSTALLER_DEP_ORDER }$tool"
}

dotfiles_installer_expand_dependencies() {
  local manifest tool

  manifest="$1"
  shift

  DOTFILES_INSTALLER_DEP_ORDER=
  DOTFILES_INSTALLER_DEP_EXPANDED=
  DOTFILES_INSTALLER_DEP_RESOLVING=

  for tool in "$@"; do
    dotfiles_installer_expand_dependency_tool "$manifest" "$tool" || return
  done

  printf '%s\n' "$DOTFILES_INSTALLER_DEP_ORDER"
}

dotfiles_installer_supported() {
  local manifest tool method

  manifest="$1"
  tool="$2"

  if dotfiles_installer_manifest_node_exists "$manifest" "$tool"; then
    method="$(dotfiles_installer_dependency_method "$manifest" "$tool")" || return
    case "$method" in
      installer) dotfiles_installer_registered "$tool" ;;
      cargo) return 0 ;;
      go) return 0 ;;
      npm) return 0 ;;
      system) return 0 ;;
      uv) return 0 ;;
      *) return 1 ;;
    esac
  else
    dotfiles_installer_is_bootstrap_dependency "$manifest" "$tool"
  fi
}

dotfiles_installer_optional_only_dependency() {
  local manifest tool

  manifest="$1"
  tool="$2"

  dotfiles_installer_registered "$tool" && return 1
  dotfiles_installer_manifest_dependency_entries "$manifest" |
    awk -v tool="$tool" '
      $2 == tool && $3 == 1 { optional = 1 }
      $2 == tool && $3 != 1 { required = 1 }
      END { exit optional && !required ? 0 : 1 }
    '
}

dotfiles_installer_yaml_inline_array_values() {
  awk -v value="$1" '
    function trim(s) {
      sub(/^[[:space:]]*/, "", s)
      sub(/[[:space:]]*$/, "", s)
      return s
    }
    function clean(s) {
      s = trim(s)
      gsub(/^["\047]|["\047]$/, "", s)
      return s
    }
    BEGIN {
      value = trim(value)
      if (value == "" || value == "[]") {
        exit
      }
      if (value ~ /^\[/) {
        sub(/^\[/, "", value)
        sub(/\]$/, "", value)
        count = split(value, values, ",")
        for (i = 1; i <= count; i++) {
          item = clean(values[i])
          if (item != "") {
            print item
          }
        }
      } else {
        print clean(value)
      }
    }
  '
}

dotfiles_installer_render_metadata_value() {
  case "$1" in
    '{bin_dir}')
      printf '%s\n' "$DOTFILES_INSTALLER_BIN_DIR"
      ;;
    '{prefix}')
      dotfiles_installer_prefix_for_bin_dir
      ;;
    '{home}')
      printf '%s\n' "${HOME:-}"
      ;;
    *)
      printf '%s\n' "$1"
      ;;
  esac
}

dotfiles_installer_manifest_installer_values() {
  local manifest tool field value item

  manifest="$1"
  tool="$2"
  field="$3"

  value="$(dotfiles_installer_manifest_installer_field "$manifest" "$tool" "$field")" || return 0
  for item in $(dotfiles_installer_yaml_inline_array_values "$value"); do
    dotfiles_installer_render_metadata_value "$item"
  done
}

dotfiles_installer_manifest_values() {
  local manifest tool field value item

  manifest="$1"
  tool="$2"
  field="$3"

  value="$(dotfiles_installer_manifest_field "$manifest" "$tool" "$field")" || return 0
  for item in $(dotfiles_installer_yaml_inline_array_values "$value"); do
    dotfiles_installer_render_metadata_value "$item"
  done
}

dotfiles_installer_manifest_installer_match_args() {
  local manifest tool match reject

  manifest="$1"
  tool="$2"

  for match in $(dotfiles_installer_manifest_installer_values "$manifest" "$tool" matches); do
    printf '%s\n%s\n' --match "$match"
  done
  for reject in $(dotfiles_installer_manifest_installer_values "$manifest" "$tool" rejects); do
    printf '%s\n%s\n' --reject "$reject"
  done
}

dotfiles_installer_manifest_installer_post_install_hooks() {
  local manifest tool

  manifest="$1"
  tool="$2"

  [ -r "$manifest" ] || {
    dotfiles_installer_log "missing install config: $manifest"
    return 1
  }

  awk -v tool="$tool" '
    function trim(value) {
      sub(/^[[:space:]]*/, "", value)
      sub(/[[:space:]]*$/, "", value)
      return value
    }
    function clean_scalar(value) {
      value = trim(value)
      gsub(/^["\047]|["\047]$/, "", value)
      return value
    }
    function append_arg(value, values, count, i) {
      value = trim(value)
      if (value == "" || value == "[]") {
        return
      }
      if (value ~ /^\[/) {
        sub(/^\[/, "", value)
        sub(/\]$/, "", value)
        count = split(value, values, ",")
        for (i = 1; i <= count; i++) {
          append_arg(values[i])
        }
        return
      }
      value = clean_scalar(value)
      if (value != "") {
        hook_args = hook_args == "" ? value : hook_args arg_sep value
      }
    }
    function parse_hook_field(text, key, value) {
      key = text
      sub(/:.*/, "", key)
      value = text
      sub(/^[^:]+:[[:space:]]*/, "", value)

      if (key == "name") {
        hook_name = clean_scalar(value)
      } else if (key == "command") {
        hook_command = clean_scalar(value)
      } else if (key == "optional") {
        hook_optional = clean_scalar(value)
      } else if (key == "run") {
        hook_run = clean_scalar(value)
      } else if (key == "args") {
        in_hook_args = value == ""
        if (value != "") {
          append_arg(value)
        }
      }
    }
    function emit_hook() {
      if (hook_active && hook_command != "") {
        print hook_name field_sep hook_command field_sep hook_optional field_sep hook_run field_sep hook_args
        found = 1
      }
      hook_active = 0
      hook_name = ""
      hook_command = ""
      hook_optional = ""
      hook_run = ""
      hook_args = ""
      in_hook_args = 0
    }
    BEGIN {
      field_sep = sprintf("%c", 28)
      arg_sep = sprintf("%c", 31)
    }
    {
      line = $0
      sub(/#.*/, "", line)
      clean = trim(line)

      if (clean == "") {
        next
      }

      indent = line
      sub(/[^[:space:]].*$/, "", indent)
      level = length(indent)

      if (level == 0) {
        emit_hook()
        in_section = clean == "dependencies:"
        in_target = 0
        in_installer = 0
        in_post_install = 0
        next
      }

      if (!in_section) {
        next
      }

      if (level == 2 && clean ~ /^-[[:space:]]*name:[[:space:]]*/) {
        emit_hook()
        current_name = clean
        sub(/^-[[:space:]]*name:[[:space:]]*/, "", current_name)
        current_name = clean_scalar(current_name)
        in_target = current_name == tool
        in_installer = 0
        in_post_install = 0
        next
      }

      if (!in_target) {
        next
      }

      if (level == 4) {
        emit_hook()
        key = clean
        sub(/:.*/, "", key)
        in_installer = key == "installer"
        in_post_install = 0
        next
      }

      if (in_installer && level == 6) {
        emit_hook()
        key = clean
        sub(/:.*/, "", key)
        in_post_install = key == "post_install"
        next
      }

      if (!in_post_install) {
        next
      }

      if (level == 8 && clean ~ /^-[[:space:]]*/) {
        emit_hook()
        hook_active = 1
        value = clean
        sub(/^-[[:space:]]*/, "", value)
        if (value ~ /^[^:]+:/) {
          parse_hook_field(value)
        }
        next
      }

      if (!hook_active) {
        next
      }

      if (in_hook_args && level == 12 && clean ~ /^-[[:space:]]*/) {
        value = clean
        sub(/^-[[:space:]]*/, "", value)
        append_arg(value)
        next
      }

      if (level == 10) {
        in_hook_args = 0
        parse_hook_field(clean)
      }
    }
    END {
      emit_hook()
      exit found ? 0 : 0
    }
  ' "$manifest"
}

dotfiles_installer_bool_true() {
  case "$1" in
    true|yes|on|1) return 0 ;;
    *) return 1 ;;
  esac
}

dotfiles_installer_run_manifest_post_install_hooks() {
  local manifest tool hook_phase field_sep arg_sep line rest hook_name hook_command hook_optional hook_run hook_args
  local command_name arg rendered_arg method rc hook_rc

  manifest="$1"
  tool="$2"
  hook_phase="${3:-on_install}"
  field_sep="$(printf '\034')"
  arg_sep="$(printf '\037')"
  rc=0

  while IFS= read -r line; do
    [ -n "$line" ] || continue

    hook_name="${line%%"$field_sep"*}"
    rest="${line#*"$field_sep"}"
    [ "$rest" != "$line" ] || continue
    hook_command="${rest%%"$field_sep"*}"
    rest="${rest#*"$field_sep"}"
    hook_optional="${rest%%"$field_sep"*}"
    hook_args="${rest#*"$field_sep"}"
    hook_run="${hook_args%%"$field_sep"*}"
    hook_args="${hook_args#*"$field_sep"}"
    [ "$hook_args" != "$hook_run" ] || hook_args=
    [ -n "$hook_run" ] || hook_run=on_install

    case "$hook_run" in
      never)
        continue
        ;;
      on_install)
        [ "$hook_phase" = on_install ] || continue
        ;;
      on_apply)
        ;;
      *)
        dotfiles_installer_log "$tool post-install hook has unsupported run value: $hook_run"
        return 2
        ;;
    esac

    command_name="$(dotfiles_installer_render_metadata_value "$hook_command")" || {
      rc=$?
      dotfiles_installer_bool_true "$hook_optional" && rc=0
      [ "$rc" -eq 0 ] || return "$rc"
      continue
    }

    set --
    while [ -n "$hook_args" ]; do
      case "$hook_args" in
        *"$arg_sep"*)
          arg="${hook_args%%"$arg_sep"*}"
          hook_args="${hook_args#*"$arg_sep"}"
          ;;
        *)
          arg="$hook_args"
          hook_args=
          ;;
      esac

      rendered_arg="$(dotfiles_installer_render_metadata_value "$arg")" || {
        rc=$?
        break
      }
      set -- "$@" "$rendered_arg"
    done

    [ "$rc" -eq 0 ] || {
      dotfiles_installer_bool_true "$hook_optional" && rc=0
      [ "$rc" -eq 0 ] || return "$rc"
      continue
    }

    method="post-install"
    [ -n "$hook_name" ] && method="post-install: $hook_name"

    hook_rc=0
    dotfiles_installer_run_logged_current "$method" "$command_name" "$@" || hook_rc=$?
    if [ "$hook_rc" -ne 0 ]; then
      if dotfiles_installer_bool_true "$hook_optional"; then
        dotfiles_installer_log "$tool optional post-install hook failed: ${hook_name:-$hook_command}; continuing"
      else
        rc="$hook_rc"
      fi
    fi
  done <<EOF
$(dotfiles_installer_manifest_installer_post_install_hooks "$manifest" "$tool")
EOF

  return "$rc"
}

dotfiles_installer_system_package_manager_names() {
  local package_file

  package_file="$1"
  [ -r "$package_file" ] || {
    dotfiles_installer_log "missing system package mapping: $package_file"
    return 1
  }

  awk '
    function trim(value) {
      sub(/^[[:space:]]*/, "", value)
      sub(/[[:space:]]*$/, "", value)
      return value
    }
    function clean_value(value) {
      value = trim(value)
      gsub(/^["\047]|["\047]$/, "", value)
      return value
    }
    {
      line = $0
      sub(/#.*/, "", line)
      clean = trim(line)
      if (clean == "") {
        next
      }
      indent = line
      sub(/[^[:space:]].*$/, "", indent)
      level = length(indent)
      if (level == 0) {
        in_section = clean == "package_managers:"
        next
      }
      if (in_section && level == 2 && clean ~ /^-[[:space:]]*name:[[:space:]]*/) {
        value = clean
        sub(/^-[[:space:]]*name:[[:space:]]*/, "", value)
        print clean_value(value)
      }
    }
  ' "$package_file"
}

dotfiles_installer_system_package_manager_field() {
  local package_file manager field

  package_file="$1"
  manager="$2"
  field="$3"

  awk -v manager="$manager" -v field="$field" '
    function trim(value) {
      sub(/^[[:space:]]*/, "", value)
      sub(/[[:space:]]*$/, "", value)
      return value
    }
    {
      line = $0
      sub(/#.*/, "", line)
      clean = trim(line)
      if (clean == "") {
        next
      }
      indent = line
      sub(/[^[:space:]].*$/, "", indent)
      level = length(indent)
      if (level == 0) {
        in_section = clean == "package_managers:"
        in_manager = 0
        next
      }
      if (!in_section) {
        next
      }
      if (level == 2 && clean ~ /^-[[:space:]]*name:[[:space:]]*/) {
        value = clean
        sub(/^-[[:space:]]*name:[[:space:]]*/, "", value)
        gsub(/^["\047]|["\047]$/, "", value)
        in_manager = value == manager
        next
      }
      if (in_manager && level == 4) {
        key = clean
        sub(/:.*/, "", key)
        if (key == field) {
          value = clean
          sub(/^[^:]+:[[:space:]]*/, "", value)
          print value
          found = 1
          exit
        }
      }
    }
    END { exit found ? 0 : 1 }
  ' "$package_file"
}

dotfiles_installer_system_package_manager_commands() {
  local package_file manager commands

  package_file="$1"
  manager="$2"
  commands="$(dotfiles_installer_system_package_manager_field "$package_file" "$manager" commands)" || return
  dotfiles_installer_yaml_inline_array_values "$commands"
}

dotfiles_installer_system_package_manager_info() {
  local package_file manager manager_command

  package_file="${1:-${DOTFILES_INSTALLER_SYSTEM_PACKAGES_FILE:-${XDG_CONFIG_HOME:-$HOME/.config}/dotfiles/system-packages.yaml}}"

  for manager in $(dotfiles_installer_system_package_manager_names "$package_file"); do
    for manager_command in $(dotfiles_installer_system_package_manager_commands "$package_file" "$manager"); do
      if dotfiles_installer_system_command_path "$manager_command" >/dev/null 2>&1; then
        printf '%s %s\n' "$manager" "$manager_command"
        return 0
      fi
    done
  done

  return 1
}

dotfiles_installer_system_package_manager() {
  set -- $(dotfiles_installer_system_package_manager_info "$@") || return
  printf '%s\n' "$1"
}

dotfiles_installer_system_command_path() {
  local command_name command_path

  command_name="$1"
  command_path="$(command -v "$command_name" 2>/dev/null)" || return 1

  case "$command_path" in
    /mnt/[A-Za-z]/*)
      return 1
      ;;
  esac

  printf '%s\n' "$command_path"
}

dotfiles_installer_system_package_names() {
  local package_file dependency manager

  package_file="$1"
  dependency="$2"
  manager="$3"

  [ -r "$package_file" ] || {
    dotfiles_installer_log "missing system package mapping: $package_file"
    return 1
  }

  awk -v dependency="$dependency" -v manager="$manager" '
    function trim(value) {
      sub(/^[[:space:]]*/, "", value)
      sub(/[[:space:]]*$/, "", value)
      return value
    }
    function clean_value(value) {
      value = trim(value)
      gsub(/^["\047]|["\047]$/, "", value)
      return value
    }
    function finish_target() {
      if (top_package != "") {
        print top_package
      } else {
        print dependency
      }
      found = 1
    }
    {
      line = $0
      sub(/#.*/, "", line)
      clean = trim(line)

      if (clean == "") {
        next
      }

      indent = line
      sub(/[^[:space:]].*$/, "", indent)
      level = length(indent)

      if (level == 0) {
        if (in_target) {
          finish_target()
          exit
        }
        in_packages = clean == "packages:"
        current_dependency = ""
        in_target = 0
        in_manager = 0
        top_package = ""
        next
      }

      if (!in_packages) {
        next
      }

      if (level == 2 && clean ~ /^[A-Za-z0-9_.+-]+:[[:space:]]*$/) {
        if (in_target) {
          finish_target()
          exit
        }
        current_dependency = clean
        sub(/:.*/, "", current_dependency)
        in_target = current_dependency == dependency
        in_manager = 0
        top_package = ""
        next
      }

      if (level == 2 && clean ~ /^[A-Za-z0-9_.+-]+:[[:space:]]*/) {
        if (in_target) {
          finish_target()
          exit
        }
        current_dependency = clean
        sub(/:.*/, "", current_dependency)
        in_target = current_dependency == dependency
        in_manager = 0
        saw_manager_section = 0
        top_package = ""
        next
      }

      if (!in_target || level < 4) {
        next
      }

      key = clean
      sub(/:.*/, "", key)
      value = clean
      sub(/^[^:]+:[[:space:]]*/, "", value)

      if (level == 4) {
        in_manager = 0

        if (key == "package" && value != "") {
          top_package = clean_value(value)
          next
        }

        if (key == "commands") {
          next
        }

        if (key == manager) {
          in_manager = 1
          if (value != "") {
            print clean_value(value)
            found = 1
            exit
          }
          next
        }

        next
      }

      if (in_manager && level == 6 && key == "package" && value != "") {
        print clean_value(value)
        found = 1
        exit
      }
    }
    END {
      if (found) {
        exit
      }
      if (in_target) {
        finish_target()
      }
    }
  ' "$package_file"
}

dotfiles_installer_system_dependency_commands() {
  local package_file dependency

  package_file="$1"
  dependency="$2"

  [ -r "$package_file" ] || {
    dotfiles_installer_log "missing system package mapping: $package_file"
    return 1
  }

  awk -v dependency="$dependency" '
    function trim(value) {
      sub(/^[[:space:]]*/, "", value)
      sub(/[[:space:]]*$/, "", value)
      return value
    }
    function clean_value(value) {
      value = trim(value)
      gsub(/^["\047]|["\047]$/, "", value)
      return value
    }
    function finish_target() {
      if (!saw_commands && !saw_package_mapping) {
        print dependency
        found = 1
      }
    }
    {
      line = $0
      sub(/#.*/, "", line)
      clean = trim(line)

      if (clean == "") {
        next
      }

      indent = line
      sub(/[^[:space:]].*$/, "", indent)
      level = length(indent)

      if (level == 0) {
        if (in_target) {
          finish_target()
          exit
        }
        in_packages = clean == "packages:"
        current_dependency = ""
        in_target = 0
        saw_commands = 0
        saw_package_mapping = 0
        next
      }

      if (!in_packages) {
        next
      }

      if (level == 2 && clean ~ /^[A-Za-z0-9_.+-]+:[[:space:]]*$/) {
        if (in_target) {
          finish_target()
          exit
        }
        current_dependency = clean
        sub(/:.*/, "", current_dependency)
        in_target = current_dependency == dependency
        saw_commands = 0
        saw_package_mapping = 0
        next
      }

      if (level == 2 && clean ~ /^[A-Za-z0-9_.+-]+:[[:space:]]*/) {
        if (in_target) {
          finish_target()
          exit
        }
        current_dependency = clean
        sub(/:.*/, "", current_dependency)
        in_target = current_dependency == dependency
        saw_commands = 0
        saw_package_mapping = 0
        next
      }

      if (!in_target || level != 4) {
        next
      }

      key = clean
      sub(/:.*/, "", key)
      value = clean
      sub(/^[^:]+:[[:space:]]*/, "", value)

      if (key == "commands") {
        saw_commands = 1
        value = trim(value)
        if (value == "[]") {
          found = 1
          exit
        }
        if (value ~ /^\[/) {
          sub(/^\[/, "", value)
          sub(/\]$/, "", value)
          count = split(value, values, ",")
          for (i = 1; i <= count; i++) {
            command_name = clean_value(values[i])
            if (command_name != "") {
              print command_name
            }
          }
        } else if (value != "") {
          print clean_value(value)
        }
        found = 1
        exit
      }

      saw_package_mapping = 1
    }
    END {
      if (!found && in_target) {
        finish_target()
      }
    }
  ' "$package_file"
}

dotfiles_installer_system_dependency_command() {
  local package_file dependency command_name

  package_file="$1"
  dependency="$2"

  command_name="$(dotfiles_installer_system_dependency_commands "$package_file" "$dependency" | sed -n '1p')" || return
  if [ -n "$command_name" ]; then
    printf '%s\n' "$command_name"
  else
    printf '%s\n' false
  fi
}

dotfiles_installer_system_dependency_available_path() {
  local package_file dependency command_name command_path

  package_file="$1"
  dependency="$2"

  for command_name in $(dotfiles_installer_system_dependency_commands "$package_file" "$dependency"); do
    if command_path="$(dotfiles_installer_system_command_path "$command_name")"; then
      printf '%s\n' "$command_path"
      return 0
    fi
  done

  return 1
}

dotfiles_installer_system_packages_installed() {
  local manager package

  manager="$1"
  shift

  for package in "$@"; do
    case "$manager" in
      apt)
        dpkg-query -W -f='${Status}' "$package" 2>/dev/null | grep -q 'install ok installed' || return 1
        ;;
      dnf|yum|zypper)
        rpm -q "$package" >/dev/null 2>&1 || return 1
        ;;
      pacman)
        pacman -Q "$package" >/dev/null 2>&1 || return 1
        ;;
      apk)
        apk info -e "$package" >/dev/null 2>&1 || return 1
        ;;
      brew)
        brew list --versions "$package" >/dev/null 2>&1 || return 1
        ;;
      *)
        return 1
        ;;
    esac
  done
}

dotfiles_installer_run_privileged() {
  local mode

  mode="$(dotfiles_installer_resolve_privilege_mode)" || return
  if [ "$mode" = never ]; then
    dotfiles_installer_log "privileged command skipped by privilege mode: $*"
    return 126
  fi

  if [ "$(id -u 2>/dev/null || printf 1)" -eq 0 ]; then
    command "$@"
  elif command -v sudo >/dev/null 2>&1; then
    if [ -n "${DOTFILES_INSTALL_SUDO_PASSWORD:-}" ]; then
      printf '%s\n' "$DOTFILES_INSTALL_SUDO_PASSWORD" | command sudo -S -p '' "$@"
    elif dotfiles_installer_has_tty; then
      command sudo -v || return 126
      dotfiles_installer_start_sudo_keepalive
      command sudo "$@"
    elif command sudo -n -v >/dev/null 2>&1; then
      command sudo -n "$@"
    else
      dotfiles_installer_log "system package install requires root, interactive sudo, passwordless sudo, or DOTFILES_INSTALL_SUDO_PASSWORD: $*"
      return 126
    fi
  else
    dotfiles_installer_log "system package install requires root or sudo: $*"
    return 126
  fi
}

dotfiles_installer_prepare_privileged() {
  local context mode

  context="${1:-system package install}"
  mode="$(dotfiles_installer_resolve_privilege_mode)" || return

  if [ "$mode" = never ]; then
    dotfiles_installer_log "$context skipped by privilege mode"
    return 126
  fi

  if [ "$(id -u 2>/dev/null || printf 1)" -eq 0 ]; then
    return 0
  fi

  command -v sudo >/dev/null 2>&1 || {
    dotfiles_installer_log "$context requires root or sudo"
    return 126
  }

  if [ -n "${DOTFILES_INSTALL_SUDO_PASSWORD:-}" ]; then
    return 0
  fi

  if command sudo -n -v >/dev/null 2>&1; then
    dotfiles_installer_start_sudo_keepalive
    return 0
  fi

  if dotfiles_installer_has_tty; then
    dotfiles_installer_log "$context requires sudo authentication"
    command sudo -v || return 126
    dotfiles_installer_start_sudo_keepalive
    return 0
  fi

  dotfiles_installer_log "$context requires root, interactive sudo, passwordless sudo, or DOTFILES_INSTALL_SUDO_PASSWORD"
  return 126
}

dotfiles_installer_package_manager_template_tokens() {
  local package_file manager field template

  package_file="$1"
  manager="$2"
  field="$3"

  template="$(dotfiles_installer_system_package_manager_field "$package_file" "$manager" "$field")" || return
  dotfiles_installer_yaml_inline_array_values "$template"
}

dotfiles_installer_run_package_manager_template() {
  local package_file manager manager_command field packages privileged token updated_var updated

  package_file="$1"
  manager="$2"
  manager_command="$3"
  field="$4"
  packages="$5"
  privileged="$6"

  set --
  for token in $(dotfiles_installer_package_manager_template_tokens "$package_file" "$manager" "$field"); do
    case "$token" in
      '{command}')
        set -- "$@" "$manager_command"
        ;;
      '{packages}')
        for package in $packages; do
          set -- "$@" "$package"
        done
        ;;
      *'{'*|*'}'*)
        dotfiles_installer_log "unsupported package manager template placeholder in $manager $field: $token"
        return 2
        ;;
      *)
        set -- "$@" "$token"
        ;;
    esac
  done

  [ "$#" -gt 0 ] || {
    dotfiles_installer_log "empty package manager template for $manager $field"
    return 1
  }

  if [ "$privileged" = 1 ]; then
    dotfiles_installer_run_privileged "$@"
  else
    command "$@"
  fi
}

dotfiles_installer_system_repo_step_entries() {
  local package_file manager

  package_file="$1"
  manager="$2"

  awk -v manager="$manager" '
    function trim(value) {
      sub(/^[[:space:]]*/, "", value)
      sub(/[[:space:]]*$/, "", value)
      return value
    }
    function clean_value(value) {
      value = trim(value)
      gsub(/^["\047]|["\047]$/, "", value)
      return value
    }
    function emit() {
      if (cmd != "") {
        print privileged "\034" stdin "\034" cmd
      }
      cmd = ""
      stdin = ""
      privileged = 0
    }
    {
      line = $0
      sub(/#.*/, "", line)
      clean = trim(line)
      if (clean == "") {
        next
      }
      indent = line
      sub(/[^[:space:]].*$/, "", indent)
      level = length(indent)

      if (level == 0) {
        if (in_steps) {
          emit()
        }
        in_section = clean == "package_managers:"
        in_manager = 0
        in_steps = 0
        next
      }

      if (!in_section) {
        next
      }

      if (level == 2 && clean ~ /^-[[:space:]]*name:[[:space:]]*/) {
        if (in_steps) {
          emit()
        }
        value = clean
        sub(/^-[[:space:]]*name:[[:space:]]*/, "", value)
        in_manager = clean_value(value) == manager
        in_steps = 0
        next
      }

      if (!in_manager) {
        next
      }

      if (level == 4 && clean == "repo_setup_cmds:") {
        in_steps = 1
        next
      }

      if (level <= 4 && in_steps && clean != "repo_setup_cmds:") {
        emit()
        in_steps = 0
      }

      if (!in_steps) {
        next
      }

      if (level == 6 && clean ~ /^-[[:space:]]*cmd:[[:space:]]*/) {
        emit()
        cmd = clean
        sub(/^-[[:space:]]*cmd:[[:space:]]*/, "", cmd)
        next
      }

      if (level == 8 && clean ~ /^cmd:[[:space:]]*/) {
        cmd = clean
        sub(/^cmd:[[:space:]]*/, "", cmd)
        next
      }

      if (level == 8 && clean ~ /^stdin:[[:space:]]*/) {
        stdin = clean
        sub(/^stdin:[[:space:]]*/, "", stdin)
        stdin = clean_value(stdin)
        next
      }

      if (level == 8 && clean ~ /^privileged:[[:space:]]*/) {
        value = clean
        sub(/^privileged:[[:space:]]*/, "", value)
        value = clean_value(value)
        privileged = value == "true" || value == "yes" || value == "on" || value == "1" ? 1 : 0
        next
      }
    }
    END {
      if (in_steps) {
        emit()
      }
    }
  ' "$package_file"
}

dotfiles_installer_system_package_repo_arg() {
  local package_file dependency manager key

  package_file="$1"
  dependency="$2"
  manager="$3"
  key="$4"

  awk -v dependency="$dependency" -v manager="$manager" -v wanted_key="$key" '
    function trim(value) {
      sub(/^[[:space:]]*/, "", value)
      sub(/[[:space:]]*$/, "", value)
      return value
    }
    function clean_value(value) {
      value = trim(value)
      gsub(/^["\047]|["\047]$/, "", value)
      return value
    }
    {
      line = $0
      sub(/#.*/, "", line)
      clean = trim(line)
      if (clean == "") {
        next
      }
      indent = line
      sub(/[^[:space:]].*$/, "", indent)
      level = length(indent)

      if (level == 0) {
        in_packages = clean == "packages:"
        in_dependency = 0
        in_manager = 0
        in_args = 0
        next
      }
      if (!in_packages) {
        next
      }
      if (level == 2 && clean ~ /^[A-Za-z0-9_.+-]+:[[:space:]]*$/) {
        current_dependency = clean
        sub(/:.*/, "", current_dependency)
        in_dependency = current_dependency == dependency
        in_manager = 0
        in_args = 0
        next
      }
      if (!in_dependency) {
        next
      }
      if (level == 4) {
        key = clean
        sub(/:.*/, "", key)
        in_manager = key == manager
        in_args = 0
        next
      }
      if (in_manager && level == 6 && clean == "repo_setup_args:") {
        in_args = 1
        next
      }
      if (in_args && level == 8) {
        key = clean
        sub(/:.*/, "", key)
        value = clean
        sub(/^[^:]+:[[:space:]]*/, "", value)
        if (key == wanted_key) {
          print clean_value(value)
          found = 1
          exit
        }
      }
    }
    END { exit found ? 0 : 1 }
  ' "$package_file"
}

dotfiles_installer_system_package_has_repo_setup() {
  dotfiles_installer_system_package_repo_arg "$1" "$2" "$3" repo_key_url >/dev/null 2>&1 ||
    dotfiles_installer_system_package_repo_arg "$1" "$2" "$3" repo_source >/dev/null 2>&1
}

dotfiles_installer_system_repo_template_value() {
  local package_file dependency manager workdir key value

  package_file="$1"
  dependency="$2"
  manager="$3"
  workdir="$4"
  key="$5"

  case "$key" in
    repo_keyring_dir)
      value="$(dotfiles_installer_system_repo_template_value "$package_file" "$dependency" "$manager" "$workdir" repo_keyring)" || return
      printf '%s\n' "${value%/*}"
      ;;
    repo_key_tmp)
      printf '%s\n' "$workdir/$dependency-repo-key.asc"
      ;;
    repo_key_tmp_gpg)
      printf '%s\n' "$workdir/$dependency-repo-key.gpg"
      ;;
    repo_source_tmp)
      printf '%s\n' "$workdir/$dependency-repo-source.list"
      ;;
    *)
      dotfiles_installer_system_package_repo_arg "$package_file" "$dependency" "$manager" "$key"
      ;;
  esac
}

dotfiles_installer_render_system_repo_token() {
  local package_file dependency manager workdir token key

  package_file="$1"
  dependency="$2"
  manager="$3"
  workdir="$4"
  token="$5"

  case "$token" in
    \{*\})
      key="${token#\{}"
      key="${key%\}}"
      dotfiles_installer_system_repo_template_value "$package_file" "$dependency" "$manager" "$workdir" "$key" || {
        dotfiles_installer_log "missing repo setup template value for $dependency: $token"
        return 2
      }
      ;;
    *'{'*|*'}'*)
      dotfiles_installer_log "unsupported embedded repo setup placeholder for $dependency: $token"
      return 2
      ;;
    *)
      printf '%s\n' "$token"
      ;;
  esac
}

dotfiles_installer_run_system_repo_step() {
  local package_file dependency manager workdir privileged stdin template token rendered rendered_stdin

  package_file="$1"
  dependency="$2"
  manager="$3"
  workdir="$4"
  privileged="$5"
  stdin="$6"
  template="$7"

  set --
  for token in $(dotfiles_installer_yaml_inline_array_values "$template"); do
    rendered="$(dotfiles_installer_render_system_repo_token "$package_file" "$dependency" "$manager" "$workdir" "$token")" || return
    set -- "$@" "$rendered"
  done

  [ "$#" -gt 0 ] || {
    dotfiles_installer_log "empty repo setup command for $dependency"
    return 1
  }

  if [ -n "$stdin" ]; then
    rendered_stdin="$(dotfiles_installer_render_system_repo_token "$package_file" "$dependency" "$manager" "$workdir" "$stdin")" || return
    if [ "$privileged" = 1 ] && [ -n "${DOTFILES_INSTALL_SUDO_PASSWORD:-}" ]; then
      dotfiles_installer_log "privileged repo setup commands with stdin are not supported when DOTFILES_INSTALL_SUDO_PASSWORD is set"
      return 2
    fi
    if [ "$privileged" = 1 ]; then
      printf '%s\n' "$rendered_stdin" | dotfiles_installer_run_privileged "$@"
    else
      printf '%s\n' "$rendered_stdin" | command "$@"
    fi
    return
  fi

  if [ "$privileged" = 1 ]; then
    dotfiles_installer_run_privileged "$@"
  else
    command "$@"
  fi
}

dotfiles_installer_run_system_repo_setup_steps() {
  local package_file dependency manager workdir repo_source repo_source_tmp separator step privileged stdin template rc

  package_file="$1"
  dependency="$2"
  manager="$3"

  workdir="$(dotfiles_installer_mkworkdir)" || return

  repo_source="$(dotfiles_installer_system_package_repo_arg "$package_file" "$dependency" "$manager" repo_source 2>/dev/null || true)"
  if [ -n "$repo_source" ]; then
    repo_source_tmp="$(dotfiles_installer_system_repo_template_value "$package_file" "$dependency" "$manager" "$workdir" repo_source_tmp)" || {
      rm -rf "$workdir"
      return 1
    }
    printf '%s\n' "$repo_source" >"$repo_source_tmp" || {
      rm -rf "$workdir"
      return 1
    }
  fi

  # A non-whitespace separator preserves the intentionally empty stdin field.
  separator="$(printf '\034')"
  while IFS="$separator" read -r privileged stdin template; do
    [ -n "$template" ] || continue
    dotfiles_installer_run_system_repo_step "$package_file" "$dependency" "$manager" "$workdir" "$privileged" "$stdin" "$template" || {
      rc=$?
      rm -rf "$workdir"
      return "$rc"
    }
  done <<EOF
$(dotfiles_installer_system_repo_step_entries "$package_file" "$manager")
EOF

  rm -rf "$workdir"
}

dotfiles_installer_install_system_packages() {
  local package_file manager manager_command packages updated_var updated

  package_file="$1"
  manager="$2"
  manager_command="$3"
  packages="$4"

  [ -n "$packages" ] || {
    dotfiles_installer_log "empty system package list"
    return 1
  }

  if dotfiles_installer_system_package_manager_field "$package_file" "$manager" update_cmd >/dev/null 2>&1; then
    updated_var="DOTFILES_INSTALLER_SYSTEM_UPDATED_$(dotfiles_installer_log_slug "$manager")"
    updated_var="$(printf '%s\n' "$updated_var" | tr '.-' '__')"
    eval "updated=\${$updated_var:-0}"
    if [ "$updated" -ne 1 ]; then
      case "$manager" in
        brew)
          dotfiles_installer_run_package_manager_template "$package_file" "$manager" "$manager_command" update_cmd "" 0 || return
          ;;
        *)
          dotfiles_installer_run_package_manager_template "$package_file" "$manager" "$manager_command" update_cmd "" 1 || return
          ;;
      esac
      eval "$updated_var=1"
    fi
  fi

  case "$manager" in
    brew)
      dotfiles_installer_run_package_manager_template "$package_file" "$manager" "$manager_command" install_cmd "$packages" 0
      ;;
    *)
      dotfiles_installer_run_package_manager_template "$package_file" "$manager" "$manager_command" install_cmd "$packages" 1
      ;;
  esac
}

dotfiles_installer_system_dependency_status() {
  local dependency manager package_file manager_info manager_command packages command_path

  dependency="$1"
  package_file="${DOTFILES_INSTALLER_SYSTEM_PACKAGES_FILE:-${XDG_CONFIG_HOME:-$HOME/.config}/dotfiles/system-packages.yaml}"

  if command_path="$(dotfiles_installer_system_dependency_available_path "$package_file" "$dependency")"; then
    printf '%-16s system-installed %s\n' "$dependency" "$command_path"
  elif manager_info="$(dotfiles_installer_system_package_manager_info "$package_file")"; then
    set -- $manager_info
    manager="$1"
    manager_command="$2"
    packages="$(dotfiles_installer_system_package_names "$package_file" "$dependency" "$manager")" || return
    if [ -n "$packages" ] && dotfiles_installer_system_packages_installed "$manager" $packages; then
      printf '%-16s system-installed (%s: %s)\n' "$dependency" "$manager" "$packages"
    elif [ -n "$packages" ]; then
      printf '%-16s system-missing (%s: %s)\n' "$dependency" "$manager" "$packages"
    else
      printf '%-16s system-missing\n' "$dependency"
    fi
  else
    printf '%-16s system-missing\n' "$dependency"
  fi
}

dotfiles_installer_run_system_dependency() {
  local dependency package_file dry_run force check_only manager_info manager manager_command packages command_path commands updated_var

  dependency="$1"
  shift
  package_file="${DOTFILES_INSTALLER_SYSTEM_PACKAGES_FILE:-${XDG_CONFIG_HOME:-$HOME/.config}/dotfiles/system-packages.yaml}"
  dry_run=0
  force=0
  check_only=0

  while [ "$#" -gt 0 ]; do
    case "$1" in
      --check)
        check_only=1
        shift
        ;;
      --dry-run)
        dry_run=1
        shift
        ;;
      --force)
        force=1
        shift
        ;;
      --bin-dir)
        [ "$#" -ge 2 ] || {
          dotfiles_installer_log "--bin-dir requires a value"
          return 2
        }
        shift 2
        ;;
      --)
        shift
        break
        ;;
      *)
        dotfiles_installer_log "unexpected argument for system dependency $dependency: $1"
        return 2
        ;;
    esac
  done

  if [ "$check_only" -eq 1 ]; then
    dotfiles_installer_system_dependency_status "$dependency"
    return 0
  fi

  manager_info="$(dotfiles_installer_system_package_manager_info "$package_file")" || {
    dotfiles_installer_log "no supported system package manager found for $dependency"
    return 127
  }
  set -- $manager_info
  manager="$1"
  manager_command="$2"

  commands="$(dotfiles_installer_system_dependency_commands "$package_file" "$dependency")" || return

  if [ "$force" -eq 0 ]; then
    if command_path="$(dotfiles_installer_system_dependency_available_path "$package_file" "$dependency")"; then
      dotfiles_installer_log "$dependency already available at $command_path"
      return 0
    fi
  fi

  packages="$(dotfiles_installer_system_package_names "$package_file" "$dependency" "$manager")" || return
  [ -n "$packages" ] || {
    dotfiles_installer_log "no $manager package mapping found for system dependency: $dependency"
    return 1
  }

  if [ "$force" -eq 0 ] && [ -z "$commands" ] &&
    dotfiles_installer_system_packages_installed "$manager" $packages; then
    dotfiles_installer_log "$dependency already installed via $manager package(s): $packages"
    return 0
  fi

  if [ "$dry_run" -eq 1 ]; then
    if dotfiles_installer_system_package_has_repo_setup "$package_file" "$dependency" "$manager"; then
      dotfiles_installer_log "would configure $manager repository for $dependency"
    fi
    dotfiles_installer_log "would install system dependency $dependency via $manager package(s): $packages"
    return 0
  fi

  case "$manager" in
    brew) ;;
    *) dotfiles_installer_prepare_privileged "$manager package install for $dependency" || return ;;
  esac
  if dotfiles_installer_system_package_has_repo_setup "$package_file" "$dependency" "$manager"; then
    dotfiles_installer_run_logged "$dependency" "$manager repository setup" dotfiles_installer_run_system_repo_setup_steps "$package_file" "$dependency" "$manager" || return
    updated_var="DOTFILES_INSTALLER_SYSTEM_UPDATED_$(dotfiles_installer_log_slug "$manager")"
    updated_var="$(printf '%s\n' "$updated_var" | tr '.-' '__')"
    eval "$updated_var=0"
  fi
  dotfiles_installer_run_logged "$dependency" "$manager package manager" dotfiles_installer_install_system_packages "$package_file" "$manager" "$manager_command" "$packages" || return

  if [ -z "$commands" ]; then
    dotfiles_installer_system_packages_installed "$manager" $packages || {
      dotfiles_installer_log "system package install completed but $dependency package check still fails"
      return 1
    }
  else
    dotfiles_installer_system_dependency_available_path "$package_file" "$dependency" >/dev/null 2>&1 || {
      dotfiles_installer_log "system package install completed but $dependency is still unavailable"
      return 1
    }
  fi
}

dotfiles_installer_system_package_tool() {
  local tool

  tool="$1"
  shift

  dotfiles_installer_run_system_dependency "$tool" "$@"
}

dotfiles_installer_find_completion_file() {
  local file_name search_root candidate found

  file_name="$1"
  shift
  found=

  for search_root in "$@"; do
    [ -n "$search_root" ] || continue
    [ -d "$search_root" ] || continue
    while IFS= read -r candidate; do
      [ -n "$candidate" ] || continue
      if [ -z "$found" ] || [ "$candidate" -nt "$found" ]; then
        found="$candidate"
      fi
    done <<EOF
$(command find "$search_root" -type f -name "$file_name" -print 2>/dev/null)
EOF
  done

  [ -n "$found" ] || return 1
  printf '%s\n' "$found"
}

dotfiles_installer_install_completion_files() {
  local command_name zsh_source bash_source fish_source
  local zsh_dir bash_dir fish_dir installed

  command_name="$1"
  shift
  installed=0

  zsh_source="$(dotfiles_installer_find_completion_file "_$command_name" "$@" 2>/dev/null)" || zsh_source=
  bash_source="$(dotfiles_installer_find_completion_file "$command_name.bash" "$@" 2>/dev/null)" || bash_source=
  fish_source="$(dotfiles_installer_find_completion_file "$command_name.fish" "$@" 2>/dev/null)" || fish_source=

  [ -n "$zsh_source$bash_source$fish_source" ] || return 0

  zsh_dir="${XDG_DATA_HOME:-$HOME/.local/share}/zsh/completions"
  bash_dir="${BASH_COMPLETION_USER_DIR:-${XDG_DATA_HOME:-$HOME/.local/share}/bash-completion}/completions"
  fish_dir="${XDG_DATA_HOME:-$HOME/.local/share}/fish/vendor_completions.d"

  if [ -n "$zsh_source" ]; then
    command mkdir -p "$zsh_dir" || return
    command install -m 0644 "$zsh_source" "$zsh_dir/_$command_name" || return
    installed=1
  fi
  if [ -n "$bash_source" ]; then
    command mkdir -p "$bash_dir" || return
    command install -m 0644 "$bash_source" "$bash_dir/$command_name.bash" || return
    installed=1
  fi
  if [ -n "$fish_source" ]; then
    command mkdir -p "$fish_dir" || return
    command install -m 0644 "$fish_source" "$fish_dir/$command_name.fish" || return
    installed=1
  fi

  [ "$installed" -eq 0 ] || dotfiles_installer_log "installed shell completions for $command_name"
}

dotfiles_installer_install_cargo_completions() {
  local cargo_target_dir command_name registry_src

  cargo_target_dir="$1"
  command_name="$2"
  registry_src="${CARGO_HOME:-}/registry/src"

  dotfiles_installer_install_completion_files "$command_name" "$cargo_target_dir" "$registry_src"
}

dotfiles_installer_install_github_completion_archive() {
  local repo command_name asset_filter workdir archive asset_url rc

  repo="$1"
  command_name="$2"
  asset_filter="${3:-completion}"

  dotfiles_installer_require_command curl || return
  dotfiles_installer_require_command jq || return
  dotfiles_installer_require_command tar || return
  dotfiles_installer_require_command find || return
  dotfiles_installer_require_command install || return

  workdir="$(dotfiles_installer_mkworkdir)" || return
  archive="$workdir/completion.tar.gz"
  rc=0

  asset_url="$(dotfiles_installer_github_asset_url "$repo" --match "$asset_filter" --ext .tar.gz)" || asset_url=
  if [ -z "$asset_url" ]; then
    dotfiles_installer_log "no matching completion archive found for $repo"
    rm -rf "$workdir"
    return 1
  fi

  if dotfiles_installer_download_url "$asset_url" "$archive" &&
    dotfiles_installer_extract_archive "$archive" "$workdir"; then
    dotfiles_installer_install_completion_files "$command_name" "$workdir" || rc=$?
  else
    rc=$?
  fi

  rm -rf "$workdir"
  return "$rc"
}

dotfiles_installer_run_cargo_tool() {
  local manifest tool command_name package_spec install_root cargo_bin cargo_target_root cargo_target_dir cargo_tmp_dir cargo_arg rc

  manifest="$1"
  tool="$2"
  shift 2

  command_name="$(dotfiles_installer_manifest_field "$manifest" "$tool" command 2>/dev/null)" || command_name="$tool"
  package_spec="$(dotfiles_installer_manifest_field "$manifest" "$tool" package 2>/dev/null)" || package_spec="$tool"

  dotfiles_installer_begin "$tool" "$command_name" "$@" || return
  cargo_target_root="${DOTFILES_INSTALLER_CARGO_TARGET_ROOT:-${XDG_CACHE_HOME:-$HOME/.cache}/dotfiles/cargo-install}"
  cargo_target_dir="$cargo_target_root/$tool"
  cargo_tmp_dir="$cargo_target_root/tmp"

  if [ "$DOTFILES_INSTALLER_HANDLED" -eq 1 ]; then
    if [ "$DOTFILES_INSTALLER_CHECK_ONLY" -eq 0 ] && [ "$DOTFILES_INSTALLER_DRY_RUN" -eq 0 ]; then
      dotfiles_installer_install_cargo_completions "$cargo_target_dir" "$command_name"
    fi
    return 0
  fi

  install_root="$(dotfiles_installer_prefix_for_bin_dir)" || return
  cargo_bin="$CARGO_HOME/bin/cargo"

  if [ "$DOTFILES_INSTALLER_DRY_RUN" -eq 0 ]; then
    [ -x "$cargo_bin" ] || {
      dotfiles_installer_log "managed cargo is unavailable at $cargo_bin"
      return 1
    }
    mkdir -p "$cargo_target_dir" "$cargo_tmp_dir" || return
  else
    dotfiles_installer_log "would use managed cargo $cargo_bin"
    dotfiles_installer_log "would use cargo target dir $cargo_target_dir"
    dotfiles_installer_log "would use cargo temp dir $cargo_tmp_dir"
  fi

  set -- install --root "$install_root" --target-dir "$cargo_target_dir"
  [ "$DOTFILES_INSTALLER_FORCE" -eq 1 ] && set -- "$@" --force

  while IFS= read -r cargo_arg; do
    [ -n "$cargo_arg" ] || continue
    set -- "$@" "$cargo_arg"
  done <<EOF
$(dotfiles_installer_manifest_values "$manifest" "$tool" cargo_args)
EOF

  set -- "$@" "$package_spec"

  rc=0
  dotfiles_installer_run_logged_current "cargo install" \
    env TMPDIR="$cargo_tmp_dir" "$cargo_bin" "$@" || rc=$?

  if [ "$rc" -eq 0 ] && [ "$DOTFILES_INSTALLER_DRY_RUN" -eq 0 ]; then
    [ -x "$DOTFILES_INSTALLER_BIN_DIR/$command_name" ] || {
      dotfiles_installer_log "cargo install completed but $command_name is unavailable in $DOTFILES_INSTALLER_BIN_DIR"
      rc=1
    }
  fi

  if [ "$rc" -eq 0 ] && [ "$DOTFILES_INSTALLER_DRY_RUN" -eq 0 ]; then
    dotfiles_installer_install_cargo_completions "$cargo_target_dir" "$command_name" || rc=$?
  fi

  return "$rc"
}

dotfiles_installer_run_go_tool() {
  local manifest tool command_name package_spec go_arg rc

  manifest="$1"
  tool="$2"
  shift 2

  command_name="$(dotfiles_installer_manifest_field "$manifest" "$tool" command 2>/dev/null)" || command_name="$tool"
  package_spec="$(dotfiles_installer_manifest_field "$manifest" "$tool" package 2>/dev/null)" || package_spec="$tool"

  dotfiles_installer_begin "$tool" "$command_name" "$@" || return
  if [ "$DOTFILES_INSTALLER_HANDLED" -eq 1 ]; then
    return 0
  fi

  if [ "$DOTFILES_INSTALLER_DRY_RUN" -eq 0 ]; then
    dotfiles_installer_require_command go || return
  fi

  set -- install
  while IFS= read -r go_arg; do
    [ -n "$go_arg" ] || continue
    set -- "$@" "$go_arg"
  done <<EOF
$(dotfiles_installer_manifest_values "$manifest" "$tool" go_args)
EOF

  set -- "$@" "$package_spec"

  rc=0
  dotfiles_installer_run_logged_current "go install" \
    env GOBIN="$DOTFILES_INSTALLER_BIN_DIR" go "$@" || rc=$?

  if [ "$rc" -eq 0 ] && [ "$DOTFILES_INSTALLER_DRY_RUN" -eq 0 ]; then
    [ -x "$DOTFILES_INSTALLER_BIN_DIR/$command_name" ] || {
      dotfiles_installer_log "go install completed but $command_name is unavailable in $DOTFILES_INSTALLER_BIN_DIR"
      rc=1
    }
  fi

  return "$rc"
}

dotfiles_installer_run_npm_tool() {
  local manifest tool command_name package_spec install_prefix npm_arg rc

  manifest="$1"
  tool="$2"
  shift 2

  command_name="$(dotfiles_installer_manifest_field "$manifest" "$tool" command 2>/dev/null)" || command_name="$tool"
  package_spec="$(dotfiles_installer_manifest_field "$manifest" "$tool" package 2>/dev/null)" || package_spec="$tool"

  dotfiles_installer_begin "$tool" "$command_name" "$@" || return
  if [ "$DOTFILES_INSTALLER_HANDLED" -eq 1 ]; then
    return 0
  fi

  install_prefix="$(dotfiles_installer_prefix_for_bin_dir)" || return

  if [ "$DOTFILES_INSTALLER_DRY_RUN" -eq 0 ]; then
    dotfiles_installer_require_command npm || return
  fi

  set -- install --global --prefix "$install_prefix"
  while IFS= read -r npm_arg; do
    [ -n "$npm_arg" ] || continue
    set -- "$@" "$npm_arg"
  done <<EOF
$(dotfiles_installer_manifest_values "$manifest" "$tool" npm_args)
EOF

  set -- "$@" "$package_spec"

  rc=0
  dotfiles_installer_run_logged_current "npm install" npm "$@" || rc=$?

  if [ "$rc" -eq 0 ] && [ "$DOTFILES_INSTALLER_DRY_RUN" -eq 0 ]; then
    [ -x "$DOTFILES_INSTALLER_BIN_DIR/$command_name" ] || {
      dotfiles_installer_log "npm install completed but $command_name is unavailable in $DOTFILES_INSTALLER_BIN_DIR"
      rc=1
    }
  fi

  return "$rc"
}

dotfiles_installer_run_uv_tool() {
  local manifest tool command_name package_spec uv_arg rc

  manifest="$1"
  tool="$2"
  shift 2

  command_name="$(dotfiles_installer_manifest_field "$manifest" "$tool" command 2>/dev/null)" || command_name="$tool"
  package_spec="$(dotfiles_installer_manifest_field "$manifest" "$tool" package 2>/dev/null)" || package_spec="$tool"

  dotfiles_installer_begin "$tool" "$command_name" "$@" || return
  if [ "$DOTFILES_INSTALLER_HANDLED" -eq 1 ]; then
    return 0
  fi

  if [ "$DOTFILES_INSTALLER_DRY_RUN" -eq 0 ]; then
    dotfiles_installer_require_command uv || return
  fi

  set -- tool install
  [ "$DOTFILES_INSTALLER_FORCE" -eq 1 ] && set -- "$@" --force

  while IFS= read -r uv_arg; do
    [ -n "$uv_arg" ] || continue
    set -- "$@" "$uv_arg"
  done <<EOF
$(dotfiles_installer_manifest_values "$manifest" "$tool" uv_args)
EOF

  set -- "$@" "$package_spec"

  rc=0
  dotfiles_installer_run_logged_current "uv tool install" \
    env UV_TOOL_BIN_DIR="$DOTFILES_INSTALLER_BIN_DIR" UV_NO_MODIFY_PATH=1 \
    uv "$@" || rc=$?

  if [ "$rc" -eq 0 ] && [ "$DOTFILES_INSTALLER_DRY_RUN" -eq 0 ]; then
    [ -x "$DOTFILES_INSTALLER_BIN_DIR/$command_name" ] || {
      dotfiles_installer_log "uv tool install completed but $command_name is unavailable in $DOTFILES_INSTALLER_BIN_DIR"
      rc=1
    }
  fi

  return "$rc"
}

dotfiles_installer_run() {
  local tool function_name

  tool="$1"
  shift
  function_name="$(dotfiles_installer_get_function "$tool")"

  [ -n "$function_name" ] || {
    dotfiles_installer_log "unsupported tool: $tool"
    return 2
  }

  "$function_name" "$@"
}

dotfiles_installer_update_manifest_tool() {
  local tool

  tool="$1"
  shift

  if ! command -v dotfiles-install-tools >/dev/null 2>&1; then
    dotfiles_installer_log "dotfiles-install-tools is unavailable on PATH"
    return 127
  fi

  command dotfiles-install-tools --force "$@" "$tool"
}

dotfiles_installer_function_suffix() {
  printf '%s' "$1" | sed 's/[^A-Za-z0-9_]/_/g'
}

dotfiles_installer_run_selected_tool() {
  local manifest tool method

  manifest="$1"
  tool="$2"
  shift 2

  if dotfiles_installer_manifest_node_exists "$manifest" "$tool"; then
    method="$(dotfiles_installer_dependency_method "$manifest" "$tool")" || return
  elif dotfiles_installer_is_bootstrap_dependency "$manifest" "$tool"; then
    method=system
  else
    dotfiles_installer_log "unsupported selected tool: $tool"
    return 2
  fi

  if [ "$method" = system ]; then
    dotfiles_installer_run_system_dependency "$tool" "$@"
  elif [ "$method" = cargo ]; then
    dotfiles_installer_run_cargo_tool "$manifest" "$tool" "$@"
  elif [ "$method" = go ]; then
    dotfiles_installer_run_go_tool "$manifest" "$tool" "$@"
  elif [ "$method" = npm ]; then
    dotfiles_installer_run_npm_tool "$manifest" "$tool" "$@"
  elif [ "$method" = installer ]; then
    dotfiles_installer_run "$tool" "$@"
  elif [ "$method" = uv ]; then
    dotfiles_installer_run_uv_tool "$manifest" "$tool" "$@"
  else
    dotfiles_installer_log "unsupported install method for $tool: $method"
    return 2
  fi
}

dotfiles_installer_require_command() {
  local cmd

  cmd="$1"
  command -v "$cmd" >/dev/null 2>&1 || {
    dotfiles_installer_log "$DOTFILES_INSTALLER_TOOL requires missing command: $cmd"
    return 127
  }
}

dotfiles_installer_status() {
  local tool command_name command_path target

  tool="$1"
  command_name="$2"
  target="$DOTFILES_INSTALLER_BIN_DIR/$command_name"

  if [ -x "$target" ]; then
    printf '%-16s installed %s\n' "$tool" "$target"
  elif command_path="$(command -v "$command_name" 2>/dev/null)"; then
    printf '%-16s missing from %s (found %s)\n' "$tool" "$DOTFILES_INSTALLER_BIN_DIR" "$command_path"
  else
    printf '%-16s missing\n' "$tool"
  fi
}

dotfiles_installer_begin() {
  DOTFILES_INSTALLER_TOOL="$1"
  DOTFILES_INSTALLER_COMMAND="$2"
  shift 2

  dotfiles_installer_export_managed_environment

  if [ -n "${DOTFILES_INSTALL_BIN_DIR:-}" ]; then
    DOTFILES_INSTALLER_BIN_DIR="$DOTFILES_INSTALL_BIN_DIR"
  else
    [ -n "${HOME:-}" ] || {
      dotfiles_installer_log "HOME must be set or DOTFILES_INSTALL_BIN_DIR must be provided"
      return 1
    }
    DOTFILES_INSTALLER_BIN_DIR="$HOME/.local/bin"
  fi

  DOTFILES_INSTALLER_DRY_RUN=0
  DOTFILES_INSTALLER_FORCE=0
  DOTFILES_INSTALLER_CHECK_ONLY=0
  DOTFILES_INSTALLER_HANDLED=0

  while [ "$#" -gt 0 ]; do
    case "$1" in
      --check)
        DOTFILES_INSTALLER_CHECK_ONLY=1
        shift
        ;;
      --dry-run)
        DOTFILES_INSTALLER_DRY_RUN=1
        shift
        ;;
      --force)
        DOTFILES_INSTALLER_FORCE=1
        shift
        ;;
      --bin-dir)
        [ "$#" -ge 2 ] || {
          dotfiles_installer_log "--bin-dir requires a value"
          return 2
        }
        DOTFILES_INSTALLER_BIN_DIR="$2"
        shift 2
        ;;
      --)
        shift
        break
        ;;
      *)
        dotfiles_installer_log "unexpected argument for $DOTFILES_INSTALLER_TOOL: $1"
        return 2
        ;;
    esac
  done

  case ":${PATH:-}:" in
    *":$DOTFILES_INSTALLER_BIN_DIR:"*) ;;
    *) PATH="$DOTFILES_INSTALLER_BIN_DIR${PATH:+:$PATH}"; export PATH ;;
  esac

  if [ "$DOTFILES_INSTALLER_CHECK_ONLY" -eq 1 ]; then
    dotfiles_installer_status "$DOTFILES_INSTALLER_TOOL" "$DOTFILES_INSTALLER_COMMAND"
    DOTFILES_INSTALLER_HANDLED=1
    return 0
  fi

  if [ "$DOTFILES_INSTALLER_FORCE" -eq 0 ] && [ -x "$DOTFILES_INSTALLER_BIN_DIR/$DOTFILES_INSTALLER_COMMAND" ]; then
    dotfiles_installer_log "$DOTFILES_INSTALLER_TOOL already managed at $DOTFILES_INSTALLER_BIN_DIR/$DOTFILES_INSTALLER_COMMAND; use --force to reinstall"
    DOTFILES_INSTALLER_HANDLED=1
    return 0
  fi

  dotfiles_installer_ensure_bin_dir
}

dotfiles_installer_ensure_bin_dir() {
  if [ "$DOTFILES_INSTALLER_DRY_RUN" -eq 1 ]; then
    dotfiles_installer_log "would create $DOTFILES_INSTALLER_BIN_DIR"
    return 0
  fi

  mkdir -p "$DOTFILES_INSTALLER_BIN_DIR"
}

dotfiles_installer_mkworkdir() {
  mktemp -d "${TMPDIR:-/tmp}/dotfiles-install-${DOTFILES_INSTALLER_TOOL}.XXXXXX"
}

dotfiles_installer_install_file() {
  local src dst

  src="$1"
  dst="$2"

  if [ "$DOTFILES_INSTALLER_DRY_RUN" -eq 1 ]; then
    dotfiles_installer_log "would install $src to $dst"
    return 0
  fi

  command install -m 0755 "$src" "$dst"
}

dotfiles_installer_ensure_managed_command() {
  local command_name target command_path

  command_name="${1:-$DOTFILES_INSTALLER_COMMAND}"
  target="$DOTFILES_INSTALLER_BIN_DIR/$command_name"

  [ -x "$target" ] && return 0

  if [ "$DOTFILES_INSTALLER_DRY_RUN" -eq 1 ]; then
    dotfiles_installer_log "would verify $target exists"
    return 0
  fi

  command_path="$(command -v "$command_name" 2>/dev/null)" || {
    dotfiles_installer_log "$DOTFILES_INSTALLER_TOOL installer did not create $target"
    return 1
  }

  [ -f "$command_path" ] || {
    dotfiles_installer_log "$DOTFILES_INSTALLER_TOOL resolved $command_name to non-file path: $command_path"
    return 1
  }

  dotfiles_installer_install_file "$command_path" "$target"
}

dotfiles_installer_prefix_for_bin_dir() {
  case "$DOTFILES_INSTALLER_BIN_DIR" in
    */bin)
      printf '%s\n' "${DOTFILES_INSTALLER_BIN_DIR%/bin}"
      ;;
    *)
      printf '%s\n' "${HOME:-}/.local"
      ;;
  esac
}

dotfiles_installer_platform_filters() {
  local machine kernel

  machine="$(uname -m 2>/dev/null | tr '[:upper:]' '[:lower:]')"
  kernel="$(uname -s 2>/dev/null | tr '[:upper:]' '[:lower:]')"
  [ -n "$kernel" ] || kernel=unknown

  case "$machine" in
    x86_64|amd64)
      printf '%s\n' \
        "x86_64-unknown-${kernel}-gnu" "x86_64-unknown-${kernel}-musl" \
        "x86_64-${kernel}-gnu" "x86_64-${kernel}-musl" \
        "x86_64-${kernel}" "${kernel}-x86_64" "x86_64_${kernel}" "${kernel}_x86_64" \
        "amd64-${kernel}" "${kernel}-amd64" "amd64_${kernel}" "${kernel}_amd64" \
        "x64-${kernel}" "${kernel}-x64" "x64_${kernel}" "${kernel}_x64" \
        x86_64 amd64 x64 64bit 64-bit
      ;;
    aarch64|arm64)
      printf '%s\n' \
        "aarch64-unknown-${kernel}-gnu" "aarch64-unknown-${kernel}-musl" \
        "aarch64-${kernel}-gnu" "aarch64-${kernel}-musl" \
        "aarch64-${kernel}" "${kernel}-aarch64" "aarch64_${kernel}" "${kernel}_aarch64" \
        "arm64-${kernel}" "${kernel}-arm64" "arm64_${kernel}" "${kernel}_arm64" \
        aarch64 arm64
      ;;
    armv7l|armv7*)
      printf '%s\n' \
        "armv7-unknown-${kernel}-gnueabihf" "armv7-${kernel}-gnueabihf" \
        "armv7-${kernel}" "${kernel}-armv7" "armv7_${kernel}" "${kernel}_armv7" \
        armv7 armhf
      ;;
    armv6l|armv6*)
      printf '%s\n' \
        "armv6-unknown-${kernel}-gnueabihf" "armv6-${kernel}-gnueabihf" \
        "armv6-${kernel}" "${kernel}-armv6" "armv6_${kernel}" "${kernel}_armv6" \
        armv6
      ;;
    i386|i486|i586|i686|x86)
      printf '%s\n' \
        "i686-unknown-${kernel}-gnu" "i686-${kernel}-gnu" \
        "i686-${kernel}" "${kernel}-i686" "i686_${kernel}" "${kernel}_i686" \
        i686 i386 x86 32bit 32-bit
      ;;
    riscv64)
      printf '%s\n' "riscv64-${kernel}" "${kernel}-riscv64" "riscv64_${kernel}" "${kernel}_riscv64" riscv64
      ;;
    *)
      [ -n "$machine" ] && printf '%s\n' "$machine"
      ;;
  esac

  case "$kernel" in
    linux)
      printf '%s\n' linux-gnu linux-musl linux
      ;;
    darwin)
      printf '%s\n' apple-darwin darwin macos osx
      ;;
  esac
}

dotfiles_installer_github_release_json() {
  local repo api_url

  repo="$1"
  api_url="https://api.github.com/repos/$repo/releases/latest"

  if [ -n "${GITHUB_TOKEN:-}" ]; then
    command curl -fsSL -H 'Accept: application/vnd.github+json' -H "Authorization: Bearer $GITHUB_TOKEN" "$api_url"
  else
    command curl -fsSL -H 'Accept: application/vnd.github+json' "$api_url"
  fi
}

dotfiles_installer_github_asset_url() {
  local repo ext_filter filters rejects release_json arch_filters archive_only

  repo="$1"
  shift
  ext_filter=
  filters=
  rejects=
  archive_only=0

  while [ "$#" -gt 0 ]; do
    case "$1" in
      --archive)
        archive_only=1
        shift
        ;;
      --ext)
        [ "$#" -ge 2 ] || {
          dotfiles_installer_log "--ext requires a value"
          return 2
        }
        ext_filter="$2"
        shift 2
        ;;
      --match)
        [ "$#" -ge 2 ] || {
          dotfiles_installer_log "--match requires a value"
          return 2
        }
        filters="${filters}${filters:+
}$2"
        shift 2
        ;;
      --reject)
        [ "$#" -ge 2 ] || {
          dotfiles_installer_log "--reject requires a value"
          return 2
        }
        rejects="${rejects}${rejects:+
}$2"
        shift 2
        ;;
      *)
        dotfiles_installer_log "unexpected release selector argument: $1"
        return 2
        ;;
    esac
  done

  release_json="$(dotfiles_installer_github_release_json "$repo")" || return
  arch_filters="$(dotfiles_installer_platform_filters)"

  printf '%s\n' "$release_json" |
    command jq -r \
      --arg filters "$filters" \
      --arg rejects "$rejects" \
      --arg arch_filters "$arch_filters" \
      --arg archive_only "$archive_only" \
      --arg ext_filter "$ext_filter" '
      def pieces($value): $value | split("\n") | map(select(. != "") | ascii_downcase);
      def asset_name: (.name // "") | ascii_downcase;
      def contains_part($part): asset_name | contains($part);
      def known_arch:
        "(^|[-_.])(x86_64|amd64|x64|aarch64|arm64|armv[0-9]+|armhf|i[3-6]86|x86|riscv64)([-_.]|$)";
      def archive_ext:
        "\\.(tar\\.gz|tgz|tar\\.xz|txz|tar\\.bz2|tbz2|tbz|zip)$";
      def package_ext:
        "\\.(deb|rpm|apk|pkg|msi|dmg|appimage)$";
      def support_file:
        "(^|[-_.])(sha256|sha512|sha1|checksums?|sbom)([-_.]|$)|\\.(sig|asc|minisig|pem|json|spdx)$";
      def arch_rank($arches):
        ([range(0; ($arches | length)) as $i | select(contains_part($arches[$i])) | $i][0]) as $rank |
        if $rank != null then $rank
        elif asset_name | test("(^|[-_.])(universal|portable|all|any)([-_.]|$)") then 40
        elif asset_name | test(known_arch) then 600
        else 50
        end;
      def kind_rank:
        if asset_name | test(support_file) then 950
        elif ((asset_name | test(archive_ext) | not) and (asset_name | test(package_ext) | not)) then 0
        elif asset_name | test(package_ext) then 10
        elif asset_name | test(archive_ext) then 20
        else 30
        end;

      (pieces($filters)) as $filters |
      (pieces($rejects)) as $rejects |
      (pieces($arch_filters)) as $arches |
      ($archive_only == "1") as $archive_only |
      ($ext_filter | ascii_downcase) as $ext |
      (.assets // [] | map({
        name: .name,
        url: .browser_download_url
      })) |
      map(select(. as $asset | all($filters[]; . as $filter | ($asset.name // "" | ascii_downcase | contains($filter))))) |
      map(select(. as $asset | all($rejects[]; . as $reject | (($asset.name // "" | ascii_downcase | contains($reject)) | not)))) |
      if $archive_only then map(select(asset_name | test(archive_ext))) else . end |
      if $ext != "" then map(select(asset_name | contains($ext))) else . end |
      map(. + {
        score: ((arch_rank($arches) * 1000) + kind_rank),
        arch_score: arch_rank($arches),
        kind_score: kind_rank
      }) |
      sort_by(.score, (.name | ascii_downcase)) |
      .[0].url // empty
    '
}

dotfiles_installer_github_source_url() {
  dotfiles_installer_github_release_json "$1" | command jq -r '.tarball_url // empty'
}

dotfiles_installer_github_latest_tag() {
  dotfiles_installer_github_release_json "$1" | command jq -r '.tag_name // empty'
}

dotfiles_installer_download_url() {
  local url output retries delay max_time

  url="$1"
  output="$2"

  [ -n "$url" ] || {
    dotfiles_installer_log "empty download URL"
    return 1
  }

  mkdir -p "$(dirname "$output")" || return

  retries="$(dotfiles_installer_positive_integer_or_default "${DOTFILES_INSTALLER_DOWNLOAD_RETRIES:-5}" 5)" || return
  delay="$(dotfiles_installer_positive_integer_or_default "${DOTFILES_INSTALLER_DOWNLOAD_RETRY_DELAY:-2}" 2)" || return
  max_time="$(dotfiles_installer_positive_integer_or_default "${DOTFILES_INSTALLER_DOWNLOAD_RETRY_MAX_TIME:-180}" 180)" || return

  set -- -fsSL --retry "$retries" --retry-delay "$delay" --retry-max-time "$max_time"
  if command curl --help all 2>/dev/null | grep -q -- '--retry-all-errors'; then
    set -- "$@" --retry-all-errors
  fi
  if command curl --help all 2>/dev/null | grep -q -- '--retry-connrefused'; then
    set -- "$@" --retry-connrefused
  fi

  command curl "$@" -o "$output" "$url"
}

dotfiles_installer_extract_archive() {
  local archive dest

  archive="$1"
  dest="$2"

  case "$archive" in
    *.tar.gz|*.tgz)
      dotfiles_installer_require_command tar || return
      command tar -xzf "$archive" -C "$dest"
      ;;
    *.tar.xz|*.txz)
      dotfiles_installer_require_command tar || return
      dotfiles_installer_require_command xz || return
      command tar -xJf "$archive" -C "$dest"
      ;;
    *.tar.bz2|*.tbz2|*.tbz)
      dotfiles_installer_require_command tar || return
      dotfiles_installer_require_command bzip2 || return
      command tar -xjf "$archive" -C "$dest"
      ;;
    *.zip)
      dotfiles_installer_require_command unzip || return
      command unzip -q "$archive" -d "$dest"
      ;;
    *)
      dotfiles_installer_log "unsupported archive: $archive"
      return 1
      ;;
  esac
}

dotfiles_installer_release_executable() {
  local repo binary asset_url target

  repo="$1"
  binary="$2"
  shift 2

  if [ "$DOTFILES_INSTALLER_DRY_RUN" -eq 1 ]; then
    dotfiles_installer_log "would download latest $repo release to $DOTFILES_INSTALLER_BIN_DIR/$binary"
    return 0
  fi

  dotfiles_installer_require_command curl || return
  dotfiles_installer_require_command jq || return
  dotfiles_installer_require_command install || return

  asset_url="$(dotfiles_installer_github_asset_url "$repo" "$@")" || return
  [ -n "$asset_url" ] || {
    dotfiles_installer_log "no matching release asset found for $repo"
    return 1
  }

  target="$DOTFILES_INSTALLER_BIN_DIR/$binary"
  dotfiles_installer_download_url "$asset_url" "$target" || return
  chmod +x "$target"
}

dotfiles_installer_release_archive_binary() {
  local repo binary workdir archive archive_name asset_url found rc

  repo="$1"
  binary="$2"
  shift 2

  if [ "$DOTFILES_INSTALLER_DRY_RUN" -eq 1 ]; then
    dotfiles_installer_log "would download and extract latest $repo release, then install $binary to $DOTFILES_INSTALLER_BIN_DIR/$binary"
    return 0
  fi

  dotfiles_installer_require_command curl || return
  dotfiles_installer_require_command jq || return
  dotfiles_installer_require_command find || return
  dotfiles_installer_require_command sed || return
  dotfiles_installer_require_command install || return

  workdir="$(dotfiles_installer_mkworkdir)" || return
  rc=0
  asset_url="$(dotfiles_installer_github_asset_url "$repo" --archive "$@")" || asset_url=

  if [ -z "$asset_url" ]; then
    dotfiles_installer_log "no matching release archive found for $repo"
    rm -rf "$workdir"
    return 1
  fi

  archive_name="${asset_url%%\?*}"
  archive_name="${archive_name##*/}"
  [ -n "$archive_name" ] || archive_name=asset.archive
  archive="$workdir/$archive_name"

  if dotfiles_installer_download_url "$asset_url" "$archive" &&
    dotfiles_installer_extract_archive "$archive" "$workdir"; then
    found="$(command find "$workdir" -type f -name "$binary" -print | sed -n '1p')"
    if [ -n "$found" ]; then
      dotfiles_installer_install_file "$found" "$DOTFILES_INSTALLER_BIN_DIR/$binary" || rc=$?
    else
      dotfiles_installer_log "could not find $binary in $repo release archive"
      rc=1
    fi
  else
    rc=$?
  fi

  rm -rf "$workdir"
  return "$rc"
}

dotfiles_installer_download_github_source() {
  local repo output source_url

  repo="$1"
  output="$2"

  dotfiles_installer_require_command curl || return
  dotfiles_installer_require_command jq || return

  source_url="$(dotfiles_installer_github_source_url "$repo")" || return
  [ -n "$source_url" ] || {
    dotfiles_installer_log "no source archive found for $repo"
    return 1
  }

  dotfiles_installer_download_url "$source_url" "$output"
}

dotfiles_installer_run_shell_installer() {
  local url shell_name workdir script rc

  url="$1"
  shell_name="$2"
  shift 2

  if [ "$DOTFILES_INSTALLER_DRY_RUN" -eq 1 ]; then
    dotfiles_installer_log "would run installer script from $url with $shell_name"
    return 0
  fi

  dotfiles_installer_require_command curl || return
  dotfiles_installer_require_command "$shell_name" || return

  workdir="$(dotfiles_installer_mkworkdir)" || return
  script="$workdir/installer"
  rc=0
  if dotfiles_installer_download_url "$url" "$script"; then
    dotfiles_installer_run_logged_retry_current "official installer script" "$shell_name" "$script" "$@" || rc=$?
  else
    rc=$?
  fi
  rm -rf "$workdir"
  return "$rc"
}

dotfiles_installer_manifest_installer_command() {
  local manifest tool command_name binary

  manifest="$1"
  tool="$2"

  command_name="$(dotfiles_installer_manifest_field "$manifest" "$tool" command 2>/dev/null)" || command_name=
  if [ -n "$command_name" ]; then
    printf '%s\n' "$command_name"
    return
  fi

  binary="$(dotfiles_installer_manifest_installer_field "$manifest" "$tool" binary 2>/dev/null)" || binary=
  if [ -n "$binary" ]; then
    printf '%s\n' "$binary"
  else
    printf '%s\n' "$tool"
  fi
}

dotfiles_installer_run_manifest_shell_script() {
  local manifest tool url shell_name workdir script rc env_entry env_key env_value env_seen arg

  manifest="$1"
  tool="$2"
  url="$3"
  shell_name="$4"

  if [ "$DOTFILES_INSTALLER_DRY_RUN" -eq 1 ]; then
    dotfiles_installer_log "would run installer script from $url with $shell_name"
    return 0
  fi

  dotfiles_installer_require_command curl || return
  dotfiles_installer_require_command "$shell_name" || return

  workdir="$(dotfiles_installer_mkworkdir)" || return
  script="$workdir/installer"
  rc=0

  if dotfiles_installer_download_url "$url" "$script"; then
    env_seen=0
    set --
    while IFS= read -r env_entry; do
      [ -n "$env_entry" ] || continue
      env_key="${env_entry%%=*}"
      env_value="${env_entry#*=}"
      env_value="$(dotfiles_installer_render_metadata_value "$env_value")" || {
        rc=$?
        break
      }
      set -- "$@" "$env_key=$env_value"
      env_seen=1
    done <<EOF
$(dotfiles_installer_manifest_installer_env_entries "$manifest" "$tool")
EOF

    if [ "$rc" -eq 0 ]; then
      set -- "$@" "$shell_name" "$script"
      while IFS= read -r arg; do
        [ -n "$arg" ] || continue
        set -- "$@" "$arg"
      done <<EOF
$(dotfiles_installer_manifest_installer_values "$manifest" "$tool" args)
EOF

      if [ "$env_seen" -eq 1 ]; then
        dotfiles_installer_run_logged_retry_current "official installer script" env "$@" || rc=$?
      else
        dotfiles_installer_run_logged_retry_current "official installer script" "$@" || rc=$?
      fi
    fi
  else
    rc=$?
  fi

  rm -rf "$workdir"
  return "$rc"
}

dotfiles_installer_run_manifest_installer() {
  local tool manifest command_name type repo binary url shell_name ensure match_arg rc

  tool="$1"
  shift
  manifest="${DOTFILES_INSTALLER_CURRENT_MANIFEST:-${DOTFILES_INSTALL_TOOLS_MANIFEST:-${XDG_CONFIG_HOME:-$HOME/.config}/dotfiles/install-tools.yaml}}"

  command_name="$(dotfiles_installer_manifest_installer_command "$manifest" "$tool")" || return
  dotfiles_installer_begin "$tool" "$command_name" "$@" || return
  if [ "$DOTFILES_INSTALLER_HANDLED" -eq 1 ]; then
    [ "$DOTFILES_INSTALLER_CHECK_ONLY" -eq 1 ] && return 0
    dotfiles_installer_run_manifest_post_install_hooks "$manifest" "$tool" on_apply
    return
  fi

  type="$(dotfiles_installer_manifest_installer_field "$manifest" "$tool" type)" || {
    dotfiles_installer_log "$tool installer metadata is missing type"
    return 2
  }
  ensure="$(dotfiles_installer_manifest_installer_field "$manifest" "$tool" ensure 2>/dev/null)" || ensure=auto
  rc=0

  case "$type" in
    github_release_archive)
      repo="$(dotfiles_installer_manifest_installer_field "$manifest" "$tool" repo)" || {
        dotfiles_installer_log "$tool installer metadata is missing repo"
        return 2
      }
      binary="$(dotfiles_installer_manifest_installer_field "$manifest" "$tool" binary 2>/dev/null)" || binary="$command_name"
      set --
      while IFS= read -r match_arg; do
        [ -n "$match_arg" ] || continue
        set -- "$@" "$match_arg"
      done <<EOF
$(dotfiles_installer_manifest_installer_match_args "$manifest" "$tool")
EOF
      dotfiles_installer_release_archive_binary "$repo" "$binary" "$@" || rc=$?
      ;;
    github_release_executable)
      repo="$(dotfiles_installer_manifest_installer_field "$manifest" "$tool" repo)" || {
        dotfiles_installer_log "$tool installer metadata is missing repo"
        return 2
      }
      binary="$(dotfiles_installer_manifest_installer_field "$manifest" "$tool" binary 2>/dev/null)" || binary="$command_name"
      set --
      while IFS= read -r match_arg; do
        [ -n "$match_arg" ] || continue
        set -- "$@" "$match_arg"
      done <<EOF
$(dotfiles_installer_manifest_installer_match_args "$manifest" "$tool")
EOF
      dotfiles_installer_release_executable "$repo" "$binary" "$@" || rc=$?
      ;;
    shell_script)
      url="$(dotfiles_installer_manifest_installer_field "$manifest" "$tool" url)" || {
        dotfiles_installer_log "$tool installer metadata is missing url"
        return 2
      }
      shell_name="$(dotfiles_installer_manifest_installer_field "$manifest" "$tool" shell 2>/dev/null)" || shell_name=sh
      dotfiles_installer_run_manifest_shell_script "$manifest" "$tool" "$url" "$shell_name" || rc=$?
      ;;
    *)
      dotfiles_installer_log "$tool installer metadata has unsupported type: $type"
      return 2
      ;;
  esac

  if [ "$ensure" = auto ]; then
    case "$type" in
      shell_script) ensure=true ;;
      *) ensure=false ;;
    esac
  fi

  if [ "$rc" -eq 0 ] && [ "$ensure" != false ]; then
    dotfiles_installer_ensure_managed_command "$command_name" || rc=$?
  fi

  if [ "$rc" -eq 0 ]; then
    dotfiles_installer_run_manifest_post_install_hooks "$manifest" "$tool" on_install || rc=$?
  fi

  return "$rc"
}

dotfiles_installer_register_manifest_installers() {
  local manifest tool method type command_name function_name function_suffix update_name

  manifest="$1"
  [ -r "$manifest" ] || return 0

  for tool in $(dotfiles_installer_manifest_tool_names "$manifest"); do
    method="$(dotfiles_installer_dependency_method "$manifest" "$tool")" || continue

    case "$method" in
      cargo|go|npm|uv)
        function_suffix="$(dotfiles_installer_function_suffix "$tool")"
        [ -n "$function_suffix" ] || continue
        update_name="update_$function_suffix"
        eval "$update_name() { dotfiles_installer_update_manifest_tool '$tool' \"\$@\"; }"
        continue
        ;;
      installer) ;;
      *) continue ;;
    esac

    case "$tool" in
      *[!A-Za-z0-9_]*|'')
        dotfiles_installer_log "metadata-backed installer has invalid function name: $tool"
        continue
        ;;
    esac

    type="$(dotfiles_installer_manifest_installer_field "$manifest" "$tool" type 2>/dev/null)" || type=
    [ -n "$type" ] || continue

    dotfiles_installer_registered "$tool" && continue

    command_name="$(dotfiles_installer_manifest_installer_command "$manifest" "$tool")" || continue
    function_name="dotfiles_install_$tool"
    update_name="update_$tool"

    eval "$function_name() { dotfiles_installer_run_manifest_installer '$tool' \"\$@\"; }"
    eval "$update_name() { $function_name --force \"\$@\"; }"
    dotfiles_installer_register "$tool" "$function_name" "$command_name"
  done
}

dotfiles_installer_write_manifest_registry() {
  local manifest registry registry_dir tmp tool method type command_name function_name function_suffix update_name

  manifest="$1"
  registry="$2"
  [ -r "$manifest" ] || return 1

  registry_dir="${registry%/*}"
  mkdir -p "$registry_dir" || return
  tmp="$registry.tmp.$$"

  (
    umask 077
    {
      printf '%s\n' '# Generated from install-tools.yaml; do not edit.'
      for tool in $(dotfiles_installer_manifest_tool_names "$manifest"); do
        method="$(dotfiles_installer_dependency_method "$manifest" "$tool")" || continue

        case "$method" in
          cargo|go|npm|uv)
            function_suffix="$(dotfiles_installer_function_suffix "$tool")"
            [ -n "$function_suffix" ] || continue
            update_name="update_$function_suffix"
            printf '%s() { dotfiles_installer_update_manifest_tool '\''%s'\'' "$@"; }\n' "$update_name" "$tool"
            continue
            ;;
          installer) ;;
          *) continue ;;
        esac

        case "$tool" in
          *[!A-Za-z0-9_]*|'') continue ;;
        esac

        type="$(dotfiles_installer_manifest_installer_field "$manifest" "$tool" type 2>/dev/null)" || type=
        [ -n "$type" ] || continue

        command_name="$(dotfiles_installer_manifest_installer_command "$manifest" "$tool")" || continue
        function_name="dotfiles_install_$tool"
        update_name="update_$tool"

        printf '%s() { dotfiles_installer_run_manifest_installer '\''%s'\'' "$@"; }\n' "$function_name" "$tool"
        printf '%s() { %s --force "$@"; }\n' "$update_name" "$function_name"
        printf 'dotfiles_installer_register '\''%s'\'' '\''%s'\'' '\''%s'\''\n' "$tool" "$function_name" "$command_name"
      done
    } >"$tmp"
  ) || {
    rm -f "$tmp"
    return 1
  }

  mv -f "$tmp" "$registry"
}
