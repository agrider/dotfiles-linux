# Repository Notes

This repository is a directly usable chezmoi dotfiles repository. The Git
working tree is the repository root, and root `.chezmoiroot` selects `home/` as
the authoritative chezmoi source state.

Chezmoi source-state names such as `dot_config` and `dot_zshenv` map to target
paths such as `~/.config` and `~/.zshenv`; they are not literal target file
names.

The root bootstrap should stay intentionally small: require `HOME`,
prepend `~/.local/bin`, install chezmoi with `https://get.chezmoi.io/lb` from
`$HOME` when missing, run the first-install backup helper, then run
`chezmoi --source "$script_dir" init --apply`.

Repository support files such as `install.sh`, `README.md`, `AGENTS.md`,
`docs/`, and `tools/` belong outside `home/` so chezmoi never
interprets them as source state. Source-only files inside `home/` that should
not be installed into `$HOME` belong in `home/.chezmoiignore`.

The default login shell is enforced by
`home/run_once_after_zz-set-default-shell.sh.tmpl`, ordered after tool
installation and recorded only as first-install setup. Keep it idempotent,
query the account database instead of trusting `$SHELL`, and reuse `_lib.sh`
privilege policy rather than adding separate sudo behavior. Do not change it
back to an always-run hook that could overwrite a later user choice.

First-install target backups are owned by
`tools/backup-existing-dotfiles.sh`. `install.sh` calls it before apply, and
`home/run_once_before_00-backup-existing-dotfiles.sh.tmpl` provides the same
behavior for direct `chezmoi init --apply`. Keep the shared marker contract so
future applies do not replace the original pre-chezmoi baseline.

Local smoke-test/profile logs should be written under root `logs/`. The
directory is ignored by Git and should not contain committed artifacts.

Installer command output should be captured through `_lib.sh` helpers instead of
printed directly. Use `dotfiles_installer_run_logged_current "<method>" ...` for
upstream install scripts, source builds, package-manager operations, git
operations, and other noisy steps. Installer logs belong in the XDG state
location selected by `_lib.sh`, or in `DOTFILES_INSTALLER_LOG_DIR` when that
override is set. The wrapper rotates logs with `DOTFILES_INSTALLER_LOG_MAX`
defaulting to 5 logs per tool; do not bypass that by writing ad hoc installer
logs. The initial status line must include the active log path so a long-running
or stalled command can be inspected before it exits. For metadata-backed shell
installer scripts, use the shared retry wrapper
from `_lib.sh` instead of per-tool retry loops. Do not send installer logs to
root `logs/` unless a test script explicitly redirects them there.
Privileged installer steps default to best-effort behavior: attempt root/sudo
when needed, skip the privileged tool with a warning when privileges are
unavailable, and continue with user-local installs. Preserve the shared
`DOTFILES_INSTALL_PRIVILEGE_MODE`/`--privileged`/`~/.dotfiles-install-privileged`
contract instead of adding per-installer privilege policy.
The installer dispatcher owns a background sudo keepalive after the first
successful authentication so long source builds do not expire the timestamp.
Keep it scoped to the dispatcher subshell, use `sudo -n -v` only, and stop it
after the dispatcher returns or through its signal traps; never run the
bootstrap or chezmoi as root.
The dispatcher is POSIX shell code but is also exposed as a function in zsh;
its zsh entrypoint must use local `emulate -L sh` semantics so manifest lists
retain the same word-splitting behavior as the standalone shell scripts.
Keep `update_all_chezmoi_installed` delegating to the managed
`dotfiles-install-tools` command so updates load current installer files in a
fresh POSIX process and cannot invoke interactive lazy-loader functions.

Tool dependency intent belongs in `dot_config/dotfiles/install-tools.yaml`.
Keep `bootstrap_dependencies` limited to conservative system-package
prerequisites needed by the installer framework itself. Bootstrap dependencies
are availability checks and must not inherit update `--force`; normal graph
entries belong under `dependencies` and should use `method: system` for native package
manager installs, `method: installer` for this repo's installer functions, or a
language-tool method such as `cargo`, `go`, `npm`, or `uv` for global CLIs
installed by those ecosystems. For simple installer-managed tools, prefer
declarative `installer:` metadata in `install-tools.yaml` over creating a new
script file. Use metadata for standard GitHub release archives, GitHub release
executables, and upstream shell installer scripts and straightforward
`post_install` hooks. Use release-asset `matches` and `rejects` metadata to
handle straightforward asset selection before creating a custom installer file.
Before adding a new external dependency, check whether it is maintained,
available from current package sources, and not archived, discontinued, or
sunset. If a dependency is unsupported, warn the user and propose a maintained
alternative or managed fallback before implementing it.
Create `dot_config/functions/installers/<tool>.sh` only when the tool needs
custom platform logic, source builds, wrapper generation, post-install work that
cannot be represented as argv data, or unusual update behavior.
Metadata-backed installers get generated `dotfiles_install_<tool>` and
`update_<tool>` functions from `_lib.sh`; do not duplicate those as boilerplate
files. Cargo, Go, npm, and uv method entries also get generated `update_<tool>`
functions that delegate to `dotfiles-install-tools --force <tool>`; do not add
per-tool updater wrappers for those methods. System entries remain
dispatcher-only. Cargo method installs also copy generated completion artifacts
named `_command`, `command.bash`, or `command.fish` into user-level XDG
completion directories when upstream build output provides them. For upstream
tools that publish a separate GitHub release completion archive, prefer a
metadata-backed `post_install` hook using
`dotfiles_installer_install_github_completion_archive` over a custom wrapper.
For `post_install`, omit `run` for install/update-only hooks, use
`run: on_apply` for hooks that must rerun whenever the install/apply hook calls
the installer, and use `run: never` to keep a disabled hook documented.
Use `depends_on` for required ordering and `optional_deps` for support packages,
preview helpers, provider helpers, and companion tools that should be attempted
but must not block the parent tool. Do not reintroduce `manual_install_only`,
`system_dependencies`, `use_syspkgmgr`, or local best-effort dependency loops
inside individual installer scripts when the dependency can be represented in
the manifest.

System package manager behavior belongs in
`dot_config/dotfiles/system-packages.yaml`. Package-manager commands should be
argv templates with brace placeholders such as `{command}` and `{packages}`,
not shell strings. Package-specific repository setup should be declarative data
in that file and should use real command argv templates; do not add arbitrary
shell snippets or pseudo-operations to install repositories. Keep the package
mapping compact: use `dependency: {}` when the dependency key is both the
package name and command probe; omit `commands` on package-mapped library/header
dependencies that should be validated by package-manager state only; omit
manager package overrides when the package name is the dependency key; and use
explicit `commands` only when the command probe differs from the key or a
package-mapped entry still needs command availability checks.

If a user request or proposed solution has significant caveats, is not idiomatic,
or breaks established repository patterns, explain the tradeoffs first and
confirm the user wants that change before implementing it.

Use comments sparingly and only to clarify non-intuitive code, such as an
intentional surprise, non-idiomatic result, escape sequence, or ordering
workaround. One or two sentences explaining why the unexpected code exists and
what it does is sufficient.

Code and renderable configuration data should contain only working
configuration. Track pending work outside renderable configuration. Completed
decisions and durable usage information belong in `README.md` or, when
agent-specific, in `AGENTS.md`; do not write code that is essentially a TODO.

Default theme preference is Catppuccin Mocha with the blue accent wherever the
target tool supports a flavor/accent split or a named Mocha Blue theme. When a
tool supports separate light and dark themes, use Catppuccin Latte Blue for the
light theme and Catppuccin Mocha Blue for the dark/default theme.

DRY applies to dotfile helpers. When an existing function or script already owns
a capability, reuse or extend it instead of creating duplicate logic the user
will have to maintain later.

## Shell Data And Templates

Prefer YAML for `.chezmoidata` catalogs unless a specific use case needs another
chezmoi-supported data format.

Generated shell files should be shell-native and shell-specific, even when two
shells could share POSIX-compatible syntax. For example, zsh env templates should
emit zsh syntax such as `typeset -gx`, while Bash, Nushell, and Fish should each
get their own native files.

When adding, removing, or changing interactive keybindings from any source,
including manual keybind modules, generated tool init, zinit plugins, ble.sh
imports, shell-specific widgets, or app/plugin config, update the keybinding
inventories under `docs/keybindings/` in the same change. Also update the
interactive shell keybinding table in `README.md` when shell command-line
behavior changes. Distinguish repo-managed bindings from bindings owned by
generated third-party integrations.

For `.chezmoidata` env expression catalogs, treat `zsh` as the canonical
expression field. Other shell keys should be optional overrides used only when
the zsh expression is not valid or not idiomatic for that shell.

For `.chezmoidata` alias catalogs, prefer alias-centric data grouped by
capability, then alias name. Each alias should have a canonical `command` and
optional `zsh`, `bash`, `fish`, or `nu` overrides; set a shell key or `command`
to `false` to skip that alias for that shell. Do not use zsh global aliases for
`-h` or `--help`; they are surprising and can alter unrelated commands.

Alias templates for zsh, Bash, and Fish should single-quote generated alias
bodies with `squote` so environment variables and command substitutions expand
when the alias runs, not when the generated alias file is sourced. Commands
containing literal single quotes need an explicit shell-safe representation or
override.

Alias catalog entries can set `reminder: false` to keep the alias active while
suppressing zsh-you-should-use/Bash/Fish reminder hints for that alias. Use this
for intentional muscle-memory command replacements such as `cat -> bat`.

Chezmoi templates run with strict missing-key behavior. Use `index` for optional
map fields such as `literals`, `expressions`, and per-shell overrides; do not use
direct lookups like `$settings.literals` or `$value.bash` unless the key is
guaranteed to exist.

Manage Go template whitespace deliberately. Logic-only template lines should
generally use right-side trimming (`{{ ... -}}`) to avoid dead blank lines in
generated shell files, but avoid left-trimming (`{{- ... }}`) where it can eat a
meaningful newline and concatenate generated output. For sectioned generated
files, collect renderable lines first and emit the section header only when the
collection is non-empty; keep explicit separator newlines on the same template
action line as the header.

Use `.chezmoiexternal.yaml.tmpl` for large static upstream files that should be
kept current without manual vendoring, such as Bash completion scripts. Keep the
target path under the owning feature area, e.g. Bash completion files under
`.config/bash/completions`, not under unrelated tool config directories.
External entry keys are target paths, not chezmoi source-state encoded paths:
use `.config/bash/completions/git-completion.bash`, not
`dot_config/bash/completions/git-completion.bash`.
If an external archive uses `exact: true`, treat that target directory as
externally owned and do not add local managed files beneath it unless the
external strategy is intentionally revised. Locally customized config trees such
as AstroNvim should be tracked as normal chezmoi source instead of remaining
external archives.

Prefer generated native Nushell for static env vars. Nushell generated
environment belongs in `dot_config/nushell/env-generated.nu.tmpl`, sourced by
`env.nu`, not in `autoload/`, because Nushell user autoload files are not
available to `config.nu` during startup. Generated aliases can stay under
`dot_config/nushell/autoload` because they are user-facing commands. Nushell
foreign-shell conversion is a possible escape hatch for dynamic shell fragments,
but do not put Bash/Zsh execution in Nu startup for simple constants.

## Zsh

Zsh uses root `.zshenv` to set XDG defaults and
`ZDOTDIR=$XDG_CONFIG_HOME/zsh` when `HOME` is available. Main zsh runcom files
live under `home/dot_config/zsh`, and zsh init fragments live in
the encoded target path `dot_config/zsh/init`.

The zsh runcom files should use `ZDOTDIR`, `XDG_CONFIG_HOME`, `XDG_CACHE_HOME`,
`XDG_DATA_HOME`, and `XDG_STATE_HOME` directly after `.zshenv` has established
them. Do not reintroduce a separate `DOTFILES_ZSH_DIR` variable unless there is
a concrete need.

Current zsh decisions:

- Align with XDG where tools support it.
- Use zinit as the core plugin manager/framework layer.
- Keep first-run zinit bootstrap logic so a newly applied shell can bring up the
  core interactive framework.
- Keep zinit itself represented in the installer framework for normal install
  and update operations.
- Do not use Prezto modules in the baseline configuration.
- Use `zsh-autocomplete` as the primary completion UI.
- Let `zsh-autocomplete` normally initialize zsh completion, but verify that
  `compdef` exists before sourcing generated completion consumers such as the
  global argcomplete activator. Fall back to `compinit` only when it does not.
- For zsh integrations, prefer zinit-managed plugins/snippets when zinit can
  manage the capability cleanly. Use managed external files for zsh only when a
  tool is not a good fit for zinit or must be shared as static source state.
- Use `zsh-autosuggestions` for inline history suggestions. Tab is intentionally
  rebound to a local wrapper that accepts the inline suggestion when present and
  otherwise falls through to zsh-autocomplete's completion insertion path.
- Use `zsh-you-should-use` after aliases load so it can remind about existing
  aliases. Load it with zinit `wait` because it is advisory and can miss the
  first command without harming the first prompt experience.
- Add `zsh-users/zsh-completions` and selected tool completion repos through
  zinit-managed completion paths before completion initialization.
- Cache command-generated completions and generated init fragments under
  `$XDG_CACHE_HOME/zsh`.
- Gate zsh ZLE/widget-heavy integrations with `DOTFILES_ZSH_HAS_TTY`. Forced
  non-TTY interactive shells used by smoke tests should still get environment,
  PATH, zoxide, generated completions, and safe basics, but they should not load
  zsh-autocomplete, autosuggestions, syntax highlighting, fzf/Atuin/navi
  widgets, forgit, or managed keybindings.
- Let Atuin own history TUI capabilities, including Up-arrow and Ctrl-R; let fzf
  fill non-history fuzzy-selection gaps.
- Keep native zsh history filtering in `history.zsh`, not generic
  `.config/functions` files.
- Let `zsh-autocomplete` own the Down-arrow completion menu entry path.
- Keep managed zsh keybindings centralized in `keybinds.zsh`. That file defines
  `_dotfiles_apply_keybinds`, applies bindings immediately, registers a `precmd`
  safety net, and is the target for delayed zinit `atload` keybinding repair.
- Keep delayed zinit load behavior centralized in `zinit-helpers.zsh`. Use
  `_dotfiles_zinit_delayed_light` for delayed plugin loads so standard delay
  behavior and delayed-load repair hooks are never forgotten.
- Use Starship as the complete prompt.
- Explicitly select Zsh's Emacs command-line keymap before completion plugins
  initialize; do not let `EDITOR` or `VISUAL=nvim` implicitly enable Vi mode.
- Lazy-load heavy tools where safe, especially nvm.
- Source `wfxr/forgit` through zinit with delayed loading.
- Load syntax highlighting through zinit late in startup.
- When adding zsh plugins, choose the load stage by behavior:
  - `completion.zsh` for completion definitions, completion repositories, or
    plugins that must run before completion initialization.
  - `zinit-helpers.zsh` for shared zinit wrappers and delayed-load policy.
  - `history.zsh` for native zsh history hooks and filtering.
  - `tools.zsh` for command-generated integrations that should be cached through
    `_dotfiles_source_generated`.
  - `plugins.zsh` for interactive plugins that need aliases, functions, or
    widgets to already exist.
  - `keybinds.zsh` for managed keybindings and keybinding repair logic.
  - `prompt.zsh` for prompt integrations only.
  - `finalize.zsh` for syntax highlighting and other final integrations.
- When adding zsh plugins, recommend delayed zinit loading (`wait`/`lucid`) for
  advisory, optional, or command-specific behavior that does not need to affect
  the first prompt. Keep plugins immediate when they define the first-prompt
  editing, completion, history, navigation, or prompt experience.
- When adding a delayed zinit plugin, use `_dotfiles_zinit_delayed_light`
  instead of calling `zinit ice ... wait...` directly unless there is a concrete
  reason not to. This keeps future delayed plugins from silently overriding the
  managed keybinding contract or bypassing future delayed-load hooks.
- Do not auto-update tools during normal shell startup. First-run existence
  checks for required shell dependencies are acceptable when they avoid startup
  failure.
- tmux is the selected multiplexer. zellij remains configured as an available
  tool, but auto-attach behavior stays disabled unless explicitly chosen later.
  Keep the tmux prefix at the default `C-b`. TPM itself is managed as a chezmoi
  external under `$XDG_DATA_HOME/tmux/plugins/tpm`; let TPM manage only the
  declared tmux plugins. Use `sesh` for tmux session selection instead of
  tmux-sessionx, tmux-fzf, or status-heavy CPU/battery/weather plugins.
- Bash, Nushell, and Fish are first-class shells. Bash mirrors the zsh modular
  style where Bash semantics allow it.
- Bash startup uses `dot_profile` for POSIX-compatible login environment,
  `dot_bash_profile` as the Bash login bridge, and `dot_bashrc` for interactive
  startup. Do not put interactive tools such as Atuin widgets, fzf widgets,
  Starship, or ble.sh in `.profile`.
- Bash has no safe universal equivalent to zsh's `.zshenv`. Do not set
  `BASH_ENV` globally for this repo; treat Bash scripts as clean process
  environments unless their caller passes environment explicitly.
- Bash interactive modules live under `dot_config/bash/init` and should stay in
  the order wired by `dot_bashrc`: `platform`, `env`, `gpg-agent`, `options`,
  `history`, `line-editor`, `cache`, `completion`, `user-modules`, `tools`,
  `keybinds`, `prompt`, `multiplexer`, then `finalize`.
- Keep native Bash history policy in `history.bash`, including `ignorespace`
  and sensitive-command filtering. Do not put Bash history policy in
  `options.bash`.
- ble.sh is the Bash line-editor layer. Load
  `~/.local/share/blesh/ble.sh` early with `--attach=none`, let ble.sh autoload
  its managed config from `dot_config/blesh/init.sh`, and attach it only in
  `finalize.bash` after prompt and widgets are configured.
- Guard Bash TTY-dependent line editor and widget integrations in non-TTY
  interactive shells such as `bash -ic ...` smoke checks. Keep PATH and zoxide
  available there, but avoid loading ble.sh, fzf, Atuin, navi, and forgit when
  stdin/stdout are not terminals.
- When ble.sh is active, fzf Bash keybindings/completion should come from
  ble.sh's delayed `ble-import` integration in `dot_config/blesh/init.sh`, not
  from `fzf --bash`.
- Bash alias reminders are generated from `.chezmoidata/shell-aliases.yaml` in
  `aliases-generated.bash.tmpl` and registered through ble.sh `PREEXEC`.
  Prefer ble.sh hooks for Bash pre-command behavior; do not add generic
  DEBUG-trap preexec emulation unless explicitly needed.
- For Bash command-generated completions and tool init snippets, use the cache
  helpers in `cache.bash` instead of startup-time process substitution where
  practical.
- Carapace is a deferred candidate completion provider. Do not add it to the
  first Bash cleanup path unless native Bash completions leave meaningful gaps.
- `direnv` is the shared project dotenv/envrc loader. Keep its hooks late in
  startup, after prompt-affecting integrations where each shell's structure
  allows it, and do not manage project-local `.envrc` files in this repo.
- Fish startup uses native `conf.d` files. Keep `00-00-xdg.fish` before
  `00-01-platform.fish`, generated env/aliases, then `02-gpg-agent.fish`,
  `02-options.fish`, `03-cache.fish`, `04-completion.fish`, `05-tools.fish`,
  `06-keybinds.fish`, `07-prompt.fish`, and late hook files such as
  `08-direnv.fish`. Use `_dotfiles_source_generated` from `03-cache.fish` for
  command-generated Fish completions and tool init snippets. Fish
  `05-tools.fish` also owns Fish forgit sourcing and the lazy nvm wrapper around
  the managed `nvm.sh` install. Fish alias reminders are generated from the
  alias catalog in `01-aliases-generated.fish.tmpl` and registered with
  `fish_postexec` so the reminder is printed after command output.
- Atuin is initialized from `atuin init fish`; do not retain the upstream
  installer fragment that sources `~/.atuin/bin/env.fish`. The empty managed
  `atuin.env.fish` source entry is an intentional chezmoi tombstone, and the
  Atuin installer cleanup prevents upgrades from recreating the legacy path.
- Nushell startup uses `env.nu` for early environment and `config.nu` as an
  ordered loader. Keep `config.nu` sourcing `init/platform.nu`,
  `init/gpg-agent.nu`, `init/options.nu`, `init/theme.nu`, `init/cache.nu`,
  `init/completion.nu`, `init/tools.nu`, `init/keybinds.nu`, `init/prompt.nu`,
  and `init/finalize.nu` in that order. Use the cache helpers in
  `init/cache.nu` for command-generated Nu code. Because Nushell `source` and
  `use` are parse-time keywords, generated Nu integrations should be sourced
  only when a cached file already exists; generation during startup prepares the
  next shell. Keep first-run availability in the install/apply lifecycle by
  running `warm-nushell-cache.sh` after installers complete. When adding any
  `_dotfiles_cache_command_output` call to a Nushell startup module, decide
  whether it needs first-real-shell availability; if yes, add the same generator
  command to `dot_config/nushell/warm-cache.nu`. Do not solve Nu parse-time
  issues with local wrappers for tools like zoxide. Use login-mode Nu
  invocations for startup profiling and smoke validation because `env.nu`
  supplies the managed early environment.
- Shared gpg-agent behavior uses generated `GNUPGHOME=$XDG_CONFIG_HOME/gnupg`,
  managed config in `dot_config/private_gnupg/gpg-agent.conf`, and shell-native
  gpg-agent init fragments. Keep `GPG_TTY`, guarded `SSH_AUTH_SOCK`,
  `gpgconf --launch gpg-agent`, and `gpg-connect-agent updatestartuptty /bye` in
  those fragments rather than generated env templates. On WSL, do not replace
  the native or forwarded OpenSSH agent with gpg-agent; clear an inherited
  `SSH_AUTH_SOCK` only when it points at the gpg-agent SSH socket.
- Application home overrides belong in the shared shell environment catalog and
  must use only vendor-documented variables. Claude, Codex, Docker, npm cache,
  and password-store use their official overrides to keep mutable state under
  XDG paths. Antigravity CLI replaces Gemini CLI and must keep its documented
  `~/.gemini/antigravity-cli` location until Google provides an official
  override.
  Within those homes, manage only reviewed portable configuration. Keep auth,
  credentials, sessions, caches, databases, generated indexes, installed
  packages, machine-local contexts, and password-store data out of chezmoi.
  Claude and Antigravity `settings.json` files and Codex `config.toml` use the
  source-only mutable-config symlink pattern.
- Shared clipboard detection and provider dispatch are owned by
  `dot_local/libexec/scripts/executable_dotfiles-clipboard.sh`, installed as
  `~/.local/libexec/scripts/dotfiles-clipboard.sh`. Keep
  `dot_local/bin/executable_dotfiles-clipboard` as the public PATH entrypoint
  wrapper. Shells, fzf, Neovim, and future consumers should use
  `dotfiles-clipboard` instead of duplicating `pbcopy`, Wayland, X11, WSL, or
  Windows provider detection. Do not add GUI clipboard packages to the baseline
  install; model them as optional profile dependencies when install profiles
  exist.
- Neovim is managed as the default editor through `.chezmoidata/shell-env.yaml`
  and installed from upstream release tarballs into `~/.local/share/nvim-app`
  with a launcher in `~/.local/bin/nvim`. AstroNvim is tracked as managed
  source under `dot_config/nvim`; keep `lazy-lock.json` managed once a real
  plugin sync has generated it, and document durable migration requirements in
  `README.md` when this config layout changes. Keep Neovim binary
  installation prerequisites as required dependencies and Neovim health/support
  dependencies as optional `nvim` entries in `install-tools.yaml`. Provider host
  executables installed under runtime-manager paths should be linked into
  `~/.local/bin` so Neovim can find them without eager-loading shell runtimes.
  AstroNvim headless bootstrap should use `Lazy! restore` with
  `MasonToolsInstallSync` so managed plugin revisions remain pinned; do not use
  `Lazy! sync`, which updates the lockfile, or a bare `quitall` warmup when
  Mason packages may still be installing. Keep bootstrap guarded by its XDG
  state fingerprint, and keep the install hook fingerprinting managed Neovim
  config so unchanged applies do not launch Neovim.
- The nvm installer should keep a default LTS Node available and link `node`,
  `npm`, `npx`, and `corepack` into `~/.local/bin` for tools launched outside
  shell lazy loaders, especially Neovim/Mason. Keep shell startup lazy for the
  `nvm` function itself.
- Rust is managed through `rustup`, not system Rust/Cargo packages. Keep
  `RUSTUP_HOME` and `CARGO_HOME` under `$XDG_DATA_HOME`, install stable
  components such as `rustfmt`, `clippy`, `rust-src`, and `rust-analyzer`
  through rustup, and link Rust proxy commands into `~/.local/bin` for tools
  launched outside interactive shell startup.
- Go is managed through official upstream release tarballs, not distro Go
  packages. Keep `GOROOT` under `$XDG_DATA_HOME/go`, keep `GOPATH` separate
  under `$XDG_DATA_HOME/go-workspace`, verify release checksums, and link `go`
  and `gofmt` into `~/.local/bin`.
- Update helpers should be shell functions under `.config/functions`, not a mix
  of update aliases and scripts.
- All normal files under `.config/functions` are sourced during zsh startup so
  helper and updater functions are available immediately; those files should
  define functions/hooks without running updater work at source time.
- Managed executable utility script implementations belong under
  `dot_local/libexec/scripts`, installed to `~/.local/libexec/scripts`, and
  should keep source extensions such as `.sh`. Keep only stable extensionless
  user-facing command wrappers under `dot_local/bin`, installed to
  `~/.local/bin`. Do not put general executable utilities back under
  `dot_config/scripts`; `.config/functions` remains for sourced shell function
  libraries and installer modules.

The user may use Ubuntu Linux, WSL, and potentially macOS. Prefer one repo with
small platform-specific files over separate repositories unless platform
differences become large.
