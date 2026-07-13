# Load ble.sh early, but attach it in finalize.bash after prompt and widgets are ready.
# A non-TTY interactive Bash (`bash -ic ...`) has no usable line editor, and
# ble.sh probes terminal state with stty, so leave those shells plain.

if [ -t 0 ] && [ -t 1 ] && [ -n "${HOME:-}" ] && [ -r "$HOME/.local/share/blesh/ble.sh" ]; then
  [ -z "${XDG_CACHE_HOME:-}" ] || mkdir -p "$XDG_CACHE_HOME" 2>/dev/null || true
  . "$HOME/.local/share/blesh/ble.sh" --attach=none
fi
