typeset -gU path fpath

typeset -a dotfiles_path_dirs dotfiles_existing_path_dirs
dotfiles_path_dirs=(
  "$HOME/.local/bin"
  "$HOME/bin"
  "$HOME/sbin"
  /home/linuxbrew/.linuxbrew/bin
  /home/linuxbrew/.linuxbrew/sbin
  /usr/local/bin
  /usr/local/sbin
)

dotfiles_existing_path_dirs=()
for dir in "${dotfiles_path_dirs[@]}"; do
  [[ -d "$dir" ]] && dotfiles_existing_path_dirs+=("$dir")
done
path=("${dotfiles_existing_path_dirs[@]}" $path)

typeset -a dotfiles_fpath_dirs dotfiles_existing_fpath_dirs
dotfiles_fpath_dirs=(
  /home/linuxbrew/.linuxbrew/share/zsh/site-functions
  /usr/local/share/zsh/site-functions
)

dotfiles_existing_fpath_dirs=()
for dir in "${dotfiles_fpath_dirs[@]}"; do
  [[ -d "$dir" ]] && dotfiles_existing_fpath_dirs+=("$dir")
done
fpath=("${dotfiles_existing_fpath_dirs[@]}" $fpath)
unset dir dotfiles_path_dirs dotfiles_existing_path_dirs dotfiles_fpath_dirs dotfiles_existing_fpath_dirs

if [[ -z "${BROWSER:-}" ]] && _dotfiles_has_command xdg-open; then
  export BROWSER=xdg-open
fi
