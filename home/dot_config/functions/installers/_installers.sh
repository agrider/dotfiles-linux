_dotfiles_installers_load() {
  [ "${_DOTFILES_INSTALLERS_LOADED:-}" = 1 ] && return 0

  local functions_dir installers_dir file name manifest registry

  functions_dir="${XDG_CONFIG_HOME:-$HOME/.config}/functions"
  installers_dir="$functions_dir/installers"
  manifest="${DOTFILES_INSTALL_TOOLS_MANIFEST:-${XDG_CONFIG_HOME:-$HOME/.config}/dotfiles/install-tools.yaml}"
  registry="${DOTFILES_INSTALLER_REGISTRY:-${XDG_CACHE_HOME:-$HOME/.cache}/dotfiles/installer-registry.sh}"

  [ -r "$installers_dir/_lib.sh" ] || return 1
  . "$installers_dir/_lib.sh"

  for file in "$installers_dir"/*.sh; do
    [ -f "$file" ] || continue
    name="${file##*/}"
    case "$name" in
      _*) continue ;;
    esac
    . "$file"
  done

  if [ -r "$registry" ]; then
    . "$registry"
  else
    dotfiles_installer_register_manifest_installers "$manifest"
    dotfiles_installer_write_manifest_registry "$manifest" "$registry" || true
  fi

  _DOTFILES_INSTALLERS_LOADED=1
}

_dotfiles_installers_load

_dotfiles_installers_refresh_registry() {
  local manifest registry

  manifest="${1:-${DOTFILES_INSTALL_TOOLS_MANIFEST:-${XDG_CONFIG_HOME:-$HOME/.config}/dotfiles/install-tools.yaml}}"
  registry="${DOTFILES_INSTALLER_REGISTRY:-${XDG_CACHE_HOME:-$HOME/.cache}/dotfiles/installer-registry.sh}"
  dotfiles_installer_write_manifest_registry "$manifest" "$registry" || return
  . "$registry"
}

_dotfiles_install_tools_report() {
  local program hard_failures ignorable_failures

  program="$1"
  hard_failures="$2"
  ignorable_failures="$3"

  if [ -n "$hard_failures$ignorable_failures" ]; then
    printf '%s\n' "$program: install completed with issues:" >&2
    [ -z "$hard_failures" ] || printf '%s\n' "$hard_failures" >&2
    [ -z "$ignorable_failures" ] || printf '%s\n' "$ignorable_failures" >&2
  else
    printf '%s\n' "$program: install completed successfully" >&2
  fi
}

_dotfiles_install_tools_main_impl() {
  local program manifest system_packages_file check_only list_only all_tools dry_run force bin_dir privilege_mode requested_tools tool usage
  local dep failed_tools failures completed_tools skip_tool tool_rc optional_dep optional_tools optional_tool optional_seen optional_rc
  local auto_selected bootstrap_dep bootstrap_rc privilege_skipped_tools ignorable_failures

  program="${DOTFILES_INSTALL_TOOLS_PROGRAM:-${0##*/}}"
  manifest="${DOTFILES_INSTALL_TOOLS_MANIFEST:-${XDG_CONFIG_HOME:-$HOME/.config}/dotfiles/install-tools.yaml}"
  system_packages_file="${DOTFILES_INSTALL_SYSTEM_PACKAGES_FILE:-${manifest%/*}/system-packages.yaml}"
  check_only=0
  list_only=0
  all_tools=0
  dry_run=0
  force=0
  bin_dir=
  privilege_mode=
  requested_tools=
  auto_selected=0
  privilege_skipped_tools=
  failures=
  ignorable_failures=

  usage="Usage: $program [options] [tool...]

Install or update registered CLI tools.

Options:
  --all              Install every declared tool and dependency graph node.
  --manifest FILE    Read install config from FILE. Defaults to ~/.config/dotfiles/install-tools.yaml.
  --system-packages FILE
                     Read system package mappings from FILE. Defaults to system-packages.yaml next to the manifest.
  --default          Install every declared tool and dependency graph node.
  --check            Print install status and exit.
  --list             List declared tools and dependency graph nodes and exit.
  --bin-dir DIR      Install binaries into DIR. Defaults to DOTFILES_INSTALL_BIN_DIR or ~/.local/bin.
  --dry-run          Print intended actions without downloading or installing.
  --force            Reinstall even when a command already exists.
  --privileged MODE  Set privileged install behavior: best-effort, require, or never.
  -h, --help         Show this help."

  while [ "$#" -gt 0 ]; do
    case "$1" in
      --all)
        all_tools=1
        shift
        ;;
      --manifest)
        [ "$#" -ge 2 ] || {
          printf '%s\n' "$program: $1 requires a value" >&2
          return 1
        }
        manifest="$2"
        system_packages_file="${DOTFILES_INSTALL_SYSTEM_PACKAGES_FILE:-${manifest%/*}/system-packages.yaml}"
        shift 2
        ;;
      --system-packages)
        [ "$#" -ge 2 ] || {
          printf '%s\n' "$program: $1 requires a value" >&2
          return 1
        }
        system_packages_file="$2"
        shift 2
        ;;
      --default)
        shift
        ;;
      --check)
        check_only=1
        shift
        ;;
      --list)
        list_only=1
        shift
        ;;
      --bin-dir)
        [ "$#" -ge 2 ] || {
          printf '%s\n' "$program: $1 requires a value" >&2
          return 1
        }
        bin_dir="$2"
        shift 2
        ;;
      --dry-run)
        dry_run=1
        shift
        ;;
      --force)
        force=1
        shift
        ;;
      --privileged)
        [ "$#" -ge 2 ] || {
          printf '%s\n' "$program: $1 requires a value" >&2
          return 1
        }
        privilege_mode="$2"
        shift 2
        ;;
      -h|--help)
        printf '%s\n' "$usage"
        return 0
        ;;
      --)
        shift
        break
        ;;
      -*)
        printf '%s\n' "$program: unknown option: $1" >&2
        return 1
        ;;
      *)
        requested_tools="${requested_tools:+$requested_tools }$1"
        shift
        ;;
    esac
  done

  while [ "$#" -gt 0 ]; do
    requested_tools="${requested_tools:+$requested_tools }$1"
    shift
  done

  if [ "$list_only" -eq 1 ]; then
    dotfiles_installer_manifest_tool_names "$manifest"
    return 0
  fi

  DOTFILES_INSTALLER_SYSTEM_PACKAGES_FILE="$system_packages_file"
  DOTFILES_INSTALLER_CURRENT_MANIFEST="$manifest"
  export DOTFILES_INSTALLER_SYSTEM_PACKAGES_FILE
  export DOTFILES_INSTALLER_CURRENT_MANIFEST

  dotfiles_installer_export_managed_environment
  dotfiles_installer_configure_privilege_mode "$privilege_mode" || return

  dotfiles_installer_register_manifest_installers "$manifest"

  if [ "$all_tools" -eq 1 ]; then
    requested_tools="$(dotfiles_installer_default_tools "$manifest")" || return
    auto_selected=1
  elif [ -z "$requested_tools" ]; then
    requested_tools="$(dotfiles_installer_default_tools "$manifest")" || return
    auto_selected=1
  fi

  [ -n "$requested_tools" ] || {
    printf '%s\n' "$program: no tools selected" >&2
    return 1
  }

  for tool in $requested_tools; do
    dotfiles_installer_supported "$manifest" "$tool" || {
      printf '%s\n' "$program: unsupported tool: $tool" >&2
      return 1
    }
  done

  set --
  [ "$check_only" -eq 1 ] && set -- "$@" --check
  [ "$dry_run" -eq 1 ] && set -- "$@" --dry-run
  [ -n "$bin_dir" ] && set -- "$@" --bin-dir "$bin_dir"

  # Bootstrap dependencies only need to be available; update --force applies to
  # the selected tool graph, not the installer framework's prerequisites.
  for bootstrap_dep in $(dotfiles_installer_bootstrap_dependencies "$manifest"); do
    if dotfiles_installer_run_system_dependency "$bootstrap_dep" "$@"; then
      bootstrap_rc=0
    else
      bootstrap_rc=$?
    fi
    if [ "$bootstrap_rc" -ne 0 ]; then
      if [ "$bootstrap_rc" -eq 126 ] && dotfiles_installer_privilege_skips_unavailable; then
        dotfiles_installer_log "bootstrap dependency skipped because privileges are unavailable: $bootstrap_dep"
        ignorable_failures="${ignorable_failures}${ignorable_failures:+
}  ignorable: $bootstrap_dep (bootstrap dependency needs privileges)"
        continue
      fi
      dotfiles_installer_log "bootstrap dependency failed: $bootstrap_dep (exit $bootstrap_rc)"
      failures="${failures}${failures:+
}  hard: $bootstrap_dep (bootstrap dependency exit $bootstrap_rc)"
      _dotfiles_install_tools_report "$program" "$failures" "$ignorable_failures"
      return "$bootstrap_rc"
    fi
  done

  requested_tools="$(dotfiles_installer_expand_dependencies "$manifest" $requested_tools)" || return

  [ -n "$requested_tools" ] || {
    printf '%s\n' "$program: no tools selected" >&2
    return 1
  }

  failed_tools=
  failures=
  completed_tools=
  optional_seen=

  for tool in $requested_tools; do
    case " $completed_tools " in
      *" $tool "*) continue ;;
    esac

    skip_tool=0
    for dep in $(dotfiles_installer_dependencies_for "$manifest" "$tool"); do
      case " $failed_tools " in
        *" $dep "*)
          failed_tools="${failed_tools:+$failed_tools }$tool"
          case " $privilege_skipped_tools " in
            *" $dep "*)
              dotfiles_installer_log "$tool skipped because dependency needs privileges: $dep"
              privilege_skipped_tools="${privilege_skipped_tools:+$privilege_skipped_tools }$tool"
              ignorable_failures="${ignorable_failures}${ignorable_failures:+
}  ignorable: $tool (dependency needs privileges: $dep)"
              ;;
            *)
              dotfiles_installer_log "$tool skipped because dependency failed: $dep"
              if [ "$auto_selected" -eq 1 ] &&
                dotfiles_installer_optional_only_dependency "$manifest" "$tool"; then
                dotfiles_installer_log "$tool is optional-only; continuing after dependency failure"
                ignorable_failures="${ignorable_failures}${ignorable_failures:+
}  ignorable: $tool (optional-only dependency failed: $dep)"
              else
                failures="${failures}${failures:+
}  hard: $tool (skipped; dependency failed: $dep)"
              fi
              ;;
          esac
          skip_tool=1
          break
          ;;
      esac
    done
    [ "$skip_tool" -eq 1 ] && continue

    set --
    [ "$check_only" -eq 1 ] && set -- "$@" --check
    [ "$dry_run" -eq 1 ] && set -- "$@" --dry-run
    [ "$force" -eq 1 ] && set -- "$@" --force
    [ -n "$bin_dir" ] && set -- "$@" --bin-dir "$bin_dir"

    for optional_dep in $(dotfiles_installer_optional_dependencies_for "$manifest" "$tool"); do
      optional_tools="$(dotfiles_installer_expand_dependencies "$manifest" "$optional_dep")" || {
        dotfiles_installer_log "$tool optional dependency could not be resolved: $optional_dep; continuing"
        ignorable_failures="${ignorable_failures}${ignorable_failures:+
}  ignorable: $optional_dep (optional dependency for $tool could not be resolved)"
        continue
      }

      for optional_tool in $optional_tools; do
        [ "$optional_tool" = "$tool" ] && continue

        case " $optional_seen " in
          *" $optional_tool "*) continue ;;
        esac

        case " $completed_tools " in
          *" $optional_tool "*) continue ;;
        esac

        case " $failed_tools " in
          *" $optional_tool "*)
            dotfiles_installer_log "$tool optional dependency skipped because it previously failed: $optional_tool"
            continue
            ;;
        esac

        dotfiles_installer_supported "$manifest" "$optional_tool" || {
          dotfiles_installer_log "$tool optional dependency is unsupported: $optional_tool; continuing"
          ignorable_failures="${ignorable_failures}${ignorable_failures:+
}  ignorable: $optional_tool (unsupported optional dependency for $tool)"
          optional_seen="${optional_seen:+$optional_seen }$optional_tool"
          continue
        }

        if dotfiles_installer_run_selected_tool "$manifest" "$optional_tool" "$@"; then
          optional_rc=0
        else
          optional_rc=$?
        fi

        optional_seen="${optional_seen:+$optional_seen }$optional_tool"

        if [ "$optional_rc" -ne 0 ]; then
          if [ "$optional_rc" -eq 126 ] && dotfiles_installer_privilege_skips_unavailable; then
            dotfiles_installer_log "$tool optional dependency skipped because privileges are unavailable: $optional_tool"
            privilege_skipped_tools="${privilege_skipped_tools:+$privilege_skipped_tools }$optional_tool"
            ignorable_failures="${ignorable_failures}${ignorable_failures:+
}  ignorable: $optional_tool (optional dependency needs privileges for $tool)"
          else
            dotfiles_installer_log "$tool optional dependency failed: $optional_tool (exit $optional_rc); continuing"
            ignorable_failures="${ignorable_failures}${ignorable_failures:+
}  ignorable: $optional_tool (optional dependency for $tool exit $optional_rc)"
          fi
          break
        fi

        completed_tools="${completed_tools:+$completed_tools }$optional_tool"
      done
    done

    if dotfiles_installer_run_selected_tool "$manifest" "$tool" "$@"; then
      tool_rc=0
    else
      tool_rc=$?
    fi

    if [ "$tool_rc" -eq 0 ]; then
      completed_tools="${completed_tools:+$completed_tools }$tool"
    else
      failed_tools="${failed_tools:+$failed_tools }$tool"
      if [ "$tool_rc" -eq 126 ] && dotfiles_installer_privilege_skips_unavailable; then
        dotfiles_installer_log "$tool skipped because privileges are unavailable"
        privilege_skipped_tools="${privilege_skipped_tools:+$privilege_skipped_tools }$tool"
        ignorable_failures="${ignorable_failures}${ignorable_failures:+
}  ignorable: $tool (needs privileges)"
      else
        dotfiles_installer_log "$tool failed with exit $tool_rc"
        if [ "$auto_selected" -eq 1 ] &&
          dotfiles_installer_optional_only_dependency "$manifest" "$tool"; then
          dotfiles_installer_log "$tool is optional-only; continuing after failure"
          ignorable_failures="${ignorable_failures}${ignorable_failures:+
}  ignorable: $tool (optional-only exit $tool_rc)"
        else
          failures="${failures}${failures:+
}  hard: $tool (exit $tool_rc)"
        fi
      fi
    fi
  done

  [ "$check_only" -eq 1 ] || _dotfiles_install_tools_report "$program" "$failures" "$ignorable_failures"

  if [ -n "$failures" ]; then
    return 1
  fi
}

_dotfiles_install_tools_main() (
  if [ -n "${ZSH_VERSION:-}" ]; then
    emulate -L sh
  fi

  rc=0

  DOTFILES_INSTALLER_SUDO_KEEPALIVE=1
  export DOTFILES_INSTALLER_SUDO_KEEPALIVE

  trap 'dotfiles_installer_stop_sudo_keepalive; exit 129' HUP
  trap 'dotfiles_installer_stop_sudo_keepalive; exit 130' INT
  trap 'dotfiles_installer_stop_sudo_keepalive; exit 143' TERM

  _dotfiles_install_tools_main_impl "$@" || rc=$?
  dotfiles_installer_stop_sudo_keepalive
  exit "$rc"
)

update_all_chezmoi_installed() {
  if ! command -v dotfiles-install-tools >/dev/null 2>&1; then
    dotfiles_installer_log "dotfiles-install-tools is unavailable on PATH"
    return 127
  fi

  command dotfiles-install-tools --force "$@"
}
