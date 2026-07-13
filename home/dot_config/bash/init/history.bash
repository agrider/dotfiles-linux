# Configure native Bash history behavior. Atuin has its own history filter.

shopt -s histappend 2>/dev/null || true
shopt -s histreedit 2>/dev/null || true
shopt -s histverify 2>/dev/null || true

HISTFILE="${HISTFILE:-${XDG_STATE_HOME:-$HOME/.local/state}/bash/history}"
HISTSIZE="${HISTSIZE:-50000}"
HISTFILESIZE="${HISTFILESIZE:-50000}"
export HISTFILE HISTSIZE HISTFILESIZE
[ -d "${HISTFILE%/*}" ] || mkdir -p "${HISTFILE%/*}"

_dotfiles_histcontrol_add() {
  case ":${HISTCONTROL:-}:" in
    *":$1:"*) ;;
    *) HISTCONTROL="${HISTCONTROL:+$HISTCONTROL:}$1" ;;
  esac
}

case ":${HISTCONTROL:-}:" in
  *:ignoreboth:*|*:ignorespace:*) ;;
  *) _dotfiles_histcontrol_add ignorespace ;;
esac

case ":${HISTCONTROL:-}:" in
  *:ignoreboth:*|*:ignoredups:*) ;;
  *) _dotfiles_histcontrol_add ignoredups ;;
esac

for pattern in \
  '*--secret*' \
  '*--password*' \
  '*--token*' \
  '*--api-key*' \
  'ble/util/eval-stdout "__fzf_cd__"' \
  'ble/util/eval-stdout "__fzf_cd__"*'
do
  HISTIGNORE="${HISTIGNORE:+$HISTIGNORE:}$pattern"
done

export HISTCONTROL HISTIGNORE
unset pattern
unset -f _dotfiles_histcontrol_add
