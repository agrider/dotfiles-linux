if not status is-interactive
  return
end

functions -q _dotfiles_source_generated; or return

if command -q fzf
  set -gx FZF_CTRL_R_COMMAND ""
  _dotfiles_source_generated fzf-init fzf --fish; or fzf --fish | source
end

if command -q atuin
  _dotfiles_source_generated atuin-init atuin init fish; or atuin init fish | source
end

if command -q zoxide
  _dotfiles_source_generated zoxide-init zoxide init fish --cmd z; or zoxide init fish --cmd z | source
end

if command -q navi
  _dotfiles_source_generated navi-widget navi widget fish; or navi widget fish | source
end

if command -q fzf; and command -q git; and test -d "$XDG_CONFIG_HOME/forgit"
  set -l forgit_root "$XDG_CONFIG_HOME/forgit"

  set -l forgit_plugin "$forgit_root/conf.d/forgit.plugin.fish"
  if test -r "$forgit_plugin"
    source "$forgit_plugin"
  end

  if set -q FORGIT_INSTALL_DIR
    set -l forgit_bin "$FORGIT_INSTALL_DIR/bin"
    contains -- "$forgit_bin" $PATH; or set -gx PATH "$forgit_bin" $PATH
  end

  set -e forgit_root forgit_plugin forgit_bin
end

if command -q cat
  function cat
    if isatty stdout; and test -n "$TERM"; and test "$TERM" != dumb; and test "$argv[1]" != --help; and test "$argv[1]" != --version; and command -q bat
      command bat --paging=never $argv
    else
      command cat $argv
    end
  end
end

function _dotfiles_grc_wrap --argument-names command_name
  set -e argv[1]

  if isatty stdout; and test -n "$TERM"; and test "$TERM" != dumb; and command -q grc
    command grc --colour=auto -es "$command_name" $argv
  else
    command "$command_name" $argv
  end
end

function _dotfiles_path_has_executable --argument-names command_name
  for dir in $PATH
    if test "$DOTFILES_IS_WSL" = 1; and string match -qr '^/mnt/[^/]+/' -- "$dir"
      continue
    end
    test -f "$dir/$command_name"; and test -x "$dir/$command_name"; and return 0
  end
  return 1
end

if _dotfiles_path_has_executable df
  function df
    _dotfiles_grc_wrap df $argv
  end
end

if _dotfiles_path_has_executable du
  function du
    _dotfiles_grc_wrap du $argv
  end
end

if _dotfiles_path_has_executable journalctl
  function journalctl
    _dotfiles_grc_wrap journalctl $argv
  end
end

if _dotfiles_path_has_executable make
  function make
    _dotfiles_grc_wrap make $argv
  end
end

if _dotfiles_path_has_executable netstat
  function netstat
    _dotfiles_grc_wrap netstat $argv
  end
end

if _dotfiles_path_has_executable ping
  function ping
    _dotfiles_grc_wrap ping $argv
  end
end

if _dotfiles_path_has_executable ps
  function ps
    _dotfiles_grc_wrap ps $argv
  end
end

if _dotfiles_path_has_executable ss
  function ss
    _dotfiles_grc_wrap ss $argv
  end
end

if _dotfiles_path_has_executable traceroute
  function traceroute
    _dotfiles_grc_wrap traceroute $argv
  end
end

functions -e _dotfiles_path_has_executable

function update_uv_tools
  if not command -q uv
    printf '%s\n' "update_uv_tools: uv is not installed" >&2
    return 127
  end

  uv tool upgrade --all $argv
end

if test -s "$NVM_DIR/nvm.sh"; and command -q bash
  function _dotfiles_nvm_env_file
    set -l env_file (command mktemp 2>/dev/null)
    if test -z "$env_file"
      set env_file "$XDG_CACHE_HOME/fish/nvm-env.$fish_pid"
    end
    printf '%s\n' "$env_file"
  end

  function _dotfiles_nvm_apply_env --argument-names env_file
    test -r "$env_file"; or return 1

    while read -l line
      set -l key (string replace -r '=.*$' '' -- "$line")
      set -l value (string replace -r '^[^=]*=' '' -- "$line")

      switch "$key"
        case PATH
          test -n "$value"; and set -gx PATH (string split : -- "$value")
        case NVM_BIN NVM_INC NODE_PATH
          if test -n "$value"
            set -gx $key "$value"
          else
            set -e $key
          end
      end
    end < "$env_file"
  end

  function _dotfiles_nvm_load_default
    set -l env_file (_dotfiles_nvm_env_file)

    command bash -c '
      env_file=$1
      [ -s "$NVM_DIR/nvm.sh" ] || exit 1
      . "$NVM_DIR/nvm.sh" || exit 1
      nvm use --silent default >/dev/null 2>&1 || nvm use --silent node >/dev/null 2>&1 || true
      {
        printf "PATH=%s\n" "$PATH"
        printf "NVM_BIN=%s\n" "${NVM_BIN:-}"
        printf "NVM_INC=%s\n" "${NVM_INC:-}"
        printf "NODE_PATH=%s\n" "${NODE_PATH:-}"
      } > "$env_file"
    ' bash "$env_file"
    set -l rc $status

    if test $rc -eq 0
      _dotfiles_nvm_apply_env "$env_file"
      functions -e node npm npx corepack yarn pnpm 2>/dev/null
    end

    rm -f -- "$env_file"
    return $rc
  end

  function nvm
    set -l env_file (_dotfiles_nvm_env_file)

    command bash -c '
      env_file=$1
      shift
      [ -s "$NVM_DIR/nvm.sh" ] || exit 1
      . "$NVM_DIR/nvm.sh" || exit 1
      nvm "$@"
      rc=$?
      {
        printf "PATH=%s\n" "$PATH"
        printf "NVM_BIN=%s\n" "${NVM_BIN:-}"
        printf "NVM_INC=%s\n" "${NVM_INC:-}"
        printf "NODE_PATH=%s\n" "${NODE_PATH:-}"
      } > "$env_file"
      exit "$rc"
    ' bash "$env_file" $argv
    set -l rc $status

    _dotfiles_nvm_apply_env "$env_file"
    rm -f -- "$env_file"
    return $rc
  end

  function _dotfiles_nvm_command --argument-names command_name
    _dotfiles_nvm_load_default; or return
    command "$command_name" $argv[2..-1]
  end

  function node
    _dotfiles_nvm_command node $argv
  end

  function npm
    _dotfiles_nvm_command npm $argv
  end

  function npx
    _dotfiles_nvm_command npx $argv
  end

  function corepack
    _dotfiles_nvm_command corepack $argv
  end

  function yarn
    _dotfiles_nvm_command yarn $argv
  end

  if not command -q pnpm
    function pnpm
      _dotfiles_nvm_command pnpm $argv
    end
  end
end
