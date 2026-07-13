if not status is-interactive
  return
end

function _dotfiles_apply_fish_keybinds
  bind tab accept-autosuggestion or complete
  bind ctrl-i accept-autosuggestion or complete
  bind down _dotfiles_fish_complete_menu
  bind -M insert tab accept-autosuggestion or complete 2>/dev/null
  bind -M insert ctrl-i accept-autosuggestion or complete 2>/dev/null
  bind -M insert down _dotfiles_fish_complete_menu 2>/dev/null

  if functions -q _atuin_search
    bind \cr _atuin_search
    bind -M insert \cr _atuin_search 2>/dev/null
  end

  if functions -q _atuin_bind_up
    bind \e\[A _atuin_bind_up
    bind \eOA _atuin_bind_up
    bind -M insert \e\[A _atuin_bind_up 2>/dev/null
    bind -M insert \eOA _atuin_bind_up 2>/dev/null
  end
end

function _dotfiles_fish_complete_menu
  if commandline --paging-mode
    commandline -f down-line
  else
    commandline -f complete
  end
end

_dotfiles_apply_fish_keybinds
