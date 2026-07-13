typeset -gU path fpath

typeset -a dotfiles_homebrew_prefixes dotfiles_existing_path_dirs dotfiles_existing_fpath_dirs
dotfiles_homebrew_prefixes=(
  /opt/homebrew
  /usr/local
)

dotfiles_existing_path_dirs=()
dotfiles_existing_fpath_dirs=()
for prefix in "${dotfiles_homebrew_prefixes[@]}"; do
  [[ -d "$prefix/bin" ]] && dotfiles_existing_path_dirs+=("$prefix/bin")
  [[ -d "$prefix/sbin" ]] && dotfiles_existing_path_dirs+=("$prefix/sbin")
  [[ -d "$prefix/share/zsh/site-functions" ]] && dotfiles_existing_fpath_dirs+=("$prefix/share/zsh/site-functions")
done

path=("${dotfiles_existing_path_dirs[@]}" $path)
fpath=("${dotfiles_existing_fpath_dirs[@]}" $fpath)
unset prefix dotfiles_homebrew_prefixes dotfiles_existing_path_dirs dotfiles_existing_fpath_dirs

if [[ -z "${BROWSER:-}" ]] && _dotfiles_has_command open; then
  export BROWSER=open
fi
