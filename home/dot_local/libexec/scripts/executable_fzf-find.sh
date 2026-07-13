#!/bin/sh
set -u

program="${DOTFILES_FZF_FIND_PROGRAM:-${0##*/}}"

usage() {
  cat <<EOF
Usage: $program [SOURCE] [ACTION] [OPTIONS]

Pick files, chezmoi source files, password-store entries, emoji, or managed
system packages with fzf.

Sources:
      --files          Select regular files from the root directory. Default.
      --dirs           Select directories from the root directory.
      --all            Select files and directories from the root directory.
      --chezmoi        Select files from the chezmoi source directory.
      --pass           Select password-store entries.
      --emoji          Select emoji through emoji-fzf.
      --packages       Select managed system packages from system-packages.yaml.

Actions:
      --print          Print selected entries. Default.
      --edit           Open selected files or pass entries in the editor.
      --page           Open selected files or pass entries in the pager.
      --copy           Copy selected paths, or selected pass secrets, to clipboard.
      --install        Install selected system packages. Only valid with --packages.
      --dry-run        Show package install actions without installing. Implies --install.
      --list           Print candidates without opening fzf.

Options:
      --root DIR       Root directory for file, directory, or pass sources.
      --query TEXT     Initial fzf query.
      --multi          Allow multiple selections.
      --absolute       Print or copy absolute paths for filesystem sources.
      --describe ITEM  Print preview details for ITEM. Used by fzf previews.
  -h, --help           Show this help.
EOF
}

die() {
  printf '%s\n' "$program: $*" >&2
  exit 1
}

have() {
  command -v "$1" >/dev/null 2>&1
}

default_config_home() {
  if [ -n "${XDG_CONFIG_HOME:-}" ]; then
    printf '%s\n' "$XDG_CONFIG_HOME"
  elif [ -n "${HOME:-}" ]; then
    printf '%s\n' "$HOME/.config"
  else
    return 1
  fi
}

absolute_dir() {
  [ -d "$1" ] || die "directory does not exist: $1"
  resolved_dir="$(CDPATH= cd -- "$1" && pwd -P)" || die "could not enter directory: $1"
  printf '%s\n' "$resolved_dir"
}

resolve_chezmoi_source_dir() {
  resolved_source_dir="$1"

  if [ -r "$resolved_source_dir/.chezmoiroot" ]; then
    source_state_rel=
    IFS= read -r source_state_rel < "$resolved_source_dir/.chezmoiroot" || true
    case "$source_state_rel" in
      ''|.|/*|*..*) return 1 ;;
    esac
    resolved_source_dir="$resolved_source_dir/$source_state_rel"
  fi

  [ -d "$resolved_source_dir" ] || return 1
  printf '%s\n' "$resolved_source_dir"
}

chezmoi_source_dir() {
  if [ -n "${FZF_FIND_CHEZMOI_SOURCE:-}" ]; then
    resolve_chezmoi_source_dir "$FZF_FIND_CHEZMOI_SOURCE"
    return $?
  fi

  if have chezmoi; then
    source_dir="$(chezmoi source-path 2>/dev/null)" && [ -n "$source_dir" ] && {
      printf '%s\n' "$source_dir"
      return
    }
  fi

  if [ -n "${HOME:-}" ]; then
    for source_dir in "$HOME/.local/share/chezmoi" "$HOME/.config/chezmoi"; do
      resolved_source_dir="$(resolve_chezmoi_source_dir "$source_dir" 2>/dev/null)" && {
        printf '%s\n' "$resolved_source_dir"
        return
      }
    done
  fi

  return 1
}

emoji_custom_aliases() {
  if [ -n "${EMOJI_FZF_CUSTOM_ALIASES:-}" ]; then
    printf '%s\n' "$EMOJI_FZF_CUSTOM_ALIASES"
  elif [ -n "${XDG_CONFIG_HOME:-}" ]; then
    printf '%s\n' "$XDG_CONFIG_HOME/emoji-fzf/custom-emoji-aliases.json"
  elif [ -n "${HOME:-}" ]; then
    printf '%s\n' "$HOME/.config/emoji-fzf/custom-emoji-aliases.json"
  else
    return 1
  fi
}

emoji_fzf() {
  custom_aliases="$(emoji_custom_aliases 2>/dev/null || true)"
  if [ -n "$custom_aliases" ] && [ -r "$custom_aliases" ]; then
    emoji-fzf --custom-aliases "$custom_aliases" "$@"
  else
    emoji-fzf "$@"
  fi
}

emoji_from_selection() {
  printf '%s\n' "$1" | awk '{ print $1 }' | emoji_fzf get
}

system_packages_file() {
  if [ -n "${DOTFILES_FZF_FIND_SYSTEM_PACKAGES_FILE:-}" ]; then
    printf '%s\n' "$DOTFILES_FZF_FIND_SYSTEM_PACKAGES_FILE"
  elif [ -n "${DOTFILES_INSTALLER_SYSTEM_PACKAGES_FILE:-}" ]; then
    printf '%s\n' "$DOTFILES_INSTALLER_SYSTEM_PACKAGES_FILE"
  elif [ -n "${DOTFILES_INSTALL_SYSTEM_PACKAGES_FILE:-}" ]; then
    printf '%s\n' "$DOTFILES_INSTALL_SYSTEM_PACKAGES_FILE"
  elif [ -n "${XDG_CONFIG_HOME:-}" ]; then
    printf '%s\n' "$XDG_CONFIG_HOME/dotfiles/system-packages.yaml"
  elif [ -n "${HOME:-}" ]; then
    printf '%s\n' "$HOME/.config/dotfiles/system-packages.yaml"
  else
    return 1
  fi
}

installer_lib_file() {
  if [ -n "${DOTFILES_FZF_FIND_INSTALLER_LIB:-}" ]; then
    printf '%s\n' "$DOTFILES_FZF_FIND_INSTALLER_LIB"
  elif [ -n "${XDG_CONFIG_HOME:-}" ]; then
    printf '%s\n' "$XDG_CONFIG_HOME/functions/installers/_lib.sh"
  elif [ -n "${HOME:-}" ]; then
    printf '%s\n' "$HOME/.config/functions/installers/_lib.sh"
  else
    return 1
  fi
}

load_installer_lib() {
  package_file="$(system_packages_file)" || die "could not determine system-packages.yaml path"
  [ -r "$package_file" ] || die "system package metadata is not readable: $package_file"

  installer_lib="$(installer_lib_file)" || die "could not determine installer library path"
  [ -r "$installer_lib" ] || die "installer library is not readable: $installer_lib"

  # shellcheck source=/dev/null
  . "$installer_lib"
  dotfiles_installer_export_managed_environment
  DOTFILES_INSTALLER_SYSTEM_PACKAGES_FILE="$package_file"
  export DOTFILES_INSTALLER_SYSTEM_PACKAGES_FILE
  dotfiles_installer_configure_privilege_mode "${DOTFILES_INSTALL_PRIVILEGE_MODE:-}" >/dev/null || return
}

package_candidates() {
  package_file="$(system_packages_file)" || die "could not determine system-packages.yaml path"
  [ -r "$package_file" ] || die "system package metadata is not readable: $package_file"

  awk '
    /^packages:[[:space:]]*$/ { in_packages = 1; next }
    in_packages && /^[^[:space:]]/ { exit }
    in_packages && /^  [A-Za-z0-9_.+@\/-]+:/ {
      name = $0
      sub(/^  /, "", name)
      sub(/:.*/, "", name)
      print name
    }
  ' "$package_file"
}

package_describe() {
  dependency="$1"
  load_installer_lib || return

  printf 'dependency: %s\n' "$dependency"
  dotfiles_installer_system_dependency_status "$dependency" 2>/dev/null || true

  if manager_info="$(dotfiles_installer_system_package_manager_info "$package_file" 2>/dev/null)"; then
    set -- $manager_info
    manager="$1"
    manager_command="$2"
    packages="$(dotfiles_installer_system_package_names "$package_file" "$dependency" "$manager" 2>/dev/null || true)"
    commands="$(dotfiles_installer_system_dependency_commands "$package_file" "$dependency" 2>/dev/null || true)"
    printf 'manager: %s (%s)\n' "$manager" "$manager_command"
    [ -z "$packages" ] || printf 'packages: %s\n' "$packages"
    [ -z "$commands" ] || printf 'commands: %s\n' "$commands"
  else
    printf '%s\n' 'manager: none detected'
  fi
}

package_install_selection() {
  dependency="$1"
  load_installer_lib || return

  if [ "$dry_run" -eq 1 ]; then
    dotfiles_installer_run_system_dependency "$dependency" --dry-run
  else
    dotfiles_installer_run_system_dependency "$dependency"
  fi
}

style_path() {
  [ -n "${DOTFILES_FZF_FIND_STYLE:-}" ] && {
    printf '%s\n' "$DOTFILES_FZF_FIND_STYLE"
    return
  }

  config_home="$(default_config_home 2>/dev/null)" || return 1
  case "$source_mode" in
    emoji)
      if [ -n "${DOTFILES_EMOJI_FZF_STYLE:-}" ]; then
        printf '%s\n' "$DOTFILES_EMOJI_FZF_STYLE"
      else
        printf '%s\n' "$config_home/fzf/fzf-style-emoji"
      fi
      ;;
    dirs)
      printf '%s\n' "$config_home/fzf/fzf-style-full-dirseza"
      ;;
    pass|packages)
      return 1
      ;;
    *)
      printf '%s\n' "$config_home/fzf/fzf-style-full-filesbat-dirseza"
      ;;
  esac
}

find_files() {
  if have fd; then
    fd --type f --hidden --exclude .git --exclude node_modules --color=never
  elif have fdfind; then
    fdfind --type f --hidden --exclude .git --exclude node_modules --color=never
  else
    find . -path './.git' -prune -o -path './node_modules' -prune -o -type f -print |
      sed 's#^\./##'
  fi
}

find_dirs() {
  if have fd; then
    fd --type d --hidden --exclude .git --exclude node_modules --color=never
  elif have fdfind; then
    fdfind --type d --hidden --exclude .git --exclude node_modules --color=never
  else
    find . -path './.git' -prune -o -path './node_modules' -prune -o -type d ! -path . -print |
      sed 's#^\./##'
  fi
}

find_all() {
  if have fd; then
    fd --type f --type d --hidden --exclude .git --exclude node_modules --color=never
  elif have fdfind; then
    fdfind --type f --type d --hidden --exclude .git --exclude node_modules --color=never
  else
    find . -path './.git' -prune -o -path './node_modules' -prune -o \( -type f -o \( -type d ! -path . \) \) -print |
      sed 's#^\./##'
  fi
}

find_pass_entries() {
  (CDPATH= cd -- "$root" && find . -type f -name '*.gpg' -print) |
    sed 's#^\./##; s#\.gpg$##' |
    sort
}

candidates() {
  case "$source_mode" in
    files|chezmoi)
      (CDPATH= cd -- "$root" && find_files)
      ;;
    dirs)
      (CDPATH= cd -- "$root" && find_dirs)
      ;;
    all)
      (CDPATH= cd -- "$root" && find_all)
      ;;
    pass)
      find_pass_entries
      ;;
    emoji)
      emoji_fzf preview
      ;;
    packages)
      package_candidates
      ;;
  esac
}

choose() {
  if ! have fzf; then
    die "fzf is not installed"
  fi

  current_style="$(style_path 2>/dev/null || true)"
  if [ -n "$current_style" ] && [ -r "$current_style" ]; then
    style_opts="$(cat "$current_style")"
    export FZF_DEFAULT_OPTS="${FZF_DEFAULT_OPTS:+$FZF_DEFAULT_OPTS }$style_opts"
  fi

  case "$source_mode" in
    pass) prompt="pass> " ;;
    chezmoi) prompt="chezmoi> " ;;
    dirs) prompt="dirs> " ;;
    all) prompt="all> " ;;
    emoji) prompt="emoji> " ;;
    packages) prompt="packages> " ;;
    *) prompt="files> " ;;
  esac

  set -- --prompt "$prompt"
  [ "$multi" -eq 1 ] && set -- "$@" --multi
  [ -n "$query" ] && set -- "$@" --query "$query"
  case "$source_mode" in
    emoji)
      set -- "$@" --preview "$program --emoji --describe {1}"
      ;;
    packages)
      set -- "$@" --preview "$program --packages --describe {}"
      ;;
  esac

  if [ -n "${FZF_POPUP_OPTS:-}" ]; then
    # FZF_POPUP_OPTS is intentionally a small argv fragment like:
    # --tmux 80%,border-native
    # shellcheck disable=SC2086
    fzf $FZF_POPUP_OPTS "$@"
  else
    fzf "$@"
  fi
}

path_for_selection() {
  case "$1" in
    /*) printf '%s\n' "$1" ;;
    *) printf '%s/%s\n' "$root" "$1" ;;
  esac
}

print_selection() {
  case "$source_mode" in
    pass)
      printf '%s\n' "$1"
      ;;
    emoji)
      emoji_from_selection "$1"
      ;;
    *)
      if [ "$absolute" -eq 1 ]; then
        path_for_selection "$1"
      else
        printf '%s\n' "$1"
      fi
      ;;
  esac
}

copy_text() {
  if ! have dotfiles-clipboard || ! dotfiles-clipboard has-copy >/dev/null 2>&1; then
    die "no clipboard copy provider is available"
  fi

  dotfiles-clipboard copy
}

run_editor() {
  editor="${EDITOR:-vi}"
  # EDITOR may intentionally contain a small argv fragment such as "nvim -p".
  # shellcheck disable=SC2086
  $editor "$@"
}

run_pager() {
  pager="${PAGER:-less}"
  # PAGER may intentionally contain a small argv fragment such as "less -RF".
  # shellcheck disable=SC2086
  $pager "$@"
}

apply_action() {
  case "$action" in
    print)
      while IFS= read -r selection; do
        [ -n "$selection" ] || continue
        print_selection "$selection"
      done
      ;;
    copy)
      case "$source_mode" in
        pass)
          while IFS= read -r selection; do
            [ -n "$selection" ] || continue
            pass show "$selection" | sed -n '1p'
          done | copy_text
          ;;
        *)
          while IFS= read -r selection; do
            [ -n "$selection" ] || continue
            print_selection "$selection"
          done | copy_text
          ;;
      esac
      ;;
    edit)
      if [ "$source_mode" = pass ]; then
        while IFS= read -r selection; do
          [ -n "$selection" ] || continue
          pass edit "$selection"
        done
      else
        while IFS= read -r selection; do
          [ -n "$selection" ] || continue
          run_editor "$(path_for_selection "$selection")"
        done
      fi
      ;;
    page)
      if [ "$source_mode" = pass ]; then
        while IFS= read -r selection; do
          [ -n "$selection" ] || continue
          pass show "$selection" | run_pager
        done
      else
        while IFS= read -r selection; do
          [ -n "$selection" ] || continue
          run_pager "$(path_for_selection "$selection")"
        done
      fi
      ;;
    install)
      rc=0
      while IFS= read -r selection; do
        [ -n "$selection" ] || continue
        package_install_selection "$selection" || {
          selection_rc=$?
          [ "$rc" -ne 0 ] || rc="$selection_rc"
        }
      done
      return "$rc"
      ;;
  esac
}

source_mode=files
action=print
root=
query=
multi=0
absolute=0
list_only=0
dry_run=0
describe_value=

while [ "$#" -gt 0 ]; do
  case "$1" in
    --files)
      source_mode=files
      shift
      ;;
    --dirs)
      source_mode=dirs
      shift
      ;;
    --all)
      source_mode=all
      shift
      ;;
    --chezmoi)
      source_mode=chezmoi
      shift
      ;;
    --pass)
      source_mode=pass
      shift
      ;;
    --emoji)
      source_mode=emoji
      shift
      ;;
    --packages)
      source_mode=packages
      shift
      ;;
    --print)
      action=print
      shift
      ;;
    --edit)
      action=edit
      shift
      ;;
    --page)
      action=page
      shift
      ;;
    --copy)
      action=copy
      shift
      ;;
    --install)
      action=install
      shift
      ;;
    --dry-run)
      action=install
      dry_run=1
      shift
      ;;
    --list)
      list_only=1
      shift
      ;;
    --root)
      [ "$#" -ge 2 ] || die "--root requires a value"
      root="$2"
      shift 2
      ;;
    --query)
      [ "$#" -ge 2 ] || die "--query requires a value"
      query="$2"
      shift 2
      ;;
    --multi)
      multi=1
      shift
      ;;
    --absolute)
      absolute=1
      shift
      ;;
    --describe)
      [ "$#" -ge 2 ] || die "--describe requires a value"
      describe_value="$2"
      shift 2
      ;;
    -h|--help)
      usage
      exit
      ;;
    *)
      die "unknown option: $1"
      ;;
  esac
done

case "$source_mode" in
  emoji)
    have emoji-fzf || die "emoji-fzf is required for --emoji"
    case "$action" in
      print|copy) ;;
      *) die "--emoji only supports --print and --copy" ;;
    esac
    ;;
  packages)
    case "$action" in
      print|copy|install) ;;
      *) die "--packages only supports --print, --copy, --install, and --dry-run" ;;
    esac
    ;;
  pass)
    if [ -z "$root" ]; then
      if [ -n "${PASSWORD_STORE_DIR:-}" ]; then
        root="$PASSWORD_STORE_DIR"
      elif [ -n "${HOME:-}" ]; then
        root="$HOME/.password-store"
      else
        die "HOME or PASSWORD_STORE_DIR is required for --pass"
      fi
    fi
    root="$(absolute_dir "$root")"
    case "$action" in
      edit|page|copy)
        have pass || die "pass is required for --pass --$action"
        ;;
    esac
    ;;
  chezmoi)
    if [ -z "$root" ]; then
      root="$(chezmoi_source_dir)" || die "could not determine chezmoi source directory"
    fi
    root="$(absolute_dir "$root")"
    ;;
  *)
    root="${root:-.}"
    root="$(absolute_dir "$root")"
    ;;
esac

if [ -n "$describe_value" ]; then
  case "$source_mode" in
    emoji)
      emoji_fzf get --name "$describe_value"
      ;;
    packages)
      package_describe "$describe_value"
      ;;
    *)
      die "--describe is only supported with --emoji or --packages"
      ;;
  esac
  exit
fi

if [ "$list_only" -eq 1 ]; then
  candidates
  exit
fi

selection="$(candidates | choose)" || exit $?
[ -n "$selection" ] || exit 130

printf '%s\n' "$selection" | apply_action
