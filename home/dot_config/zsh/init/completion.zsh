# Configure completion paths, cached generated completions, and the primary completion UI. Load completion definitions before `zsh-autocomplete`, which normally owns `compinit`.
typeset -g ZSH_COMPDUMP="${ZSH_COMPDUMP:-$XDG_CACHE_HOME/zsh/zcompdump}"
command mkdir -p -- "${ZSH_COMPDUMP:h}"
zstyle '*:compinit' arguments -d "$ZSH_COMPDUMP"
zstyle ':completion:*' matcher-list 'm:{[:lower:]-}={[:upper:]_}' '+r:|[.]=**'
zstyle ':autocomplete:*' add-semicolon no

fpath=("$DOTFILES_ZSH_COMPLETIONS_DIR" "$DOTFILES_ZSH_DATA_COMPLETIONS_DIR" $fpath)

if (( DOTFILES_ZINIT_AVAILABLE )); then
  zinit ice depth"1" as"null" blockf lucid \
    atclone'command mkdir -p "$ZINIT[COMPLETIONS_DIR]"; for file in src/_*(N); do command cp -f -- "$file" "$ZINIT[COMPLETIONS_DIR]/"; done; command touch "$ZINIT[COMPLETIONS_DIR]/.zsh-users-zsh-completions"' \
    atpull'%atclone' \
    atload'[[ -e "$ZINIT[COMPLETIONS_DIR]/.zsh-users-zsh-completions" ]] || { command mkdir -p "$ZINIT[COMPLETIONS_DIR]"; for file in src/_*(N); do command cp -f -- "$file" "$ZINIT[COMPLETIONS_DIR]/"; done; command touch "$ZINIT[COMPLETIONS_DIR]/.zsh-users-zsh-completions"; }'
  zinit light zsh-users/zsh-completions

  if _dotfiles_has_command eza; then
    zinit ice depth"1" as"null" blockf lucid \
      atclone'command mkdir -p "$ZINIT[COMPLETIONS_DIR]"; for file in completions/zsh/_*(N); do command cp -f -- "$file" "$ZINIT[COMPLETIONS_DIR]/"; done; command touch "$ZINIT[COMPLETIONS_DIR]/.eza-community-eza"' \
      atpull'%atclone' \
      atload'[[ -e "$ZINIT[COMPLETIONS_DIR]/.eza-community-eza" ]] || { command mkdir -p "$ZINIT[COMPLETIONS_DIR]"; for file in completions/zsh/_*(N); do command cp -f -- "$file" "$ZINIT[COMPLETIONS_DIR]/"; done; command touch "$ZINIT[COMPLETIONS_DIR]/.eza-community-eza"; }'
    zinit light eza-community/eza
  fi

  if _dotfiles_has_command tldr; then
    zinit ice depth"1" as"null" blockf lucid \
      atclone'command mkdir -p "$ZINIT[COMPLETIONS_DIR]"; [[ -r completion/zsh_tealdeer ]] && command cp -f -- completion/zsh_tealdeer "$ZINIT[COMPLETIONS_DIR]/_tldr"; command touch "$ZINIT[COMPLETIONS_DIR]/.tealdeer-rs-tealdeer"' \
      atpull'%atclone' \
      atload'[[ -e "$ZINIT[COMPLETIONS_DIR]/.tealdeer-rs-tealdeer" ]] || { command mkdir -p "$ZINIT[COMPLETIONS_DIR]"; [[ -r completion/zsh_tealdeer ]] && command cp -f -- completion/zsh_tealdeer "$ZINIT[COMPLETIONS_DIR]/_tldr"; command touch "$ZINIT[COMPLETIONS_DIR]/.tealdeer-rs-tealdeer"; }'
    zinit light tealdeer-rs/tealdeer
  fi
fi

_dotfiles_cache_completion starship _starship starship completions zsh
_dotfiles_cache_completion atuin _atuin atuin gen-completions --shell zsh
_dotfiles_cache_completion chezmoi _chezmoi chezmoi completion zsh
_dotfiles_cache_completion bat _bat bat --completion zsh
_dotfiles_cache_completion fd _fd fd --gen-completions zsh
_dotfiles_cache_completion rg _rg rg --generate complete-zsh
_dotfiles_cache_completion rustup _rustup rustup completions zsh
_dotfiles_cache_completion cargo _cargo rustup completions zsh cargo
_dotfiles_cache_completion rclone _rclone rclone completion zsh
_dotfiles_cache_completion runme _runme runme completion zsh
_dotfiles_cache_completion glow _glow glow completion zsh
_dotfiles_cache_completion yq _yq yq shell-completion zsh
_dotfiles_cache_completion sesh _sesh sesh completion zsh
_dotfiles_cache_completion gh _gh gh completion -s zsh
_dotfiles_cache_completion herdr _herdr herdr completion zsh
_dotfiles_cache_completion k9s _k9s k9s completion zsh
_dotfiles_cache_completion zellij _zellij zellij setup --generate-completion zsh
_dotfiles_cache_completion lazygit _lazygit lazygit completion zsh
_dotfiles_cache_completion lazydocker _lazydocker lazydocker completion zsh
_dotfiles_cache_completion pnpm _pnpm pnpm completion zsh
_dotfiles_cache_completion uv _uv uv generate-shell-completion zsh
_dotfiles_cache_completion uvx _uvx uvx --generate-shell-completion zsh

if (( DOTFILES_ZINIT_AVAILABLE && DOTFILES_ZSH_HAS_TTY )); then
  zinit ice depth"1" lucid
  if ! zinit light marlonrichert/zsh-autocomplete; then
    autoload -Uz compinit
    compinit -d "$ZSH_COMPDUMP"
  fi
else
  autoload -Uz compinit
  compinit -d "$ZSH_COMPDUMP"
fi

# A first zinit bootstrap can return before zsh-autocomplete has made compdef
# available. Initialize the completion system only when the plugin did not.
if (( ! $+functions[compdef] )); then
  autoload -Uz compinit
  compinit -d "$ZSH_COMPDUMP"
fi

_dotfiles_source_generated argcomplete-global activate-global-python-argcomplete --dest - || true
