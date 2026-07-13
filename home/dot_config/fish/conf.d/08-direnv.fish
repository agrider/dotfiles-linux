if not status is-interactive
  return
end

functions -q _dotfiles_source_generated; or return

if command -q direnv
  _dotfiles_source_generated direnv-hook direnv hook fish; or direnv hook fish | source
end
