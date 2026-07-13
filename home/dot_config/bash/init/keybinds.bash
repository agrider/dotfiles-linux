# Centralized interactive Bash keybindings.

_dotfiles_apply_keybinds() {
  bind 'set completion-ignore-case on' 2>/dev/null || true
  bind 'set show-all-if-ambiguous on' 2>/dev/null || true
  bind 'set colored-stats on' 2>/dev/null || true
  bind 'set mark-symlinked-directories on' 2>/dev/null || true

  bind '"\e[1~": beginning-of-line' 2>/dev/null || true
  bind '"\e[4~": end-of-line' 2>/dev/null || true
  bind '"\e[H": beginning-of-line' 2>/dev/null || true
  bind '"\e[F": end-of-line' 2>/dev/null || true
  bind '"\eOH": beginning-of-line' 2>/dev/null || true
  bind '"\eOF": end-of-line' 2>/dev/null || true
  bind '"\e[3~": delete-char' 2>/dev/null || true

  if declare -F atuin-bind >/dev/null 2>&1; then
    atuin-bind -m emacs '\C-r' atuin-search-emacs
    atuin-bind -m vi-insert '\C-r' atuin-search-viins
    atuin-bind -m emacs '\e[A' atuin-up-search-emacs
    atuin-bind -m emacs '\eOA' atuin-up-search-emacs
    atuin-bind -m vi-insert '\e[A' atuin-up-search-viins
    atuin-bind -m vi-insert '\eOA' atuin-up-search-viins
    atuin-bind -m vi-command '\e[A' atuin-up-search-vicmd
    atuin-bind -m vi-command '\eOA' atuin-up-search-vicmd
  fi

  if declare -F ble-bind >/dev/null 2>&1; then
    ble-bind -m auto_complete -f 'C-i' 'auto_complete/insert'
    ble-bind -m auto_complete -f 'TAB' 'auto_complete/insert'

    ble-bind -m emacs -f 'down' 'complete enter_menu'
    ble-bind -m vi_imap -f 'down' 'complete enter_menu'
    ble-bind -m auto_complete -f 'down' 'auto_complete/cancel-default'

    ble-bind -m vi_nmap --cursor 2
    ble-bind -m vi_imap --cursor 5
    ble-bind -m vi_omap --cursor 4
    ble-bind -m vi_xmap --cursor 2

    if declare -F ble/util/eval-stdout >/dev/null 2>&1 && declare -F __fzf_cd__ >/dev/null 2>&1; then
      ble/widget/dotfiles/fzf-cd() {
        ble/util/eval-stdout "__fzf_cd__"
      }

      ble-bind -m emacs -f 'M-c' dotfiles/fzf-cd
      ble-bind -m vi_imap -f 'M-c' dotfiles/fzf-cd
    fi
  else
    bind '"\e[B": menu-complete' 2>/dev/null || true
    bind '"\eOB": menu-complete' 2>/dev/null || true
  fi
}

_dotfiles_apply_keybinds
