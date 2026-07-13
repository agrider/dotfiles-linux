# Set interactive Bash options. Keybindings live in keybinds.bash after tools are available.

set -o notify
set -o noclobber
set -o ignoreeof

_dotfiles_shopt_set() {
  shopt -s "$1" 2>/dev/null || true
}

_dotfiles_shopt_unset() {
  shopt -u "$1" 2>/dev/null || true
}

_dotfiles_shopt_set cdable_vars
_dotfiles_shopt_set autocd
_dotfiles_shopt_set checkhash
_dotfiles_shopt_set checkjobs
_dotfiles_shopt_set checkwinsize
_dotfiles_shopt_set sourcepath
_dotfiles_shopt_set no_empty_cmd_completion
_dotfiles_shopt_set cmdhist
_dotfiles_shopt_set globstar
_dotfiles_shopt_set extglob
_dotfiles_shopt_set nocaseglob
_dotfiles_shopt_set interactive_comments
_dotfiles_shopt_set promptvars
_dotfiles_shopt_set progcomp_alias
_dotfiles_shopt_unset mailwarn
unset MAILCHECK

unset -f _dotfiles_shopt_set _dotfiles_shopt_unset
