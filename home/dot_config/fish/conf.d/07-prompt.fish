if not status is-interactive
  return
end

functions -q _dotfiles_source_generated; or return

if command -q starship
  _dotfiles_source_generated starship-init starship init fish; or starship init fish | source
end
