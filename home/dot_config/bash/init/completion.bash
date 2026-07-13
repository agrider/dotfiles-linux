# Configure Bash completion providers and cached generated completions.

shopt -s progcomp 2>/dev/null || true

if [ -r /usr/share/bash-completion/bash_completion ]; then
  . /usr/share/bash-completion/bash_completion
elif [ -r /etc/bash_completion ]; then
  . /etc/bash_completion
fi

[ -r "$XDG_CONFIG_HOME/bash/completions/git-completion.bash" ] && . "$XDG_CONFIG_HOME/bash/completions/git-completion.bash"
[ -r "${BASH_COMPLETION_USER_DIR:-${XDG_DATA_HOME:-$HOME/.local/share}/bash-completion/completions}/fzf-find" ] &&
  . "${BASH_COMPLETION_USER_DIR:-${XDG_DATA_HOME:-$HOME/.local/share}/bash-completion/completions}/fzf-find"

if [ -x "$HOME/.local/bin/mc" ]; then
  complete -C "$HOME/.local/bin/mc" mc
elif mc_path="$(type -P mc 2>/dev/null)" && [ -n "$mc_path" ]; then
  complete -C "$mc_path" mc
fi
unset mc_path

_dotfiles_cache_completion starship starship completions bash
_dotfiles_cache_completion atuin atuin gen-completions --shell bash
_dotfiles_cache_completion chezmoi chezmoi completion bash
_dotfiles_cache_completion bat bat --completion bash
_dotfiles_cache_completion fd fd --gen-completions bash
_dotfiles_cache_completion rg rg --generate complete-bash
_dotfiles_cache_completion rustup rustup completions bash
_dotfiles_cache_completion cargo rustup completions bash cargo
_dotfiles_cache_completion rclone rclone completion bash
_dotfiles_cache_completion runme runme completion bash
_dotfiles_cache_completion glow glow completion bash
_dotfiles_cache_completion yq yq shell-completion bash
_dotfiles_cache_completion sesh sesh completion bash
_dotfiles_cache_completion gh gh completion -s bash
_dotfiles_cache_completion herdr herdr completion bash
_dotfiles_cache_completion k9s k9s completion bash
_dotfiles_cache_completion zellij zellij setup --generate-completion bash
_dotfiles_cache_completion lazygit lazygit completion bash
_dotfiles_cache_completion lazydocker lazydocker completion bash
_dotfiles_cache_completion pnpm pnpm completion bash
_dotfiles_cache_completion uv uv generate-shell-completion bash
_dotfiles_cache_completion uvx uvx --generate-shell-completion bash

if [ "${BASH_VERSINFO[0]:-0}" -gt 4 ] ||
  { [ "${BASH_VERSINFO[0]:-0}" -eq 4 ] && [ "${BASH_VERSINFO[1]:-0}" -ge 2 ]; }; then
  _dotfiles_source_generated argcomplete-global activate-global-python-argcomplete --dest - || true
fi
