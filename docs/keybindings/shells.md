# Shell Keybindings

Source state:

- zsh managed binds: `home/dot_config/zsh/init/keybinds.zsh`
- zsh generated/tool/plugin init:
  `home/dot_config/zsh/init/tools.zsh`,
  `home/dot_config/zsh/init/plugins.zsh`,
  `home/dot_config/zsh/init/completion.zsh`
- Bash managed binds: `home/dot_config/bash/init/keybinds.bash`
- Bash generated/tool/plugin init:
  `home/dot_config/bash/init/tools.bash`,
  `home/dot_config/blesh/init.sh`
- Fish managed binds: `home/dot_config/fish/conf.d/06-keybinds.fish`
- Fish generated/tool/plugin init:
  `home/dot_config/fish/conf.d/05-tools.fish`
- Nushell managed binds:
  `home/dot_config/nushell/init/keybinds.nu`,
  `home/dot_config/nushell/init/navi.nu`
- Nushell generated/tool init:
  `home/dot_config/nushell/init/tools.nu`

Online references used to augment generated/plugin behavior:

- fzf shell integrations: <https://github.com/junegunn/fzf>
- zsh-autocomplete keyboard shortcuts:
  <https://github.com/marlonrichert/zsh-autocomplete>
- zsh-autosuggestions widgets:
  <https://github.com/zsh-users/zsh-autosuggestions>
- jq-zsh-plugin keybindings: <https://github.com/reegnz/jq-zsh-plugin>
- ai-cmd keybinding: <https://github.com/shanemcd/ai-cmd>
- navi widget behavior: <https://github.com/denisidoro/navi>

## Managed Cross-Shell Bindings

Zsh explicitly selects its Emacs command-line keymap before plugins initialize.
This prevents the managed `VISUAL=nvim` setting from implicitly enabling Zsh Vi
mode; it does not affect editing modes inside Vim or Neovim.

| Key | zsh | Bash | Fish | Nushell | Owner |
| --- | --- | --- | --- | --- | --- |
| `Tab` / `Ctrl-I` | `_dotfiles_tab_accept_or_complete`: accept zsh-autosuggestions inline suggestion when present; otherwise fall through to zsh-autocomplete/menu completion | ble.sh active: `auto_complete/insert`; fallback: shell completion | `accept-autosuggestion or complete` | `HistoryHintComplete`, then `Complete` | Managed keybind modules |
| `Down` | `down-line-or-select` in `main`, `emacs`, `viins`; `down-history` in `menuselect` | ble.sh active: `complete enter_menu`; fallback: Readline `menu-complete` | `_dotfiles_fish_complete_menu` | open/navigate `completion_menu`, then cursor down | Managed keybind modules |
| Home escape variants `\e[1~`, `\e[H`, `\eOH` | beginning of line | beginning of line | shell default | shell default | Managed keybind modules |
| End escape variants `\e[4~`, `\e[F`, `\eOF` | end of line | end of line | shell default | shell default | Managed keybind modules |
| Delete escape variant `\e[3~` | delete char | delete char | shell default | shell default | Managed keybind modules |
| `F1` | shell default | shell default | shell default | open Nushell `help_menu` | Managed Nushell keybind module |

## Atuin Integration

Atuin is loaded by generated shell init in zsh, Bash, Fish, and Nushell when
available. The repo deliberately lets Atuin own history search.

| Key | zsh | Bash | Fish | Nushell | Owner |
| --- | --- | --- | --- | --- | --- |
| `Ctrl-R` | Atuin history search | `atuin-search-emacs` / `atuin-search-viins` | `_atuin_search` | Atuin generated Nushell init, when cached | Atuin generated init plus Bash/Fish/zsh managed repair |
| Up arrow `\e[A`, `\eOA` | Atuin up-search | `atuin-up-search-*` in emacs, vi-insert, vi-command | `_atuin_bind_up` | Atuin generated Nushell init, when cached | Atuin generated init plus Bash/Fish/zsh managed repair |

## fzf Integration

fzf's shell integration is sourced for zsh, Bash, and Fish when available. The
repo sets `FZF_CTRL_R_COMMAND` empty before sourcing, so fzf does not own
`Ctrl-R`; Atuin does. fzf documents the shell integration bindings for Bash,
zsh, Fish, and Nushell, but this repo only sources fzf for zsh/Bash/Fish.

| Key | zsh | Bash | Fish | Nushell | Owner |
| --- | --- | --- | --- | --- | --- |
| `Ctrl-T` | paste selected files/directories into command line | paste selected files/directories, through ble.sh fzf integration when ble.sh is active or `fzf --bash` fallback | paste selected files/directories | not sourced by this repo | fzf generated init |
| `Alt-C` | change directory through fzf | change directory, through ble.sh fzf integration when ble.sh is active or `fzf --bash` fallback | change directory through fzf | not sourced by this repo | fzf generated init |
| `Ctrl-R` | disabled for fzf, reserved for Atuin | disabled for fzf, reserved for Atuin | disabled for fzf, reserved for Atuin | not sourced by this repo | repo environment before fzf init |

Inside fzf's history selector, upstream also documents `Tab` for multi-select,
another `Ctrl-R` to toggle relevance/chronological sort, `Alt-R` for raw mode,
`Ctrl-/` or `Alt-/` to toggle wrapping, and Fish-only `Alt-Enter` / `Alt-T`
history actions. Those are active only when a repo shell invokes that fzf
history widget; currently it does not because Atuin owns `Ctrl-R`.

## Navi Integration

| Key | zsh | Bash | Fish | Nushell | Owner |
| --- | --- | --- | --- | --- | --- |
| `Ctrl-G` | navi shell widget | navi shell widget | navi shell widget | `navi_widget`, a managed Nushell wrapper using `navi --print` and `navi fn widget::last_command` | navi generated init; managed Nu wrapper |

tmux also has a repo-managed navi binding in [tmux.md](tmux.md).

## Zsh Plugin Bindings

| Key | Action | Owner | Source |
| --- | --- | --- | --- |
| `Alt-A` | run `ai-insert` to insert an AI-generated command | `shanemcd/ai-cmd`; configured by `AI_CMD_KEYBINDING=^[a` | generated env plus `plugins.zsh` |
| `Alt-J` | open jq query builder for the current command | `reegnz/jq-zsh-plugin` | `plugins.zsh` |
| `Ctrl-K`, `Up` inside jq query builder | move jq path query selection up | `reegnz/jq-zsh-plugin` | upstream plugin docs |
| `Ctrl-J`, `Down` inside jq query builder | move jq path query selection down | `reegnz/jq-zsh-plugin` | upstream plugin docs |
| `Tab` inside jq query builder | select jq path query | `reegnz/jq-zsh-plugin` | upstream plugin docs |
| `Ctrl-P`, `Shift-Up` inside jq query builder | scroll up | `reegnz/jq-zsh-plugin` | upstream plugin docs |
| `Ctrl-N`, `Shift-Down` inside jq query builder | scroll down | `reegnz/jq-zsh-plugin` | upstream plugin docs |
| `Ctrl-Alt-P` inside jq query builder | scroll half page up | `reegnz/jq-zsh-plugin` | upstream plugin docs |
| `Ctrl-Alt-N` inside jq query builder | scroll half page down | `reegnz/jq-zsh-plugin` | upstream plugin docs |
| `Alt-Up` inside jq query builder | scroll full page up | `reegnz/jq-zsh-plugin` | upstream plugin docs |
| `Alt-Down` inside jq query builder | scroll full page down | `reegnz/jq-zsh-plugin` | upstream plugin docs |
| `Ctrl-R` inside jq query builder | reload input | `reegnz/jq-zsh-plugin` | upstream plugin docs |
| `Ctrl-Y` inside jq query builder | yank selected path to clipboard on GNU/Linux | `reegnz/jq-zsh-plugin` | upstream plugin docs |

## zsh-autocomplete Layer

`zsh-autocomplete` owns the zsh completion UI. The repo overrides `Tab` and
`Down` after plugin load and on `precmd`, so the managed behavior in the table
above is the active user-facing contract.

Upstream default shortcuts that may still be active when not overridden:

| Key | Action |
| --- | --- |
| `Enter` / `Return` | exit menu text search or exit menu |
| `Tab` | insert first listed menu item, overridden by repo wrapper |
| `Shift-Tab` | expand current word or previous completion |
| `Down` / `Ctrl-N` / `J` | cursor down or enter completion menu, overridden for `Down` by repo wrapper |
| `Up` / `Ctrl-P` / `K` | cursor up or enter history menu, partly superseded by Atuin Up bindings |
| `Alt-Down` / `Alt-N` / `Ctrl-N` | enter completion menu or next section |
| `Alt-Up` / `Alt-P` / `Ctrl-P` | enter history menu or previous section |

## zsh-autosuggestions Layer

`zsh-autosuggestions` provides widgets rather than hard-coded keybindings. The
repo binds `Tab` to call `autosuggest-accept` when an inline suggestion is
present. Other upstream widgets are available for future binding:

| Widget | Action |
| --- | --- |
| `autosuggest-accept` | accept current suggestion |
| `autosuggest-execute` | accept and execute current suggestion |
| `autosuggest-clear` | clear current suggestion |
| `autosuggest-fetch` | fetch a suggestion |
| `autosuggest-disable` | disable suggestions |
| `autosuggest-enable` | enable suggestions |
| `autosuggest-toggle` | toggle suggestions |

## Loaded Tools With No Keybindings In This Repo

These tools or plugins are sourced by shell startup but add commands, aliases,
completion, highlighting, or hooks rather than documented keybindings here:

- `zoxide`
- `direnv`
- `forgit` in the current repo integration
- `zsh-you-should-use`
- `fast-syntax-highlighting`
- zsh completion repositories and generated completion files
