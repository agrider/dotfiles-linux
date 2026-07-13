#!/bin/sh

dotfiles_clipboard_has() {
  command -v "$1" >/dev/null 2>&1
}

dotfiles_clipboard_has_wayland() {
  [ -n "${WAYLAND_DISPLAY:-}" ] || [ -n "${SWAYSOCK:-}" ]
}

dotfiles_clipboard_has_x11() {
  [ -n "${DISPLAY:-}" ]
}

dotfiles_clipboard_is_wsl() {
  [ -n "${WSL_DISTRO_NAME:-}${WSL_INTEROP:-}" ] && return 0
  [ -r /proc/sys/kernel/osrelease ] || return 1
  IFS= read -r osrelease </proc/sys/kernel/osrelease || return 1
  case "$osrelease" in
    *[Mm][Ii][Cc][Rr][Oo][Ss][Oo][Ff][Tt]*) return 0 ;;
    *) return 1 ;;
  esac
}

dotfiles_clipboard_detect() {
  [ "${DOTFILES_CLIPBOARD_DETECTED:-0}" = 1 ] && return 0
  DOTFILES_CLIPBOARD_DETECTED=1
  DOTFILES_CLIPBOARD_COPY_PROVIDER=
  DOTFILES_CLIPBOARD_PASTE_PROVIDER=

  if dotfiles_clipboard_is_wsl; then
    if dotfiles_clipboard_has win32yank.exe; then
      DOTFILES_CLIPBOARD_COPY_PROVIDER=win32yank.exe
      DOTFILES_CLIPBOARD_PASTE_PROVIDER=win32yank.exe
      return 0
    fi
    dotfiles_clipboard_has clip.exe && DOTFILES_CLIPBOARD_COPY_PROVIDER=clip.exe
    dotfiles_clipboard_has powershell.exe && DOTFILES_CLIPBOARD_PASTE_PROVIDER=powershell.exe
    return 0
  fi

  dotfiles_clipboard_has pbcopy && DOTFILES_CLIPBOARD_COPY_PROVIDER=pbcopy
  dotfiles_clipboard_has pbpaste && DOTFILES_CLIPBOARD_PASTE_PROVIDER=pbpaste
  if [ -n "$DOTFILES_CLIPBOARD_COPY_PROVIDER$DOTFILES_CLIPBOARD_PASTE_PROVIDER" ]; then
    return 0
  fi

  if dotfiles_clipboard_has_wayland; then
    dotfiles_clipboard_has wl-copy && DOTFILES_CLIPBOARD_COPY_PROVIDER=wl-copy
    dotfiles_clipboard_has wl-paste && DOTFILES_CLIPBOARD_PASTE_PROVIDER=wl-paste
    if [ -n "$DOTFILES_CLIPBOARD_COPY_PROVIDER$DOTFILES_CLIPBOARD_PASTE_PROVIDER" ]; then
      return 0
    fi
  fi

  if dotfiles_clipboard_has win32yank.exe; then
    DOTFILES_CLIPBOARD_COPY_PROVIDER=win32yank.exe
    DOTFILES_CLIPBOARD_PASTE_PROVIDER=win32yank.exe
    return 0
  fi

  if dotfiles_clipboard_has_x11; then
    if dotfiles_clipboard_has xclip; then
      DOTFILES_CLIPBOARD_COPY_PROVIDER=xclip
      DOTFILES_CLIPBOARD_PASTE_PROVIDER=xclip
    elif dotfiles_clipboard_has xsel; then
      DOTFILES_CLIPBOARD_COPY_PROVIDER=xsel
      DOTFILES_CLIPBOARD_PASTE_PROVIDER=xsel
    fi
  fi
}

dotfiles_clipboard_copy_provider() {
  dotfiles_clipboard_detect
  [ -n "$DOTFILES_CLIPBOARD_COPY_PROVIDER" ] || return 1
  printf '%s\n' "$DOTFILES_CLIPBOARD_COPY_PROVIDER"
}

dotfiles_clipboard_paste_provider() {
  dotfiles_clipboard_detect
  [ -n "$DOTFILES_CLIPBOARD_PASTE_PROVIDER" ] || return 1
  printf '%s\n' "$DOTFILES_CLIPBOARD_PASTE_PROVIDER"
}

dotfiles_clipboard_provider_name() {
  dotfiles_clipboard_detect
  copy_provider="$DOTFILES_CLIPBOARD_COPY_PROVIDER"
  paste_provider="$DOTFILES_CLIPBOARD_PASTE_PROVIDER"

  case "$copy_provider:$paste_provider" in
    pbcopy:pbpaste) printf '%s\n' macos ;;
    wl-copy:wl-paste) printf '%s\n' wayland ;;
    win32yank.exe:win32yank.exe) printf '%s\n' win32yank ;;
    clip.exe:powershell.exe) printf '%s\n' windows ;;
    xclip:xclip) printf '%s\n' xclip ;;
    xsel:xsel) printf '%s\n' xsel ;;
    :) printf '%s\n' none ;;
    *) printf 'copy=%s paste=%s\n' "${copy_provider:-none}" "${paste_provider:-none}" ;;
  esac
}

dotfiles_clipboard_capabilities() {
  dotfiles_clipboard_detect
  [ -n "$DOTFILES_CLIPBOARD_COPY_PROVIDER" ] && has_copy=1 || has_copy=0
  [ -n "$DOTFILES_CLIPBOARD_PASTE_PROVIDER" ] && has_paste=1 || has_paste=0
  printf 'copy=%s\npaste=%s\nprovider=%s\n' \
    "$has_copy" "$has_paste" "$(dotfiles_clipboard_provider_name)"
}

dotfiles_clipboard_copy_stream() {
  provider="$(dotfiles_clipboard_copy_provider)" || {
    printf '%s\n' "dotfiles-clipboard: no copy provider found" >&2
    return 1
  }

  case "$provider" in
    pbcopy)
      pbcopy
      ;;
    wl-copy)
      wl-copy
      ;;
    win32yank.exe)
      win32yank.exe -i --crlf
      ;;
    clip.exe)
      clip.exe
      ;;
    xclip)
      xclip -selection clipboard -in
      ;;
    xsel)
      xsel --clipboard --input
      ;;
    *)
      printf '%s\n' "dotfiles-clipboard: unsupported copy provider: $provider" >&2
      return 1
      ;;
  esac
}

dotfiles_clipboard_copy() {
  if [ "$#" -gt 0 ]; then
    printf '%s' "$*" | dotfiles_clipboard_copy_stream
  else
    dotfiles_clipboard_copy_stream
  fi
}

dotfiles_clipboard_paste() {
  provider="$(dotfiles_clipboard_paste_provider)" || {
    printf '%s\n' "dotfiles-clipboard: no paste provider found" >&2
    return 1
  }

  case "$provider" in
    pbpaste)
      pbpaste
      ;;
    wl-paste)
      wl-paste
      ;;
    win32yank.exe)
      win32yank.exe -o --lf
      ;;
    powershell.exe)
      powershell.exe -NoProfile -NonInteractive -Command '[Console]::OutputEncoding = [Text.UTF8Encoding]::UTF8; Get-Clipboard -Raw'
      ;;
    xclip)
      xclip -selection clipboard -out
      ;;
    xsel)
      xsel --clipboard --output
      ;;
    *)
      printf '%s\n' "dotfiles-clipboard: unsupported paste provider: $provider" >&2
      return 1
      ;;
  esac
}

dotfiles_clipboard_status() {
  copy_provider="$(dotfiles_clipboard_copy_provider 2>/dev/null || true)"
  paste_provider="$(dotfiles_clipboard_paste_provider 2>/dev/null || true)"
  printf 'provider: %s\n' "$(dotfiles_clipboard_provider_name)"
  printf 'copy: %s\n' "${copy_provider:-none}"
  printf 'paste: %s\n' "${paste_provider:-none}"
}

case "${1:-}" in
  copy)
    shift
    dotfiles_clipboard_copy "$@"
    ;;
  paste)
    shift
    dotfiles_clipboard_paste "$@"
    ;;
  has-copy)
    dotfiles_clipboard_copy_provider >/dev/null
    ;;
  has-paste)
    dotfiles_clipboard_paste_provider >/dev/null
    ;;
  provider)
    dotfiles_clipboard_provider_name
    ;;
  capabilities)
    dotfiles_clipboard_capabilities
    ;;
  status)
    dotfiles_clipboard_status
    ;;
  *)
    printf '%s\n' 'usage: dotfiles-clipboard copy [TEXT...]|paste|has-copy|has-paste|provider|capabilities|status' >&2
    exit 2
    ;;
esac
