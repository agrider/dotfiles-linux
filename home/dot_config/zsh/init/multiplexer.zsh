# Keep the future SSH multiplexer auto-attach policy isolated here. Leave it disabled until the tmux vs zellij decision is made.
# SSH multiplexer roughout, disabled until tmux vs zellij is chosen.
# if [[ -n "${SSH_CONNECTION:-}" && -z "${TMUX:-}" && -z "${ZELLIJ:-}" ]]; then
#   if (( $+commands[zellij] )); then
#     exec zellij attach --create main
#   elif (( $+commands[tmux] )); then
#     exec tmux new-session -A -s main
#   fi
# fi
