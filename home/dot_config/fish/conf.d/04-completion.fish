if not status is-interactive
  return
end

functions -q _dotfiles_cache_completion; or return

command -q starship; and _dotfiles_cache_completion starship starship completions fish
command -q atuin; and _dotfiles_cache_completion atuin atuin gen-completions --shell fish
command -q chezmoi; and _dotfiles_cache_completion chezmoi chezmoi completion fish
command -q bat; and _dotfiles_cache_completion bat bat --completion fish
command -q fd; and _dotfiles_cache_completion fd fd --gen-completions fish
command -q rg; and _dotfiles_cache_completion rg rg --generate complete-fish
command -q rustup; and _dotfiles_cache_completion rustup rustup completions fish
command -q rustup; and _dotfiles_cache_completion cargo rustup completions fish cargo
command -q rclone; and _dotfiles_cache_completion rclone rclone completion fish
command -q runme; and _dotfiles_cache_completion runme runme completion fish
command -q glow; and _dotfiles_cache_completion glow glow completion fish
command -q yq; and _dotfiles_cache_completion yq yq shell-completion fish
command -q sesh; and _dotfiles_cache_completion sesh sesh completion fish
command -q gh; and _dotfiles_cache_completion gh gh completion -s fish
command -q herdr; and _dotfiles_cache_completion herdr herdr completion fish
command -q k9s; and _dotfiles_cache_completion k9s k9s completion fish
command -q zellij; and _dotfiles_cache_completion zellij zellij setup --generate-completion fish
command -q lazygit; and _dotfiles_cache_completion lazygit lazygit completion fish
command -q lazydocker; and _dotfiles_cache_completion lazydocker lazydocker completion fish
command -q pnpm; and _dotfiles_cache_completion pnpm pnpm completion fish
command -q uv; and _dotfiles_cache_completion uv uv generate-shell-completion fish
command -q uvx; and _dotfiles_cache_completion uvx uvx --generate-shell-completion fish
