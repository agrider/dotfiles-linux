# Set interactive zsh options. Managed keybindings load later after plugins and widgets are available.
# VISUAL=nvim otherwise makes zsh implicitly select Vi command-line editing.
bindkey -e

setopt NOTIFY
setopt IGNORE_EOF
setopt NO_CLOBBER
setopt MULTIOS
setopt AUTO_NAME_DIRS
setopt RM_STAR_WAIT
setopt PROMPT_SUBST
setopt NO_CASE_GLOB
setopt NUMERIC_GLOB_SORT
setopt EXTENDED_GLOB
setopt AUTO_PUSHD
setopt PUSHD_SILENT
setopt PUSHD_TO_HOME
setopt PUSHD_IGNORE_DUPS
setopt INTERACTIVE_COMMENTS
setopt AUTO_CD
setopt CDABLE_VARS
