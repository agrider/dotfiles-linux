# Detect platform details used by later Fish init fragments.

set -gx DOTFILES_PLATFORM unknown
switch (uname -s 2>/dev/null)
  case Linux
    set -gx DOTFILES_PLATFORM linux
  case Darwin
    set -gx DOTFILES_PLATFORM macos
end

set -gx DOTFILES_IS_WSL 0
if test -n "$WSL_DISTRO_NAME"; or test -n "$WSL_INTEROP"; or begin; test -r /proc/sys/kernel/osrelease; and string match -qi '*microsoft*' -- (cat /proc/sys/kernel/osrelease); end
  set -gx DOTFILES_IS_WSL 1
end

if test "$DOTFILES_IS_WSL" = 1; and command -q wslview
  if not set -q BROWSER; or test -z "$BROWSER"
    set -gx BROWSER wslview
  end

  function win-open
    if test (count $argv) -gt 0
      wslview $argv >/dev/null 2>&1
    else
      wslview . >/dev/null 2>&1
    end
  end
end
