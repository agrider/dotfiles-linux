# Configure login-shell defaults such as editor, pager, locale, and login-only tool environment. Keep interactive widgets and prompt setup in `.zshrc` init files.
export EDITOR="${EDITOR:-nvim}"
export VISUAL="${VISUAL:-$EDITOR}"
export PAGER="${PAGER:-bat}"
export LANG="${LANG:-en_US.UTF-8}"
export BAT_PAGER="${BAT_PAGER:-less -RF}"
export LESS="${LESS:--g -i -M -R -S -w -X -z-4}"

if [[ -z "${LESSOPEN:-}" ]]; then
  typeset lesspipe_path=
  for lesspipe_path in /usr/bin/lesspipe /usr/local/bin/lesspipe /opt/homebrew/bin/lesspipe /home/linuxbrew/.linuxbrew/bin/lesspipe /usr/bin/lesspipe.sh /usr/local/bin/lesspipe.sh; do
    [[ -x "$lesspipe_path" ]] && break
    lesspipe_path=
  done
  if [[ -z "$lesspipe_path" ]]; then
    lesspipe_path="$(whence -p lesspipe 2>/dev/null || whence -p lesspipe.sh 2>/dev/null)"
  fi
  if [[ -n "$lesspipe_path" ]]; then
    export LESSOPEN="| $lesspipe_path %s"
  fi
  unset lesspipe_path
fi
