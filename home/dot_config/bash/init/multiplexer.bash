# Keep the future SSH multiplexer auto-attach policy isolated here. Leave it disabled until the tmux vs zellij decision is made.
# if [ -n "${SSH_CONNECTION:-}" ] && [ -z "${TMUX:-}" ] && [ -z "${ZELLIJ:-}" ]; then
#   if command -v zellij >/dev/null 2>&1; then
#     exec zellij attach --create main
#   elif command -v tmux >/dev/null 2>&1; then
#     exec tmux new-session -A -s main
#   fi
# fi
