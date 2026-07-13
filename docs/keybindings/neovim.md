# Neovim Keybindings

Source state:

- Managed config: `home/dot_config/nvim`
- Framework: AstroNvim v6 through `lua/lazy_setup.lua`
- Local plugin config: `lua/plugins/snacks.lua`
- AstroNvim mapping docs: <https://docs.astronvim.com/mappings>
- Neovim core command index: <https://neovim.io/doc/user/index.html>
- Snacks picker docs: <https://github.com/folke/snacks.nvim/blob/main/docs/picker.md>
- Snacks explorer docs:
  <https://github.com/folke/snacks.nvim/blob/main/docs/explorer.md>

Core Neovim defaults are owned by Neovim itself and are indexed in `:help
index`. This file inventories the complete managed AstroNvim/Snacks layer that
this repo enables on top of those defaults.

## Managed Repo Bindings

```lua
mapleader = " "
maplocalleader = ","
```

The local Snacks config currently enables:

```lua
bigfile = true
dashboard = true
explorer = true
input = true
lazygit = true
notifier = true
scroll = true
```

## AstroNvim General Mappings

| Key | Action |
| --- | --- |
| `Space` | leader |
| `,` | local leader |
| `Ctrl-Up` / `Ctrl-Down` / `Ctrl-Left` / `Ctrl-Right` | resize split up/down/left/right |
| `Ctrl-k` / `Ctrl-j` / `Ctrl-h` / `Ctrl-l` | move to window up/down/left/right |
| `Ctrl-s` | force write |
| `Ctrl-q` | force quit |
| `Leader n` | new file |
| `Leader R` | rename current file |
| `Leader c` | close buffer |
| `]t` / `[t` | next/previous real Vim tab |
| `\` | horizontal split |
| `|` | vertical split |

## AstroNvim Buffer Mappings

| Key | Action |
| --- | --- |
| `]b` / `[b` | next/previous buffer |
| `>b` / `<b` | move buffer right/left |
| `Leader bb` | buffer picker |
| `Leader bc` | close all buffers except current |
| `Leader bC` | close all buffers |
| `Leader bd` | delete buffer through picker |
| `Leader bl` | close buffers to left |
| `Leader bp` | previous buffer |
| `Leader br` | close buffers to right |
| `Leader bse` | sort buffers by extension |
| `Leader bsi` | sort buffers by buffer number |
| `Leader bsm` | sort buffers by last modification |
| `Leader bsp` | sort buffers by full path |
| `Leader bsr` | sort buffers by relative path |
| `Leader b\` | open picked buffer in horizontal split |
| `Leader b|` | open picked buffer in vertical split |

## AstroNvim Editing And Lists

| Key | Action |
| --- | --- |
| `Leader /` | toggle line comment |
| `gco` / `gcO` | insert comment below/above |
| `Leader xq` | open quickfix list |
| `]q` / `[q` | next/previous quickfix entry |
| `]Q` / `[Q` | last/first quickfix entry |
| `Leader xl` | open location list |
| `]l` / `[l` | next/previous location-list entry |
| `]L` / `[L` | last/first location-list entry |
| `jj` / `jk` | escape insert mode |

## AstroNvim Completion

| Key | Action |
| --- | --- |
| `Ctrl-Space` | open completion menu |
| `Enter` | select completion |
| `Tab` / `Shift-Tab` | next/previous snippet location and completion item |
| `Down`, `Ctrl-n`, `Ctrl-j` | next completion |
| `Up`, `Ctrl-p`, `Ctrl-k` | previous completion |
| `Ctrl-e` | cancel completion |
| `Ctrl-u` / `Ctrl-d` | scroll completion docs up/down |

## AstroNvim Navigation And Dashboard

| Key | Action |
| --- | --- |
| `Leader e` | toggle file tree |
| `Leader o` | focus file tree |
| `Leader h` | dashboard/home |

## AstroNvim Session Mappings

| Key | Action |
| --- | --- |
| `Leader Ss` | save session |
| `Leader Sl` | load last session |
| `Leader Sd` | delete session |
| `Leader SD` | delete directory session |
| `Leader Sf` | search sessions |
| `Leader SF` | search directory sessions |
| `Leader S.` | load current directory session |

## AstroNvim Package Management

| Key | Action |
| --- | --- |
| `Leader pa` | update Lazy and Mason |
| `Leader pi` | install plugins |
| `Leader pm` | Mason installer |
| `Leader pM` | Mason updater |
| `Leader ps` | plugin status |
| `Leader pS` | plugin sync |
| `Leader pu` | plugin update check |
| `Leader pU` | plugin update |

## AstroNvim LSP Mappings

| Key | Action |
| --- | --- |
| `Leader li` | LSP info |
| `Leader lI` | none-ls info |
| `K` | hover document |
| `Leader lf` | format document |
| `Leader lS` | symbols outline |
| `gl`, `Leader ld`, `Ctrl-w d` | line diagnostics |
| `Leader lD` | all diagnostics |
| `Leader lw` | workspace diagnostics on Neovim 0.12+ |
| `gra`, `Leader la` | code actions |
| `Leader lA` | source code actions |
| `Leader lh` | signature help |
| `grn`, `Leader lr` | rename |
| `Leader ls` | document symbols |
| `Leader lG` | workspace symbols |
| `]d` / `[d` | next/previous diagnostic |
| `]e` / `[e` | next/previous diagnostic error |
| `]w` / `[w` | next/previous diagnostic warning |
| `]y` / `[y` | next/previous document symbol |
| `gO` | document symbol |
| `gD` | declaration |
| `gy` | type definition |
| `gd` | definition |
| `gri` | implementation |
| `grr`, `Leader lR` | references |

## AstroNvim Debugger Mappings

| Key | Action |
| --- | --- |
| `Leader dc`, `F5` | start/continue debugger |
| `Leader dp`, `F6` | pause debugger |
| `Leader dr`, `Ctrl-F5` | restart debugger |
| `Leader ds` | run to cursor |
| `Leader dq` | close debugger session |
| `Leader dQ`, `Shift-F5` | terminate debugger |
| `Leader db`, `F9` | toggle breakpoint |
| `Leader dC`, `Shift-F9` | conditional breakpoint |
| `Leader dB` | clear breakpoints |
| `Leader do`, `F10` | step over |
| `Leader di`, `F11` | step into |
| `Leader dO`, `Shift-F11` | step out |
| `Leader dE` | evaluate expression |
| `Leader dR` | toggle REPL |
| `Leader du` | toggle debugger UI |
| `Leader dh` | debugger hover |

## AstroNvim Picker Mappings

| Key | Action |
| --- | --- |
| `Leader f Enter` | resume previous search |
| `Leader f'` | marks |
| `Leader fa` | AstroNvim config files |
| `Leader fb` | buffers |
| `Leader fc` | word at cursor |
| `Leader fC` | commands |
| `Leader ff` | find files |
| `Leader fF` | find files including hidden |
| `Leader fg` | Git tracked files |
| `Leader fh` | help tags |
| `Leader fk` | keymaps |
| `Leader fl` | lines |
| `Leader fm` | man pages |
| `Leader fn` | notifications |
| `Leader fo` | old files |
| `Leader fO` | old files in current directory |
| `Leader fp` | projects |
| `Leader fr` | registers |
| `Leader fs` | smart picker for buffers/recent/files |
| `Leader ft` | colorschemes |
| `Leader fu` | undo history |
| `Leader fw` | live grep |
| `Leader fW` | live grep including hidden |
| `Leader gb` | Git branches |
| `Leader gc` | Git commits |
| `Leader gC` | Git commits for current file |
| `Leader go` | Git browse open |
| `Leader gt` | Git status |
| `Leader gT` | Git stash |
| `Leader ls` | LSP document symbols |
| `Leader lG` | LSP workspace symbols |

## AstroNvim Terminal Mappings

| Key | Action |
| --- | --- |
| `Leader tf` | floating terminal |
| `Leader th` | horizontal terminal |
| `Leader tv` | vertical terminal |
| `Leader tl` | lazygit terminal |
| `Leader tn` | node terminal |
| `Leader tp` | Python terminal |
| `Leader tt` | bottom terminal |
| `F7`, `Ctrl-'` | toggle current terminal, terminal support dependent |

## AstroNvim UI/UX Mappings

| Key | Action |
| --- | --- |
| `Leader ua` | toggle autopairs |
| `Leader uA` | toggle automatic root detection |
| `Leader ub` | toggle background |
| `Leader uc` | toggle buffer autocompletion |
| `Leader uC` | toggle global autocompletion |
| `Leader ud` | toggle diagnostics |
| `Leader uD` | dismiss notifications |
| `Leader uf` | toggle buffer autoformatting |
| `Leader uF` | toggle global autoformatting |
| `Leader ug` | toggle signcolumn |
| `Leader u>` | toggle foldcolumn |
| `Leader uh` | toggle buffer LSP inlay hints |
| `Leader uH` | toggle global LSP inlay hints |
| `Leader ui` | toggle indent setting |
| `Leader u|` | toggle indent guides |
| `Leader ul` | toggle statusline |
| `Leader uL` | toggle CodeLens |
| `Leader un` | change line numbering |
| `Leader uN` | toggle notifications |
| `Leader up` | toggle paste mode |
| `Leader ur` | toggle reference highlighting |
| `Leader us` | toggle spellcheck |
| `Leader uS` | toggle conceal |
| `Leader ut` | toggle tabline |
| `Leader uu` | toggle URL highlighting |
| `Leader uv` | toggle diagnostic virtual text |
| `Leader uV` | toggle diagnostic virtual lines |
| `Leader uw` | toggle wrap |
| `Leader uy` | toggle buffer syntax highlighting |
| `Leader uY` | toggle buffer LSP semantic tokens |
| `Leader uz` | toggle color highlighting |
| `Leader uZ` | toggle zen mode |

## Snacks Picker Internal Controls

These controls apply while a Snacks picker is focused.

| Mode | Key | Action |
| --- | --- | --- |
| insert/normal | `Ctrl-a` | select all |
| insert/normal | `Ctrl-b` | preview scroll up |
| insert/normal | `Ctrl-d` | list scroll down |
| insert/normal | `Ctrl-f` | preview scroll down |
| insert | `Ctrl-g` | toggle live mode |
| insert/normal | `Ctrl-j`, `Ctrl-n` | list down |
| insert/normal | `Ctrl-k`, `Ctrl-p` | list up |
| insert/normal | `Ctrl-q` | send to quickfix list |
| insert/normal | `Ctrl-s` | open in split |
| insert/normal | `Ctrl-t` | open in tab |
| insert/normal | `Ctrl-u` | list scroll up |
| insert/normal | `Ctrl-v` | open in vertical split |
| insert/normal | `Ctrl-w H/J/K/L` | move picker layout left/bottom/top/right |
| insert | `Ctrl-r #` | insert alternate buffer |
| insert | `Ctrl-r %` | insert current file |
| insert | `Ctrl-r Ctrl-a` | insert cwd |
| insert | `Ctrl-r Ctrl-f` | insert file |
| insert | `Ctrl-r Ctrl-l` | insert line |
| insert | `Ctrl-r Ctrl-p` | insert file path |
| insert | `Ctrl-r Ctrl-w` | insert word |
| normal | `Ctrl-g` | print path |

## Snacks Explorer Controls

These controls apply while the Snacks explorer picker is focused.

| Key | Action |
| --- | --- |
| `Enter`, `l` | open file or toggle directory |
| `h` | close directory |
| `Backspace` | go up one directory |
| `.` | focus current directory and set it as cwd |
| `H` | toggle hidden files |
| `I` | toggle gitignored files |
| `Z` | close all directories |
| `Leader /` | grep in current directory |
| `Ctrl-t` | open terminal in current directory |
| `Ctrl-c` | change tab directory to current directory |
| `P` | toggle preview |
| `]g` / `[g` | next/previous Git change |
| `]d` / `[d` | next/previous diagnostic |
| `]e` / `[e` | next/previous diagnostic error |
| `]w` / `[w` | next/previous diagnostic warning |
| `v`, `V` | visual select files |
| `y` in visual mode | yank selected file paths |

## Runtime Extraction

When a fully bootstrapped Neovim runtime is available, use this command to
capture the final resolved keymap after plugin load:

```sh
nvim --headless '+redir! > /tmp/nvim-keymaps.txt' '+silent map' '+redir END' '+qa'
```

For structured extraction, inspect `vim.api.nvim_get_keymap()` for `n`, `i`,
`v`, `x`, `s`, `o`, `t`, and `c` modes.
