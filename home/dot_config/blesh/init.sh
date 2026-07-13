# Managed ble.sh configuration. ble.sh loads this file automatically as
# "$XDG_CONFIG_HOME/blesh/init.sh" when no ~/.blerc exists.

bleopt complete_auto_complete=1
bleopt complete_auto_delay=50
bleopt complete_auto_menu=200
bleopt complete_menu_maxlines=10
bleopt edit_bell=abell
bleopt edit_magic_expand=history:sabbrev
bleopt edit_marker=
bleopt exec_errexit_mark=
bleopt exec_elapsed_mark=
bleopt exec_exit_mark=
bleopt prompt_ps1_transient=trim
bleopt term_index_colors=auto

if command -v fzf >/dev/null 2>&1 && declare -F ble-import >/dev/null 2>&1; then
  ble-import -d integration/fzf-completion
  ble-import integration/fzf-key-bindings
fi
