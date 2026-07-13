# Dotfiles - Linux

Personal Linux/Unix dotfiles managed with chezmoi.

This repository is organized around a few goals:

- Keep dotfiles portable across Linux, WSL, and Unix-like systems.
- Use chezmoi source-state as the canonical representation of managed files.
- Keep shell config modular and shell-native.
- Install user-facing tools into the conventional `~/.local/bin` location where
  practical. The XDG Base Directory specification does not define an
  `XDG_BIN_HOME`.
- Keep system-level dependencies explicit and package-manager driven.
- Prefer small, focused files over broad startup scripts.

Human documentation is in this README. AI-specific operating instructions live
in `AGENTS.md`.

## Repository Layout

```text
.
+-- .chezmoiroot
+-- install.sh
+-- home/
|   +-- run_onchange_after_install-tools.sh.tmpl
|   +-- .chezmoiexternal.yaml.tmpl
|   +-- .chezmoidata/
|   |   +-- shell-aliases.yaml
|   |   +-- shell-env.yaml
|   +-- dot_config/
|   |   +-- dotfiles/
|   |   |   +-- install-tools.yaml
|   |   |   +-- system-packages.yaml
|   |   +-- functions/
|   |   |   +-- installers/
|   |   +-- zsh/
|   |   |   +-- dot_zshrc
|   |   |   +-- init/
|   |   +-- bash/
|   |   +-- fish/
|   |   +-- nushell/
|   +-- dot_local/
|   |   +-- bin/
|   |   +-- libexec/
|   |       +-- scripts/
|   +-- dot_zshenv
+-- tools/wsl/
+-- logs/
+-- AGENTS.md
+-- README.md
```

Chezmoi source-state names are encoded target paths. For example:

- `dot_config/zsh/dot_zshrc` becomes `~/.config/zsh/.zshrc`.
- `dot_zshenv` becomes `~/.zshenv`.
- `create_empty_credentials` creates a file if it does not already exist.

## Architecture

Chezmoi owns the managed dotfiles. Shared data drives generated shell-native
environment and alias files for zsh, Bash, Fish, and Nushell. Tool-specific
config lives under `home/dot_config/<tool>`.

The repository root is the Git working tree. `.chezmoiroot` points chezmoi at
`home/`, so root-level documentation, tests, and bootstrap files are not
interpreted as home-directory source state.

The repo separates concerns this way:

- `home/.chezmoidata/` stores structured catalogs used by templates.
- `home/.chezmoiexternal.yaml.tmpl` declares upstream files included into source
  state, such as static completion scripts and vendored theme files.
- `home/dot_config/<shell>/` stores shell-specific startup files.
- `home/dot_config/functions/` stores reusable shell functions.
- `home/dot_config/functions/installers/` stores installer and updater functions.
- `home/dot_config/dotfiles/` stores dotfiles-specific manifests and package maps.
- `home/dot_local/bin/` stores managed public command entrypoints installed under
  `~/.local/bin`; public command names stay extensionless.
- `home/dot_local/libexec/scripts/` stores managed utility script implementations
  installed under `~/.local/libexec/scripts`; implementation filenames keep
  source extensions such as `.sh`.
- `docs/keybindings/` stores source inventories for shell and app keybindings
  used to generate future cheat sheets and infographics.
- `tools/wsl/` stores local WSL validation helpers.
- `logs/` stores local validation logs and is ignored by Git.

## Shell Startup Model

Zsh and Bash do not have identical startup files, so the repository targets
behavioral consistency rather than a file-for-file mirror.

Zsh uses:

- `dot_zshenv` for XDG defaults, `ZDOTDIR`, and universal zsh environment.
- `dot_config/zsh/dot_zprofile` for login-shell setup.
- `dot_config/zsh/dot_zshrc` for interactive startup.
- `dot_config/zsh/init/*.zsh` for ordered interactive modules.

Bash uses:

- `dot_profile` for POSIX-compatible login environment.
- `dot_bash_profile` as the Bash login bridge that sources `.profile`, then
  `.bashrc` only for interactive login shells.
- `dot_bashrc` for interactive Bash startup.
- `dot_config/bash/init/*.bash` for ordered interactive modules.

Bash has no safe equivalent to zsh's always-loaded `.zshenv`. Do not globally
set `BASH_ENV` for this repo; it affects scripts and can create surprising
behavior. Bash scripts should be treated as clean process environments unless a
caller explicitly passes environment.

Bash interactive module order:

```text
platform.bash
env.bash
gpg-agent.bash
options.bash
history.bash
line-editor.bash
cache.bash
completion.bash
user-modules.bash
tools.bash
keybinds.bash
prompt.bash
multiplexer.bash
finalize.bash
```

`history.bash` owns native Bash history policy, including `ignorespace` and
sensitive-command filtering. `line-editor.bash` loads
`~/.local/share/blesh/ble.sh` with `--attach=none` and lets ble.sh autoload its
managed RC from `dot_config/blesh/init.sh`; `finalize.bash` attaches it after
prompt and tool widgets are configured. Command-generated Bash integrations and
completions use the cache helpers in `cache.bash` instead of process
substitution in the startup path. Generated per-command completions are placed
in bash-completion's user directory and loaded only when completion for that
command is first requested; failed generators are retried only after their
command or generator arguments change.

Bash line editing is intentionally configured to feel close to the zsh setup
where Bash and ble.sh make that practical:

- ble.sh provides inline suggestions and visible completion candidates.
- `Tab` accepts the current inline suggestion.
- `Down` enters the completion/menu flow.
- Atuin owns history-oriented bindings such as Up-arrow and Ctrl-R.
- fzf owns non-history selectors such as Ctrl-T and Alt-C.
- Starship owns the prompt; ble.sh prompt features stay minimal except for
  Bash-only transient prompt trimming.
- Visible ble.sh bells and routine `[ble: ...]` status markers are disabled.
- Generated Bash aliases register a ble.sh `PREEXEC` hook that prints
  zsh-you-should-use-style reminders when a typed command has a shorter alias.
  Set `DOTFILES_DISABLE_ALIAS_REMINDERS=1` to disable those reminders. Reminder
  messages are shell hook output written to stderr, not part of the command
  pipeline or the command's own redirections.
- Bash forgit is sourced from the managed `.chezmoiexternal` copy under
  `~/.config/forgit`; zsh keeps using zinit for forgit.

Fish uses native `conf.d` startup files. The managed order is:

```text
00-00-xdg.fish
00-01-platform.fish
00-env-generated.fish
01-aliases-generated.fish
02-gpg-agent.fish
02-options.fish
03-cache.fish
04-completion.fish
05-tools.fish
06-keybinds.fish
07-prompt.fish
```

`00-00-xdg.fish` establishes XDG defaults because Fish does not read
`.profile`, and `00-01-platform.fish` detects platform details such as WSL.
Fish command-generated completions and tool init snippets use the cache helpers
in `03-cache.fish`. Generated completions are added to `fish_complete_path` and
loaded on demand rather than sourced during startup; the managed `git.fish`
loader adds forgit completion only when Git completion is requested. fzf loads
before Atuin so Atuin can own history-oriented
bindings. zoxide, navi, and forgit load as tool integrations. nvm is represented
by lazy Fish wrappers that shell out to the managed nvm install only when Node
tooling is invoked. The nvm installer also installs a default LTS Node and links
`node`, `npm`, `npx`, and `corepack` into `~/.local/bin` so non-shell consumers
can find Linux Node tools. Starship owns the prompt in `07-prompt.fish`.
Generated Fish aliases register a native `fish_postexec` hook for
zsh-you-should-use-style alias reminders, also disabled by
`DOTFILES_DISABLE_ALIAS_REMINDERS=1`.

Nushell uses `env.nu` for early environment and `config.nu` as a small ordered
loader for init fragments. The managed order is:

```text
env.nu
env-generated.nu
config.nu
init/platform.nu
init/gpg-agent.nu
init/options.nu
init/theme.nu
init/cache.nu
init/completion.nu
init/tools.nu
init/keybinds.nu
init/prompt.nu
init/finalize.nu
autoload/aliases-generated.nu
```

Generated Nushell environment is sourced from `env.nu` because user autoload
files are not available to `config.nu` during startup. Generated aliases stay in
`autoload/` because they are user-facing commands rather than startup
prerequisites. Command-generated Nushell code is cached under
`$XDG_CACHE_HOME/nushell/generated`; existing cached files are sourced when the
shell starts, and missing or stale files are regenerated for the next shell.
The install/apply hook runs `warm-shell-cache.sh` after installers complete;
that helper delegates Nushell generation to `warm-nushell-cache.sh` so the
first real Nushell startup already has generated prompt, completion, Atuin,
and zoxide integration files available. The normal startup modules still refresh
missing or stale generated files as a fallback for the next shell. The Navi
widget is wired through the managed keybinding module.

GnuPG agent behavior is shared across shells. `GNUPGHOME` is generated as
`$XDG_CONFIG_HOME/gnupg`, and the managed
`dot_config/private_gnupg/gpg-agent.conf` maps to `~/.config/gnupg` with private
permissions. Shell-native gpg-agent init fragments set `GPG_TTY`, launch the
agent when `gpgconf` is available, export `SSH_AUTH_SOCK` only when the
gpg-agent SSH socket exists, and call `gpg-connect-agent updatestartuptty /bye`
when available. WSL keeps its native or forwarded OpenSSH agent selection
instead of replacing it with gpg-agent; an inherited gpg-agent SSH socket is
cleared there so OpenSSH can use its normal key-file fallback.

Clipboard behavior is shared through the public
`~/.local/bin/dotfiles-clipboard` command, which dispatches to its managed
implementation under `~/.local/libexec/scripts`. The helper detects the active
platform/session instead of each shell duplicating provider logic. Provider
priority is macOS `pbcopy`/`pbpaste`, Wayland
`wl-copy`/`wl-paste`, `win32yank.exe`, WSL/Windows `clip.exe` plus
`powershell.exe`, X11 `xclip`, then X11 `xsel`. Generated shell environment
exports `DOTFILES_CLIPBOARD_COPY_COMMAND`,
`DOTFILES_CLIPBOARD_PASTE_COMMAND`, and `DOTFILES_CLIPBOARD_PROVIDER`; fzf uses
one shared capability probe to configure these values and uses the shared copy
command for Ctrl-Y history copy. The generated alias catalog
adds `clipcopy`, `clippaste`, and `clipstatus` across supported shells.

Neovim uses the same helper as its `g:clipboard` provider when both copy and
paste support are available. Terminal multiplexers keep their native clipboard
behavior where that is more compatible: tmux uses `set-clipboard`, and Zellij
keeps its default OSC 52 behavior unless a host-local override is added. GUI
clipboard provider packages such as `wl-clipboard`, `xclip`, and `xsel` are not
part of the baseline install and remain host-local choices.

WSL browser/open behavior uses the managed `~/.local/bin/wslview` command,
implemented under `~/.local/libexec/scripts`. It launches Windows default
handlers through WSL interop with `powershell.exe`, `explorer.exe`, or `cmd.exe`
and replaces the discontinued `wslu`/`wslview` package dependency. WSL shell
platform fragments set `BROWSER=wslview` when the managed command is available;
`win-open` delegates to the same command.

## Bootstrap Flow

With chezmoi already installed, initialize a new machine directly from the
repository URL:

```sh
chezmoi init --apply <repository-url>
```

Chezmoi clones the repository to its normal working-tree location, reads root
`.chezmoiroot`, and uses `home/` as source state. For an existing local checkout,
the root bootstrap is `install.sh`.

It intentionally stays small:

1. Require `HOME`.
2. Prepend `~/.local/bin` to `PATH`.
3. Install `chezmoi` into `~/.local/bin` if it is missing.
4. Back up existing targets that the first apply would change.
5. Run `chezmoi --source "$script_dir" init --apply`.
6. Print the command that restarts the current session as a login, interactive
   zsh so the managed environment and shell plugins load immediately.

The first-install backup is stored under:

```text
${XDG_STATE_HOME:-$HOME/.local/state}/dotfiles/backups/<timestamp>/
```

The backup preserves target paths beneath `home/` and includes the pre-apply
`chezmoi status`, a manifest, and creation metadata. A marker under the
dotfiles state directory prevents future applies from replacing the original
baseline. `install.sh --dry-run` does not create the marker or backup.

The same helper is invoked by a `run_once_before` hook, so direct
`chezmoi init --apply <repository-url>` receives the same first-install safety
net. Set `DOTFILES_BACKUP_EXISTING=0` to opt out explicitly, or
`DOTFILES_BACKUP_FORCE=1` to create a new timestamped backup despite an existing
marker.

To inspect or recover from the baseline later:

```sh
backup_dir=$(sed -n '1p' "${XDG_STATE_HOME:-$HOME/.local/state}/dotfiles/first-install-backup-complete")
less "$backup_dir/chezmoi-status.txt"
less "$backup_dir/manifest.tsv"
cp -a "$backup_dir/home/.config/example/config" "$HOME/.config/example/config.pre-chezmoi"
```

Review recovered content before replacing a currently managed target. Backups
can contain credentials or other private configuration and are created with
user-only permissions.

After tool installation, a first-install-only chezmoi `run_once_after` hook
checks the account database and sets the user's login shell to the installed
`zsh` path when needed. Once it succeeds, later applies do not revisit the
choice, so a subsequent manual shell change is preserved. The hook uses the
same privileged-install policy and
`DOTFILES_INSTALL_SUDO_PASSWORD` support as system-package installation.
Best-effort mode warns when escalation is unavailable; `require` mode treats
that failure as fatal.

Apply with:

```sh
chezmoi --source . apply
```

End-to-end apply flow:

```mermaid
flowchart TD
  user["User runs chezmoi apply"]
  chezmoi["chezmoi render/apply engine"]
  data[".chezmoidata catalogs"]
  templates["chezmoi templates"]
  target["Managed files in HOME"]
  hook["run_onchange_after_install-tools.sh"]
  installer_main["_dotfiles_install_tools_main"]
  installer_modules["installer modules"]
  shell_warm["warm generated shell caches"]
  shell_start["Next interactive shell startup"]
  zshenv["~/.zshenv"]
  zshrc["~/.config/zsh/.zshrc"]
  zsh_init["zsh init modules"]

  user --> chezmoi
  chezmoi --> data
  chezmoi --> templates
  data --> templates
  templates --> target
  chezmoi --> hook
  hook --> installer_main
  installer_main --> installer_modules
  installer_modules --> target
  installer_main --> shell_warm
  shell_warm --> target
  target --> shell_start
  shell_start --> zshenv
  zshenv --> zshrc
  zshrc --> zsh_init

  subgraph zsh_modules["zsh init module order"]
    platform["platform.zsh"]
    env["env.zsh"]
    options["options.zsh"]
    history["history.zsh"]
    bootstrap["bootstrap.zsh"]
    cache["cache.zsh"]
    zinit_helpers["zinit-helpers.zsh"]
    completion["completion.zsh"]
    user_modules["user-modules.zsh"]
    tools["tools.zsh"]
    plugins["plugins.zsh"]
    keybinds["keybinds.zsh"]
    prompt["prompt.zsh"]
    multiplexer["multiplexer.zsh"]
    finalize["finalize.zsh"]

    platform --> env --> options --> history --> bootstrap --> cache --> zinit_helpers
    zinit_helpers --> completion
    completion --> user_modules --> tools --> plugins --> keybinds --> prompt
    prompt --> multiplexer --> finalize
  end

  zsh_init --> platform
```

## Installer System

Installers are modeled as shell functions and loaded by a POSIX-compatible
dispatcher. Adding a managed tool should be modular and predictable.

Key files:

- `dot_config/dotfiles/install-tools.yaml`
- `dot_config/dotfiles/system-packages.yaml`
- `dot_config/functions/installers/_lib.sh`
- `dot_config/functions/installers/_installers.sh`
- `dot_config/functions/installers/<tool>.sh` for custom installers only

`install-tools.yaml` declares the full install graph. `bootstrap_dependencies`
is a short system-package-only preflight list for the installer framework
itself, such as `curl`, `git`, `jq`, `find`, `sed`, `tar`, and `unzip`.

`dependencies` is a flat list of graph nodes. Each node chooses its install path
with `method: system`, `method: installer`, `method: cargo`, `method: go`,
`method: npm`, or `method: uv`. System nodes install through the native package
manager using `system-packages.yaml`. Installer nodes either use declarative
`installer:` metadata in `install-tools.yaml` or dispatch to a custom
`dot_config/functions/installers/<tool>.sh` when the tool needs custom logic.
Custom scripts win over metadata when both exist. Cargo, Go, npm, and UV nodes
install global CLI tools through their language package managers.

Metadata-backed installer and updater functions are generated into
`$XDG_CACHE_HOME/dotfiles/installer-registry.sh` during apply and explicit
installer runs. Interactive shells source that registry instead of repeatedly
parsing `install-tools.yaml`; if the cache is missing, startup rebuilds it once.
After installation, `warm-shell-cache.sh` prepares generated integrations and
completion caches for Zsh, Bash, Fish, and Nushell before the first real shell.

Use `depends_on` for dependencies that must be present before the node can run.
Use `optional_deps` for health, preview, provider, or companion-tool support
that should be attempted but should not block the target tool:

```yaml
bootstrap_dependencies:
  - curl
  - jq

dependencies:
  - name: required_system_dependency
    method: system
  - name: tool_name
    method: installer
    command: tool_name
    installer:
      type: github_release_archive
      repo: owner/repo
      binary: tool_name
      matches: ["linux"]
      rejects: ["no-web"]
      post_install:
        - name: build cache
          run: on_install
          command: tool_name
          args:
            - cache
            - --build
    depends_on:
      - required_system_dependency
    optional_deps:
      - optional_dependency
```

Metadata-backed installers can declare `post_install` hooks. Hooks are argv
data, not shell snippets: `command` names the executable and `args` is a dash
list of arguments. Hook output is captured with the normal installer log wrapper.

`post_install` supports a `run` key:

- `on_install` runs only after the tool is actually installed or updated. This
  is the default when `run` is omitted.
- `on_apply` runs after install/update and also when the tool is already managed
  but its installer function is invoked during apply.
- `never` keeps the hook documented but disabled.

Hooks do not run for `--check`. Hook failure fails the tool unless the hook sets
`optional: true`.

Metadata-backed installers currently support:

- `github_release_archive` for a GitHub release archive containing a binary.
- `github_release_executable` for a directly downloadable GitHub release binary.
- `shell_script` for an upstream install script with optional static env and
  args. Use placeholders such as `{bin_dir}` as whole argv/env values.

GitHub release installers automatically prefer assets matching the current
platform and architecture. Archive installers rank all supported archive formats
together so platform-specific zip assets can beat generic source tarballs. Add
`matches` to require substrings in the asset name and `rejects` to exclude
substrings from otherwise-valid assets.

Language package-manager-backed dependencies use top-level manifest fields:

```yaml
dependencies:
  - name: rust_cli_name
    method: cargo
    command: executable_name
    package: crate-name
    cargo_args: ["--locked"]
  - name: go_cli_name
    method: go
    command: executable_name
    package: example.com/owner/tool/cmd/tool@latest
  - name: node_cli_name
    method: npm
    command: executable_name
    package: package-name
    npm_args: ["--omit", "dev"]
  - name: python_cli_name
    method: uv
    command: executable_name
    package: package-name
    uv_args: ["--python", "3.13"]
```

`name` defaults to both the package spec and executable check. Use `package`
when the install package/module/crate differs from the logical dependency name,
and use `command` when the installed executable differs from the dependency
name. Use `cargo_args`, `go_args`, `npm_args`, or `uv_args` for extra arguments
passed to the underlying installer command. Cargo installs use persistent
target and temporary build directories under
`${DOTFILES_INSTALLER_CARGO_TARGET_ROOT:-${XDG_CACHE_HOME:-~/.cache}/dotfiles/cargo-install}`
so long source builds can reuse artifacts after a retry and avoid small `/tmp`
tmpfs mounts. Cargo installs also run with the managed `RUSTUP_HOME` and
`CARGO_HOME` exported by the installer entrypoint, so installer hooks do not
depend on shell startup having exported the Rust environment already. If a
cargo build leaves completion files named `_command`, `command.bash`, or
`command.fish` under the cargo target or registry source tree, the cargo method
copies them into user-level XDG completion directories for zsh, Bash, and Fish.
The language methods implicitly depend on their managed toolchain node: `cargo`
uses `rustup`, `go` uses `go`, `npm` uses `nvm`, and `uv` uses `uv`.
Installers can use the shared
`dotfiles_installer_install_github_completion_archive` post-install helper when
upstream publishes shell completions as a separate GitHub release archive.

Optional dependencies are expanded through the same dependency graph as normal
tools, then run before the target tool. If an optional dependency cannot be
resolved or fails to install, the installer logs the failure and continues with
the target tool. These failures are reported as ignorable in the final install
summary.

`system-packages.yaml` declares package managers, command templates, optional
repository setup commands, package names, and command-provider checks. Keep
package mappings and repository setup data there, not in shell code. Package
entries intentionally use defaults to avoid repetition:

- `tool: {}` means the dependency key is both the package name and the command
  probe. For example, `cmake: {}` checks for `cmake` in `PATH`; if it is absent,
  it installs package `cmake`.
- A package-mapped entry with no `commands` is package-only. For example,
  `boost:` maps to `libboost-all-dev` on apt and checks package-manager state,
  because Boost is a library/header dependency and has no useful executable to
  probe.
- Add `commands` when the executable differs from the dependency key, or when a
  package-mapped entry should still be considered satisfied by command
  availability. For example, `djvulibre.commands: ['djvutxt']` checks
  `djvutxt` while installing `djvulibre-bin` on apt.
- Omit manager package mappings when the package name is the dependency key.

The install hook is:

```text
run_onchange_after_install-tools.sh.tmpl
```

It reruns when installer modules or installer libraries are edited. Installs run
by default. To skip them:

```sh
DOTFILES_INSTALL_TOOLS=0 chezmoi --source . apply
```

To pass options into the installer dispatcher:

```sh
DOTFILES_INSTALL_TOOL_ARGS='--dry-run fzf bat' chezmoi --source . apply
```

For noninteractive sudo during tests:

```sh
DOTFILES_INSTALL_SUDO_PASSWORD='password' chezmoi --source . apply
```

Privileged installer steps default to best-effort behavior: the installer
attempts root or sudo when a system package or root-owned path is needed, warns
and skips that tool when privileges are unavailable, then continues with tools
that can install into user-owned paths. Override the policy with either an
installer flag:

```sh
DOTFILES_INSTALL_TOOL_ARGS='--privileged require' chezmoi --source . apply
DOTFILES_INSTALL_TOOL_ARGS='--privileged never' chezmoi --source . apply
```

or an environment variable:

```sh
DOTFILES_INSTALL_PRIVILEGE_MODE=require chezmoi --source . apply
DOTFILES_INSTALL_PRIVILEGE_MODE=never chezmoi --source . apply
```

`require` makes missing privileges fail the install. `never` skips privileged
steps without prompting. A host-local flag file at
`$HOME/.dotfiles-install-privileged` can also contain `best-effort`, `require`,
or `never`; an empty file means `require`. The legacy shorthand
`DOTFILES_INSTALL_PRIVILEGED` is also accepted with values such as `1`, `0`,
`true`, or `false`.

After the first successful sudo authentication in an installer pass, a
background keepalive refreshes the existing credential every 60 seconds while
the pass runs. This prevents a long source build from expiring the sudo ticket;
it never prompts in the background and stops when the pass exits. Set
`DOTFILES_INSTALLER_SUDO_KEEPALIVE_INTERVAL` to change the interval.

`update_all_chezmoi_installed` delegates to the managed
`dotfiles-install-tools` command. Updates therefore run in a fresh POSIX shell
with current installer files instead of inheriting interactive shell functions
or stale sourced definitions.

Installer command output is captured per step. The console reports concise
status lines such as
`Installing tmux via source build (log: /path/to/active.log)`, then reports
success or failure with the same log path. Logs default to:

```text
${DOTFILES_INSTALLER_LOG_DIR:-${XDG_STATE_HOME:-~/.local/state}/dotfiles/installers}
```

Set `DOTFILES_INSTALLER_LOG_DIR` to redirect installer logs for a specific test
run. The wrapper keeps the newest five log files per tool by default; set
`DOTFILES_INSTALLER_LOG_MAX` to change that cap.

Downloads performed by the installer framework use curl retry support by
default. Metadata-backed shell installer scripts are also retried with
exponential backoff because those scripts often perform their own network calls.
Override the default behavior with `DOTFILES_INSTALLER_DOWNLOAD_RETRIES`,
`DOTFILES_INSTALLER_DOWNLOAD_RETRY_DELAY`,
`DOTFILES_INSTALLER_DOWNLOAD_RETRY_MAX_TIME`,
`DOTFILES_INSTALLER_SCRIPT_RETRY_ATTEMPTS`, or
`DOTFILES_INSTALLER_SCRIPT_RETRY_DELAY` when a checkout needs more conservative
or more patient retry behavior.

When the installer completes without issues it prints a single success line. If
any tool fails, the final report lists each failed tool as either `hard` or
`ignorable`. Hard failures return a nonzero exit status. Ignorable failures
include skipped privileged steps in best-effort mode, optional dependency
failures, and auto-selected optional-only dependency failures.

Installer behavior should prefer:

1. Official upstream install scripts when they can be made non-mutating and
   directed to `~/.local/bin`.
2. Prebuilt upstream release binaries.
3. Source builds when binaries are not available.
4. Native package managers for system-level dependencies such as shells,
   compilers, build tools, and development libraries.

Avoid `snap` and similar package systems unless there is no better native or
upstream path.

Neovim is installed from the upstream release tarball instead of the distro
package. The full release tree lives under:

```text
~/.local/share/nvim-app
```

and the managed launcher is:

```text
~/.local/bin/nvim
```

The Neovim config is a tracked AstroNvim user config under
`dot_config/nvim`, installed to `~/.config/nvim`. It imports AstroCommunity
packs for Lua, Bash, Fish, Nushell, Markdown, JSON, YAML, TOML, Docker,
Python, Go, Rust, JavaScript/TypeScript, and Ruby, with AstroLSP format-on-save
enabled. Perl provider support is disabled. Neovim uses the shared
`dotfiles-clipboard` provider when the current host/session exposes both copy
and paste support.

Snacks.nvim is enabled for baseline quality-of-life behavior: big-file
handling, dashboard, explorer, input prompts, LazyGit integration,
notifications, and smooth scrolling. Snacks helper modules such as `notify`,
`git`, `animate`, `layout`, `win`, and `util` remain available on demand through
Snacks itself. Snacks image rendering is intentionally not part of the baseline
because terminal image protocol support is session-specific and the richer
conversion stack can pull in heavier dependencies such as Ghostscript,
TeX/Tectonic, and Mermaid CLI. That belongs in an optional Neovim render/image
profile.

Neovim depends on editor support tools that AstroNvim can use directly,
including `ripgrep`, `lazygit`, `btm` from bottom, `gdu`, a default nvm-managed
Node, Python `pip`/`venv`, Go, Ruby/Gem with Ruby development headers, and
Rustup-managed Cargo support for Mason-managed language tools. These support
dependencies are modeled as optional `nvim` dependencies in
`install-tools.yaml`, so failed
support installs are reported without preventing the `nvim` launcher from being
installed. After the Neovim launcher is in place, the installer ensures Neovim
provider hosts for Python, Node, and Ruby where possible. Node and Ruby provider
executables are linked into `~/.local/bin` so they remain visible without
eager-loading shell runtime managers. The installer warms AstroNvim with a
synchronous headless plugin/tool install path:

```sh
nvim --headless '+Lazy! restore' '+MasonToolsInstallSync' '+qa'
```

The restore step installs the plugin revisions pinned in the managed
`lazy-lock.json` without updating the lockfile. Plugin updates are manual. Use
`update_astronvim` when you want AstroNvim to update plugins and tools, review
the resulting lockfile changes, then add `~/.config/nvim/lazy-lock.json` back to
managed source so plugin revisions stay reproducible. Automatic bootstrap state
is fingerprinted under `$XDG_STATE_HOME/dotfiles`; unchanged Neovim config,
lockfile, bootstrap commands, and Neovim versions skip the headless restore.

### Application State Locations

The shared shell environment uses vendor-supported overrides for applications
that otherwise create mutable state directly in `$HOME`:

| Application | Managed variable | Effective location |
| --- | --- | --- |
| Claude Code | `CLAUDE_CONFIG_DIR` | `$XDG_DATA_HOME/claude` |
| Codex | `CODEX_HOME` | `$XDG_DATA_HOME/codex` |
| Docker CLI | `DOCKER_CONFIG` | `$XDG_CONFIG_HOME/docker` |
| Antigravity CLI | none | `~/.gemini/antigravity-cli` |
| npm cache | `NPM_CONFIG_CACHE` | `$XDG_CACHE_HOME/npm` |
| password-store | `PASSWORD_STORE_DIR` | `$XDG_DATA_HOME/password-store` |

Claude Code and Codex combine configuration with credentials, sessions,
extensions, or other persistent data, so their indivisible application homes
live under `XDG_DATA_HOME` rather than pretending they are configuration-only
directories. Antigravity CLI replaces the legacy Gemini CLI in this repo, but
Google currently documents its settings under
`~/.gemini/antigravity-cli/settings.json` and provides no supported path
override. That path remains non-XDG rather than being relocated by a wrapper.

OpenAI's standalone installer honors `CODEX_HOME` and installs its versioned
payload under `$CODEX_HOME/packages/standalone`; the same root contains Codex
configuration and runtime state. The override must be present in the process
running the installer and every Codex client. An older shell, IDE extension, or
tmux server with `CODEX_HOME` unset will continue using and recreating
`~/.codex` until it is restarted with the managed environment.

Only portable, user-authored files inside these application homes belong in
chezmoi. Claude Code's `settings.json` and Codex's `config.toml` are managed
through source-only backing files:

```text
mutable/antigravity/settings.json
mutable/claude/settings.json
mutable/codex/config.toml
```

Their runtime paths are managed symlinks, so application preference changes are
visible directly in the repository. Antigravity CLI's
`~/.gemini/antigravity-cli/settings.json` uses the same source-only backing-file
pattern because `/config` and `/settings` persist user choices there.
Authentication, sessions, memories, generated indexes, SQLite databases,
installed packages, plugins, caches, logs, and shell snapshots remain unmanaged.

Claude Code's `CLAUDE.md`, `keybindings.json`, and authored rules, agents,
commands, skills, themes, or output styles are also suitable for management when
the repo defines intentional content for them. Antigravity skills, plugins,
hooks, and project `.agents` configuration are managed only when the repo defines
intentional content for them. They are not created merely as empty placeholders;
source state should contain working configuration only.

Docker's client `config.json` remains unmanaged because it can contain registry
authentication and is rewritten by login operations. Docker contexts are
machine-specific. npm's relocated directory is cache only, while password-store
is encrypted user data that should remain in its own private backup or Git
workflow rather than this dotfiles repository.

### Rust And Go Toolchains

Rust is installed with rustup, not distro Rust packages. The managed
environment keeps rustup state under:

```text
$XDG_DATA_HOME/rustup
$XDG_DATA_HOME/cargo
```

The rustup installer installs the stable toolchain, sets it as the default
toolchain, and installs the standard support components used by editors and
formatters: `rustfmt`, `clippy`, `rust-src`, and `rust-analyzer`. It links the
Rust proxy commands, including `rustup`, `cargo`, `rustc`, `rustfmt`,
`cargo-clippy`, and `rust-analyzer`, into `~/.local/bin` so tools launched
outside an interactive shell can still find them. Shell environment generation
also prepends `$CARGO_HOME/bin` when it exists, so `cargo install` binaries
remain available.

Installer entrypoints export the same managed language-toolchain environment
used by the interactive shell templates, including `CARGO_HOME`, `RUSTUP_HOME`,
`GOROOT`, `GOPATH`, `NVM_DIR`, `PNPM_HOME`, `UV_TOOL_BIN_DIR`, and
`UV_NO_MODIFY_PATH`. Installer-launched cargo and rustup commands therefore use
the managed XDG Rust state without requiring per-command location overrides.
`PNPM_HOME` resolves under `$XDG_DATA_HOME/pnpm`, defaulting to
`~/.local/share/pnpm` when `XDG_DATA_HOME` is unset.

Go is installed from the official upstream release archive instead of distro Go
packages. The managed installer reads Go's release metadata, selects the latest
stable archive for the current OS and architecture, verifies the published
SHA-256 checksum, installs it under:

```text
$XDG_DATA_HOME/go
```

and links `go` and `gofmt` into `~/.local/bin`. The managed environment sets:

```text
GOROOT=$XDG_DATA_HOME/go
GOPATH=$XDG_DATA_HOME/go-workspace
```

and prepends `$GOROOT/bin` and `$GOPATH/bin` when they exist.

### Python Tooling

UV is the primary Python project, runtime, and global-tool manager. The dotfiles
install `uv` from Astral's upstream installer into `~/.local/bin` and set:

```text
UV_TOOL_BIN_DIR=~/.local/bin
UV_NO_MODIFY_PATH=1
```

Use `uv python`, `uv venv`, `uv sync`, and `uv run` for project workflows. Use
`uvx` for one-off Python CLI execution. Use manifest entries with `method: uv`
for persistent global Python CLIs that should be isolated from other Python
environments while still exposing their raw executable names to shells and other
tools.

`pipx` is intentionally not installed by default because `uv tool install`
covers the same managed global-CLI role. Existing baseline system Python
dependencies remain in the graph where they support distro integration,
Neovim's Python provider, ranger, and Python packages supplied by package
managers.

Use `update_uv_tools` from zsh, Bash, Fish, or Nushell to run:

```sh
uv tool upgrade --all
```

`argcomplete` is installed as a uv-managed global Python tool. zsh and Bash 4.2
or newer source the global activator through the managed generated-output cache:

```sh
activate-global-python-argcomplete --dest -
```

The zsh loader verifies that `compdef` is available before sourcing the cached
activator, including during the first zinit bootstrap when zsh-autocomplete may
not yet have initialized the completion system.

This enables completion for current and future Python executables that include
the `PYTHON_ARGCOMPLETE_OK` marker without letting argcomplete write unmanaged
completion files into the home directory or system completion paths. Fish and
Nushell do not load argcomplete here because upstream argcomplete only directly
supports Bash and zsh; other shells are left to explicit future integrations.
Runtime diagnostics can be enabled manually with `_ARC_DEBUG` when debugging a
specific completion. No argcomplete aliases are managed because the only normal
user-facing command is the explicit activation generator.

### Project Environment Loading

`direnv` is the shared project dotenv/envrc loader for zsh, Bash, Fish, and
Nushell. It is installed from upstream GitHub release binaries through a
metadata-backed installer node, avoiding stale distro package versions. Each
interactive shell hooks it late in startup so it can compose with prompt
integrations.

Use a project-local `.envrc` for trusted project environment behavior, then run:

```sh
direnv allow
```

`direnv` loads authorized `.envrc` files through a Bash subprocess, exports the
resulting environment diff back to the current shell, and unloads those values
when leaving the project. `.envrc` files are executable shell code; keep them in
the owning project and review them before allowing. Plain `.env` loading should
be opted into by the project, for example by calling `dotenv` from that
project's `.envrc`.

No global `direnvrc` is managed.

### Context7 CLI

`ctx7` is installed as an npm-managed global CLI. The CLI already stores its
credentials, update state, and cache under the appropriate XDG config, state,
and cache homes. The generated shell environment disables ctx7 telemetry with:

```text
CTX7_TELEMETRY_DISABLED=1
```

Authentication values such as `CONTEXT7_API_KEY` and project or global
`ctx7 setup` output are intentionally left user-managed. No aliases are managed
because the primary commands, such as `ctx7 library` and `ctx7 docs`, are
already specific to the tool.

### Fzf Find

`fzf-find` is the managed home for repo-owned generic fzf pickers. It is backed
by the shared `fzf` install and the existing fzf style files. It lives on
`PATH` as:

```text
fzf-find
```

The command supports filesystem, chezmoi source, password-store, emoji, and
managed system-package workflows:

```text
fzf-find --files --print
fzf-find --dirs --copy --absolute
fzf-find --chezmoi --edit
fzf-find --pass --copy
fzf-find --emoji --copy
fzf-find --packages --install
fzf-find --packages --dry-run
```

Use `--print`, `--edit`, `--page`, `--copy`, `--install`, or `--dry-run` to
choose what happens to the selection. Filesystem and chezmoi modes use the
managed file preview style at:

```text
$XDG_CONFIG_HOME/fzf/fzf-style-full-filesbat-dirseza
```

Directory mode uses:

```text
$XDG_CONFIG_HOME/fzf/fzf-style-full-dirseza
```

`--chezmoi` selects from the chezmoi source directory, using
`FZF_FIND_CHEZMOI_SOURCE` when set, then `chezmoi source-path`, then the usual
XDG source locations. `--pass` selects entries from `PASSWORD_STORE_DIR` or
`~/.password-store`; `--pass --copy` copies the first line of the selected secret
through `dotfiles-clipboard`. `--emoji` uses `emoji-fzf` and the managed emoji
style. `--packages` reads dependency names from `system-packages.yaml`, previews
the active package-manager mapping, and installs through the existing installer
system-package helpers so privilege mode and install logging stay consistent.

`--list` prints candidates without opening fzf, which is useful for validation
and future shell widgets. The existing fzf-generated `Ctrl-T` and `Alt-C`
bindings remain in charge of basic interactive file and directory insertion.
Managed static completions are installed for zsh, Bash, Fish, and Nushell.

Source-specific public wrappers are also installed for discoverability:

```text
fzf-files
fzf-dirs
fzf-paths
fzf-chezmoi
fzf-pass
fzf-emoji
fzf-packages
```

### Emoji Fzf

`emoji-fzf` is installed as a uv-managed global Python CLI and depends on the
managed `fzf` install. The raw upstream command remains available as
`emoji-fzf`; the dotfiles add stable picker commands:

```text
fzf-emoji
emoji-picker
```

Both commands delegate to `fzf-find --emoji`, which uses `emoji-fzf preview`,
`fzf`, and `emoji-fzf get` to select one or more emoji. It reads the managed fzf
style from:

```text
$XDG_CONFIG_HOME/fzf/fzf-style-emoji
```

and accepts custom emoji aliases from:

```text
$XDG_CONFIG_HOME/emoji-fzf/custom-emoji-aliases.json
```

Set `EMOJI_FZF_CUSTOM_ALIASES` to point at a different JSON file when needed.
Use `fzf-emoji --copy` or `emoji-picker --copy` to copy the selection through the shared
`dotfiles-clipboard` provider instead of printing it. The alias catalog exposes:

```text
emoj  -> emoji-picker
emojc -> emoji-picker --copy
```

### Apt-fast

`apt-fast` is managed by the custom `apt_fast` installer node. The installer
checks for `apt-get` or `apt` first; on non-APT hosts it logs a skip and returns
success so the default install graph remains portable.

On APT hosts, the installer follows upstream's manual install model. It ensures
`aria2`, downloads the upstream source archive, installs:

```text
/usr/local/sbin/apt-fast
/etc/apt-fast.conf
```

and links the command into the managed user binary directory:

```text
$HOME/.local/bin/apt-fast -> /usr/local/sbin/apt-fast
```

The generated `/etc/apt-fast.conf` appends managed defaults for the detected apt
command and sets `DOWNLOADBEFORE=true` to avoid apt-fast's extra confirmation
prompt. The installer also copies upstream Bash, zsh, and Fish completions into
user-level XDG completion directories when they are present in the source
archive. No aliases are managed. Automated system-package provisioning prefers
`apt-get` for predictable unattended behavior; `apt-fast` remains available for
explicit interactive use.

### Bat

`bat` is installed from upstream GitHub release archives. The installer rebuilds
bat's cache after install/apply so managed syntax and theme assets are
available.

The repo shadows `cat` with shell-native functions in zsh, Bash, Fish, and
Nushell instead of a generated alias. The wrapper uses `bat --paging=never` only
when stdout is a real terminal, `TERM` is not `dumb`, `bat` is available, and
the invocation is not `cat --help` or `cat --version`. Otherwise it delegates to
the real `cat`. This preserves raw passthrough behavior for pipelines,
redirection, and scripts while keeping interactive `cat file` output bat-backed.
In Nushell, structured file loading remains the job of native `open`.

The alias catalog still exposes:

```text
bathelp -> bat --plain --language=help
```

### Btop

`btop` is installed from upstream GitHub release archives. Its runtime config
lives at:

```text
$HOME/.config/btop/btop.conf
```

Because btop's options menu can change settings stored in this file, chezmoi
manages the runtime path as a symlink to a source-only backing file:

```text
mutable/btop/btop.conf
```

The managed defaults select the Catppuccin Mocha theme and keep truecolor
enabled. Changes made through btop's UI update the backing file and appear as
normal source-state changes.

### Curlie

`curlie` is installed as a Go-managed global CLI. Upstream does not expose
managed config files, environment variables, or shell completion generation.
Although curlie accepts curl options, its documented interface is HTTPie-style
`METHOD URL ITEM...`, so the repo does not attach raw `curl` completions to the
`curlie` command. The alias catalog intentionally reserves the HTTPie-style
entrypoints for Curlie:

```text
http  -> curlie
https -> curlie --proto-default https
```

Nushell keeps its native `http` command namespace unshadowed because it provides
structured HTTP commands. The `https` alias remains available there.

### Tabiew

`tabiew` is installed from crates.io as a cargo-managed source build and uses
the `tw` executable. The manifest passes `--locked`, matching upstream's cargo
installation guidance. Tabiew reads its config from:

```text
$HOME/.config/tabiew/config.toml
```

The managed config selects the built-in `CatppuccinMocha` theme and keeps table
borders and row numbers enabled. Tabiew currently hardcodes `$HOME/.config`
rather than consulting `XDG_CONFIG_HOME`, so the managed path follows the
application's active lookup behavior. The shell alias catalog also exposes the
package-name alias `tabiew -> tw`, with alias reminders suppressed because `tw`
is already the shorter executable name.

Tabiew's build script generates zsh, Bash, and Fish completions during
`cargo install`, but Cargo does not install those files. The cargo installer
copies generated completion artifacts into user-level shell completion
locations when they are present:

```text
$XDG_DATA_HOME/zsh/completions
$XDG_DATA_HOME/bash-completion/completions
$XDG_DATA_HOME/fish/vendor_completions.d
```

### Bottom

`bottom` is installed from upstream GitHub release archives as `btm`. Its config
is managed at:

```text
$XDG_CONFIG_HOME/bottom/bottom.toml
```

The managed config uses an explicit Catppuccin Mocha palette with the blue
accent because bottom's built-in themes are limited to default, Gruvbox, and
Nord variants. The installer also downloads bottom's separate
`completion.tar.gz` release asset after install or apply and copies `btm`
completions into the user-level zsh, Bash, and Fish completion directories. The
shell alias catalog exposes the package-name alias `bottom -> btm`, with alias
reminders suppressed because `btm` is already the shorter executable name. The
repo intentionally does not alias `top` or `htop` to `btm`; those commands have
distinct interfaces and are managed separately where useful.

The managed config intentionally leaves bottom's widget layout unspecified so
the upstream default layout can keep tracking bottom's terminal-size and widget
behavior. Only the color/style layer is pinned in source.

### fd

`fd` is installed from upstream GitHub release archives. Shell startup already
caches completions from `fd --gen-completions` for zsh, Bash, and Fish.

The raw `fd` command keeps upstream defaults, and the repo does not shadow the
native `find` command. The managed aliases under the shell alias catalog provide
explicit fd-named shortcuts such as `fd_all`, `fd_files`, `fd_dirs`,
`fd_visible`, `fd_by_owner`, and `fd_by_ext`. Those aliases intentionally use
`--hidden` for the default detailed views, so the repo manages fd's global
ignore file at:

```text
$XDG_CONFIG_HOME/fd/ignore
```

That file ignores `.git/`, matching upstream guidance for users who search
hidden files but do not usually want Git object internals in results. Use
`fd -H -I` or `fd -u` for searches that intentionally include ignored paths.

### FontForge

`fontforge` is installed from upstream GitHub release assets as an AppImage.
FontForge still stores personal preferences and recovery files under
`$HOME/.FontForge`, and the GUI rewrites its preferences there. The repo does
not manage that mutable preference file or try to relocate it through XDG.

Ranger already opens font MIME types with FontForge when an X session is
available. No shell aliases are managed for FontForge because the normal
workflow is file-oriented through Ranger or direct `fontforge path/to/font`
invocation. The installer treats `potrace` as an optional support dependency so
FontForge can use it for bitmap autotracing when the platform package manager
provides it.

### Gdu

`gdu` is installed from upstream GitHub release archives with this repo's custom
installer because upstream release asset names include platform-specific binary
names. Gdu reads a YAML config from:

```text
$HOME/.config/gdu/gdu.yaml
```

when that file exists, falling back to `$HOME/.gdu.yaml` otherwise. The managed
config uses a Catppuccin Mocha Blue style, shows item counts, and disables
interactive deletion by default. No `gdu` aliases are added, and `ncdu` owns the
explicit disk-usage browsing aliases. The core `du` command is only affected by
the shared interactive `grc` wrapper when `grc` is installed.

### Grc

`grc` is installed through the system package manager because it is a small
Python-based command colorizer packaged by common distributions. The repo does
not source upstream's `grc.sh`, `grc.zsh`, or `grc.fish` auto-alias files.
Those files shadow a broad set of commands and are intentionally more invasive
than this repo needs.

Instead, zsh, Bash, and Fish define a curated set of interactive-only wrapper
functions for:

```text
df du journalctl make netstat ping ps ss traceroute
```

Nushell keeps native `du` and `ps` unwrapped because they return structured
tables; it only defines `grc` wrappers for external-style commands:

```text
df journalctl make netstat ping ss traceroute
```

Each wrapper calls `grc --colour=auto -es <command>` only when stdout is a real
terminal, `TERM` is not `dumb`, and `grc` is available. Otherwise it delegates
to the original command. Normal scripts do not source these interactive modules,
and interactive users can still bypass the wrapper with `command <name>` or a
shell escape such as `\ping`.

No `~/.grc` config is managed. The package's default rule files are used unless
a host-local override is added manually.

### GitHub CLI

`gh` is installed from upstream GitHub release archives with a metadata-backed
installer node. The installer owns CLI binary updates, but GitHub CLI's own
update notifier remains enabled so new versions are visible during normal use.
GitHub CLI extensions are intentionally left to `gh extension` and are not
managed by this repo's installer framework.

Shell startup caches generated GitHub CLI completions for zsh, Bash, and Fish
with:

```text
gh completion -s <shell>
```

No `gh` config files are managed. GitHub CLI already uses
`$XDG_CONFIG_HOME/gh` when `XDG_CONFIG_HOME` is set, and that directory contains
runtime-owned auth, alias, extension, and host state. The generated shell
environment disables GitHub CLI telemetry, enables truecolor label rendering,
and points Glamour-compatible Markdown rendering at the shared Catppuccin Mocha
style:

```text
GH_TELEMETRY=false
GH_COLOR_LABELS=1
GLAMOUR_STYLE=$XDG_CONFIG_HOME/glamour/catppuccin-mocha.json
```

### Glamour Markdown Style

Glamour-compatible tools should share the managed Catppuccin Mocha style at:

```text
$XDG_CONFIG_HOME/glamour/catppuccin-mocha.json
```

The style is externalized from `catppuccin/glamour` through
`.chezmoiexternal.yaml.tmpl`. GitHub CLI uses it now through `GLAMOUR_STYLE`;
Glow and future Glamour-based tools should reuse the same file where practical.

### Glow

`glow` is installed with Go using the upstream module path:

```text
github.com/charmbracelet/glow/v2@latest
```

The generated shell startup caches Glow completions for zsh, Bash, and Fish
with `glow completion <shell>`. The alias catalog exposes:

```text
mdvw -> glow
```

Alias reminders are disabled for `mdvw` so it can be used as a preferred
Markdown viewer command without reminder noise.

Glow can open and edit its config through `glow config`, so chezmoi manages the
runtime file as a symlink to a source-state backing file:

```text
$XDG_CONFIG_HOME/glow/glow.yml -> mutable/glow/glow.yml
```

The seeded config uses the shared Catppuccin Mocha Glamour style, enables mouse
support in the TUI, leaves line numbers and hidden-file listing disabled, and
disables Glow's pager mode so rendered ANSI output is not fed through the global
`PAGER=bat` setting.

### Fuckmit

`fuckmit` is installed from crates.io with Cargo using the published
`Cargo.lock`:

```text
cargo install --locked fuckmit
```

It generates Git commit messages through external AI providers and shells out to
Git, so the manifest keeps `git` as an explicit runtime dependency. Provider
credentials, model selection, and host-specific AI settings are intentionally
unmanaged by this repo.

The alias catalog exposes only safe command shortcuts:

```text
fm -> fuckmit
fmd -> fuckmit --dry-run
fmi -> fuckmit --interactive
fmid -> fuckmit --dry-run --interactive
```

Destructive aliases from `zsh-fuckmit`, such as aliases that run `git add .` or
soft-reset commits before calling `fuckmit`, are intentionally not managed.

### Navi

`navi` is installed from the upstream GitHub release executable and wired into
the interactive shell keybinding layer. The managed shell environment sets
`NAVI_PATH` to search these cheat directories:

```text
$XDG_CONFIG_HOME/navi/cheats
$XDG_DATA_HOME/navi/cheats
```

The config-home directory is source-managed by chezmoi and contains the
baseline personal cheats for dotfiles, Git, search/data tooling, containers,
system/storage tools, and AI CLIs. The data-home directory remains available
for runtime/imported Navi repositories. A host can override `NAVI_PATH` before
shell startup when it needs a different search path.

Navi does not auto-update cheat repositories itself. Managed personal cheats
update through chezmoi; external cheat repos added with Navi stay runtime-owned
under the normal Navi data location.

### Tealdeer / tldr

`tldr` is installed from the upstream Tealdeer GitHub release executable. The
managed installer refreshes the shared tldr page cache with:

```text
tldr --quiet --update
```

That hook is optional so a network or upstream page-cache failure does not block
the binary install. Tealdeer also has automatic cache updates enabled in:

```text
$XDG_CONFIG_HOME/tealdeer/config.toml
```

The managed config keeps the search and download language set to English, uses
the normal XDG cache and custom-page directories, and applies Catppuccin
Mocha/Blue-compatible colors through Tealdeer's native style settings. Navi is
configured to use Tealdeer for `navi --tldr`.

### AI Coding Tools

Claude Code is installed as Anthropic's official global npm package through the
managed `nvm`/npm tool path. This keeps the install rootless and avoids the
native installer's opaque `claude install` subprocess during noninteractive
validation. It exposes:

```text
claude
```

The npm package needs Node.js during installation, but upstream documents that
it downloads a native binary and does not use Node.js at runtime.

Codex CLI is installed with OpenAI's standalone macOS/Linux installer in
non-interactive mode and exposes:

```text
codex
```

Antigravity CLI is installed with Google's official CLI installer into the
managed user-local bin directory and exposes:

```text
agy
```

The Antigravity installer verifies its downloaded payload and reports that the
CLI self-updates during regular use.

GitHub Copilot CLI is installed with GitHub's macOS/Linux installer script,
using the managed user-local prefix, and exposes:

```text
copilot
```

OpenCode is installed as the upstream `opencode-ai` npm package through the
managed `nvm`/npm tool path and exposes:

```text
opencode
```

Ollama is installed from the official Linux archive into the managed user-local
prefix:

```text
~/.local/bin/ollama
~/.local/lib/ollama
```

This deliberately avoids Ollama's root-oriented installer path, which creates a
systemd service and can install GPU driver packages. The managed install can be
run without service setup; start the server explicitly with `ollama serve`.
When an AMD GPU is detected through `lspci`, the installer also extracts
Ollama's ROCm support package.

The dotfiles manage portable settings files for Claude Code, Codex, and
Antigravity through the source-only symlink pattern described under Application
State Locations. Authentication, MCP configuration, session history, generated
state, and machine-specific settings remain unmanaged.

### Herdr

`herdr` is installed from upstream GitHub release executables with a
metadata-backed installer node. The managed install uses the stable release
channel and the repo's normal update-all path; `herdr update` is left for
installs created by Herdr's own installer.

The Herdr config lives at:

```text
$HOME/.config/herdr/config.toml
```

Because Herdr writes back to this file interactively, chezmoi manages it as a
symlink to a source-only backing file:

```text
mutable/herdr/config.toml
```

The backing file is ignored as a target path and is meant to show normal source
changes when Herdr edits preferences.

It leaves onboarding enabled, enables Catppuccin auto-switching between
`catppuccin` and `catppuccin-latte`, applies a Catppuccin blue accent, keeps
Herdr sound notifications enabled, and disables pane screen history. Shell startup caches
generated Herdr completions for zsh, Bash, and Fish. No aliases are managed
because `herdr` is already short and likely aliases such as `h` or `hd` are too
collision-prone.

### K9S

`k9s` is installed from upstream GitHub release archives with a
metadata-backed installer node. K9S uses XDG paths, and its main config lives
at:

```text
$HOME/.config/k9s/config.yaml
```

K9S saves this file during normal startup, so chezmoi manages the runtime path
as a symlink to a source-only backing file:

```text
mutable/k9s/config.yaml
```

The managed config selects the Catppuccin Mocha skin and leaves K9S release
checks enabled. The skin itself is externalized from `catppuccin/k9s` into:

```text
$XDG_CONFIG_HOME/k9s/skins/catppuccin-mocha.yaml
```

Shell startup caches generated K9S completions for zsh, Bash, and Fish with
`k9s completion <shell>`. The generated shell environment also sets
`KUBE_EDITOR=nvim` so K9S and kubectl edit flows use the managed editor. No
aliases are managed because `k9s` is already short and recognizable.

### Htop

`htop` is installed from source through this repo's custom installer. Its
runtime config lives at:

```text
$HOME/.config/htop/htoprc
```

htop rewrites this file when settings are changed in the in-program Setup UI.
Chezmoi therefore manages the runtime path as a symlink to a source-only backing
file:

```text
mutable/htop/htoprc
```

The backing file remains intentionally tool-written and parser-oriented. UI
changes made in htop show up as source-state changes instead of being clobbered
by the next `chezmoi apply`.

### jq

`jq` is installed early through a custom release-binary installer because the
installer framework itself uses jq before normal dependency resolution is
available. jq has no normal rc file. Its managed binary is installed as
`$HOME/.local/bin/jq`, so jq's default `$ORIGIN/../lib/jq` module lookup resolves
to `$HOME/.local/lib/jq`. That directory is seeded through
`.chezmoiexternal.yaml.tmpl` with the module tree from fadado/JBOL's
`fadado.github.io` directory, keeping plain `jq` invocations compatible without
a wrapper, alias, `-L` flag, or legacy `$HOME/.jq` symlink.

jq still searches `$HOME/.jq` before `$ORIGIN/../lib/jq` when that legacy path
exists, so personal host-local modules there continue to take precedence until
they are moved.

The generated shell environment sets `JQ_COLORS` to a Catppuccin-compatible ANSI
palette for jq's colored output. The shell alias catalog adds small,
non-shadowing shortcuts for common output modes:

```text
jqc -> jq -c
jqr -> jq -r
jqs -> jq -S
jqv -> jnv
```

The jq-adjacent baseline also installs a small set of complementary tools from
the `awesome-jq` review:

- `jnv` is installed with Cargo as an interactive JSON viewer and jq filter
  editor. Its managed config lives at `$XDG_CONFIG_HOME/jnv/config.toml` and
  uses Catppuccin Mocha with the blue accent.
- `jc` is installed with `uv tool install` so command output and common file
  formats can be converted to JSON before piping into `jq`.
- `fq` is installed with Go for jq-like querying of binary and structured file
  formats.

Neovim owns editor-only jq support. The `jq` Treesitter parser is declared in
the managed Treesitter list, `.jq` files are explicitly assigned the `jq`
filetype, and `jq-lsp` is installed through Mason for the `jqls` server instead
of being installed as a global CLI.

### MinIO Client

`mc` is MinIO Client, not Midnight Commander. It is installed from MinIO's
upstream release binary and keeps its mutable client state in a config directory
containing `config.json`, certificates, sessions, shared URLs, and profile data.
The generated shell environment sets MinIO Client's `MC_CONFIG_DIR` to:

```text
$XDG_CONFIG_HOME/minio
```

falling back to `$HOME/.config/minio` when `XDG_CONFIG_HOME` is unset. That
relocates MinIO Client's default legacy `$HOME/.mc` state without managing
host-local credentials or aliases. Endpoint aliases, access keys, secret keys,
trusted CAs, and generated `config.json` content should be created with
`mc alias set`, `mc alias import`, or host-local secret tooling.

Bash completion is managed with MinIO Client's embedded completion protocol via
`complete -C mc`. Upstream also exposes `mc --autocompletion` for Bash, zsh, and
Fish, but that command installs completion support into the detected shell's rc
or completion setup. This repo does not run it automatically because shell
startup is already chezmoi-managed. No shell aliases are added for `mc`; upstream
documents aliases such as `ls -> mc ls` and `cp -> mc cp`, but those would shadow
core commands and are too surprising as global defaults.

### Ncdu

`ncdu` is installed from upstream's Linux static binary archive. It reads managed
options from:

```text
$HOME/.config/ncdu/config
```

The config keeps the interactive browser grouped by directories first, shows
item counts, enables the dark color scheme, and disables built-in deletion by
default. Use `ncdu --enable-delete` for a one-off session where deletion from
inside ncdu is intentional.

The shell alias catalog keeps explicit ncdu-oriented shortcuts and leaves the
core `du` command untouched:

```text
diskuse -> ncdu
duofs   -> ncdu -x
```

### Nvtop

`nvtop` is installed from upstream source through a custom installer rather than
through snap or AppImage. The source build installs into the user prefix and
keeps the normal executable at:

```text
$HOME/.local/bin/nvtop
```

The manifest installs the shared build inputs with the existing dependency
framework and attempts Linux GPU-support development packages for libdrm plus
libsystemd/libudev. The installer keeps NVIDIA, AMD, Radeon, and Intel support
explicitly enabled on Linux, while macOS builds use nvtop's Apple support path.

Nvtop's interactive setup writes preferences to:

```text
$XDG_CONFIG_HOME/nvtop/interface.ini
```

Upstream marks that file as automatically generated and modified by nvtop's F12
save flow, so chezmoi manages the runtime path as a symlink to a source-state
backing file:

```text
mutable/nvtop/interface.ini
```

This keeps nvtop's interactive setup machine-writable while still sourcing the
saved layout. No aliases or generated completions are managed because `nvtop`
is already clear and upstream does not expose shell completion generation.

### Podliner

`podliner` is installed from upstream GitHub release archives with a
metadata-backed installer node. The manifest also attempts optional playback and
desktop-integration helpers:

```text
mpv
ffplay
playerctl
```

Those packages are optional because podliner can choose among several playback
engines and because media-key integration is useful only on Linux desktop
sessions. A failed optional package install does not block the `podliner`
binary. The managed `ffplay` dependency installs the platform's `ffmpeg`
package where needed. VLC is intentionally not part of the baseline because it
pulls a heavier GUI media stack, especially in WSL validation.

Podliner already uses XDG paths for config and logs:

```text
$XDG_CONFIG_HOME/podliner
$XDG_STATE_HOME/podliner/logs
```

Its config, library, playback history, gPodder sync state, and keyring fallback
files are runtime state and are not managed by chezmoi. Downloads remain
podliner-managed as well. No aliases or generated shell completions are managed
because `podliner` is clear and upstream does not currently expose shell
completion generation.

### Rclone

`rclone` is installed from upstream GitHub release archives with a
metadata-backed installer node. This avoids distro packages that may lag
upstream and avoids snap confinement limitations around real config paths and
mount support.

Rclone's normal Unix config path is already XDG-friendly when `XDG_CONFIG_HOME`
is set:

```text
$XDG_CONFIG_HOME/rclone/rclone.conf
```

That file is not managed. It contains remote credentials, token state, and
optional config encryption settings, and rclone may rewrite it during normal
auth refreshes. Use `rclone config` or host-local secret tooling to create and
maintain remotes.

Shell startup caches generated rclone completions for zsh, Bash, and Fish with
`rclone completion <shell>`. No aliases are managed because rclone has
destructive operations such as `sync`, `move`, and `delete`, and shortening
those globally is too easy to misuse.

### Runme

`runme` is installed from upstream GitHub release archives with a
metadata-backed installer node. This avoids the npm global install path and the
Go install path whose upstream docs warn can report a placeholder version.

Runme executes shell snippets from project Markdown files and its TUI defaults
to the nearest top-level `README.md`. It also loads project env files by default
in this order:

```text
.env.local
.env
```

No Runme project config, login state, or notebook metadata is managed by
chezmoi. Those files belong to the projects or hosts that use Runme. Shell
startup caches generated completions for zsh, Bash, and Fish with
`runme completion <shell>`.

The generated shell environment exports the common telemetry opt-out variable:

```text
DO_NO_TRACK=1
```

Runme respects that variable, and keeping it in the general environment lets
other compliant tools follow the same preference.

### Ripgrep

`ripgrep` is installed from upstream GitHub release archives as `rg`. Shell
startup exports `RIPGREP_CONFIG_PATH` to:

```text
$XDG_CONFIG_HOME/ripgrep/ripgreprc
```

ripgrep does not auto-discover that file, so the environment variable is the
managed XDG bridge. The managed config keeps raw `rg` search scope conservative:
it does not enable hidden files, disable ignore files, or add global exclude
globs. It enables smart case, applies a Catppuccin Mocha-style color palette,
and adds persistent file types for Nushell, jq, and chezmoi templates.

The shell alias catalog adds explicit broader-search shortcuts instead of
changing default `rg` filtering:

```text
rgf  -> rg --files
rgfh -> rg --files --hidden --glob "!.git/*"
rgh  -> rg --hidden --glob "!.git/*"
rgu  -> rg --hidden --no-ignore --glob "!.git/*"
```

No `grep -> rg` alias is managed because ripgrep is not a drop-in grep
replacement in every script or command pipeline.

### Runitor

`runitor` is installed from upstream GitHub release executables. It has no
managed config file, endpoint, or shell completion integration in this repo.

Check identity and authentication remain host-local. Values such as
`CHECK_UUID`, `CHECK_SLUG`, and `PING_KEY` should be supplied by cron,
systemd units, container secrets, or per-job wrappers. Prefer runitor's
documented `file:` indirection for secret-bearing values such as ping keys.
No shell aliases are managed because `runitor -- command` should stay explicit
at each monitored job definition.

### yq

`yq` is installed from upstream GitHub release executables. The managed shell
startup already enables upstream's generated completions for zsh, Bash, and Fish
with `yq shell-completion`. Upstream also supports PowerShell completion
generation, but this repo does not manage PowerShell startup; Nushell completion
is not generated by yq upstream.

yq has no managed config file or jq-style module path here. Reusable expressions
should live as normal files and be passed explicitly with `--from-file` when a
workflow needs them. The shell alias catalog adds small, non-shadowing shortcuts
for common output and evaluation modes:

```text
yqea -> yq eval-all
yqj  -> yq -o=json
yqr  -> yq -r
yqy  -> yq -P -oy
```

No aliases wrap `yq -i`; in-place mutation should stay explicit at the call
site.

### Tmux And Sesh

tmux is the primary multiplexer. The managed config keeps the default tmux
prefix, `C-b`, explicit and does not define a second prefix. It uses
`tmux-256color` as the inner terminal and declares truecolor support only for
known truecolor-capable outer terminal names with tmux's `terminal-features`;
unmatched terminals keep the normal 256-color fallback.

TPM itself is managed through `.chezmoiexternal.yaml.tmpl` at:

```text
$XDG_DATA_HOME/tmux/plugins/tpm
```

tmux sets `TMUX_PLUGIN_MANAGER_PATH` to `$XDG_DATA_HOME/tmux/plugins/`, then TPM
manages the actual tmux plugins. The managed TPM plugin list is intentionally
small:

```text
tmux-plugins/tpm
tmux-plugins/tmux-sensible
tmux-plugins/tmux-resurrect
tmux-plugins/tmux-continuum
```

CPU, battery, weather, tmux-fzf, and tmux-sessionx plugins are not configured.
Sesh replaces the session-management plugins and is installed as a Go-managed
tool from `github.com/joshmedeski/sesh/v2@latest`. The tmux bindings are:

```text
prefix o -> open the sesh picker
prefix L -> switch to the previous session through sesh
prefix 9 -> connect to the current pane's root session through sesh
```

Resurrect stores state under `$XDG_STATE_HOME/tmux/resurrect`. Continuum enables
automatic restore and boot integration through its TPM plugin settings; on
systems where Continuum needs extra OS-level startup support, that setup remains
host-local.

Use TPM's normal bindings to manage the declared plugins: `prefix I` installs
missing plugins, `prefix U` updates plugins, and `prefix Alt-u` removes plugin
directories that are no longer declared.

Installer ordering and source selection:

```mermaid
flowchart TD
  apply["chezmoi apply"]
  hook["run_onchange install hook"]
  env_skip{"DOTFILES_INSTALL_TOOLS=0?"}
  load_core["source _installers.sh"]
  load_lib["source _lib.sh"]
  scan["source custom installer modules"]
  register_metadata["register metadata installers"]
  skip_exit["skip installer run"]
  manifest["read install-tools.yaml"]
  packages["read system-packages.yaml"]
  requested["requested tools or all graph nodes"]
  dep_graph["build dependency graph"]
  bootstrap["install bootstrap system packages"]
  optional{"dependency optional?"}
  dep_type{"node method"}
  optional_log["log optional failure and continue"]
  system_map["map package and repo setup"]
  system_install["run package-manager argv template"]
  language_tool_install["run language package-manager install"]
  managed_dep["run installer function"]
  app["run application installer"]
  source_choice{"best available install source"}
  upstream_script["official upstream script"]
  release_binary["upstream release binary"]
  source_build["source build"]
  user_bin["install to ~/.local/bin"]
  shell_warm["warm generated shell caches"]
  report["continue best effort and report failures"]

  apply --> hook
  hook --> env_skip
  env_skip -->|yes| skip_exit
  env_skip -->|no| load_core
  load_core --> load_lib
  load_core --> scan
  scan --> register_metadata
  register_metadata --> manifest
  manifest --> packages
  manifest --> requested
  requested --> dep_graph
  dep_graph --> bootstrap
  bootstrap --> optional
  optional -->|yes| dep_type
  optional -->|no| dep_type
  dep_type -->|system| system_map
  system_map --> system_install
  system_install -.-> optional_log
  system_install --> app
  dep_type -->|cargo/go/npm/uv| language_tool_install
  language_tool_install -.-> optional_log
  language_tool_install --> app
  dep_type -->|installer| managed_dep
  managed_dep -.-> optional_log
  managed_dep --> app
  optional_log --> app
  app --> source_choice
  source_choice -->|preferred| upstream_script
  upstream_script --> user_bin
  source_choice -->|fallback| release_binary
  release_binary --> user_bin
  source_choice -->|last resort| source_build
  source_build --> user_bin
  user_bin --> report
  report --> shell_warm
```

## Zsh Startup

Zsh starts from `~/.zshenv`, managed as:

```text
dot_zshenv
```

That file establishes XDG paths and sets:

```sh
ZDOTDIR="$XDG_CONFIG_HOME/zsh"
```

The interactive zsh startup file is:

```text
dot_config/zsh/dot_zshrc
```

Current init order:

1. `platform.zsh` - platform-specific setup.
2. `env.zsh` - generated and native environment setup.
3. `gpg-agent.zsh` - gpg-agent and SSH agent socket environment.
4. `options.zsh` - core zsh options.
5. `history.zsh` - native zsh history settings and filtering.
6. `bootstrap.zsh` - zinit bootstrap.
7. `cache.zsh` - generated output and completion cache helpers.
8. `zinit-helpers.zsh` - shared zinit wrappers for delayed plugin loads.
9. `completion.zsh` - completion paths, completion caching, zsh-autocomplete.
10. `user-modules.zsh` - generated aliases and local functions.
11. `tools.zsh` - fzf, Atuin, zoxide, navi, forgit, and nvm lazy loading.
12. `plugins.zsh` - alias/widget-aware interactive plugins.
13. `keybinds.zsh` - centralized keybindings and delayed-load keybinding repair.
14. `prompt.zsh` - Starship prompt.
15. `multiplexer.zsh` - multiplexer integration.
16. `finalize.zsh` - syntax highlighting and background compile.

Current zinit-managed plugins:

- `zsh-users/zsh-completions`
- `marlonrichert/zsh-autocomplete`
- `zsh-users/zsh-autosuggestions`
- `shanemcd/ai-cmd`
- `MichaelAquilina/zsh-you-should-use`
- `wfxr/forgit`
- `zdharma-continuum/fast-syntax-highlighting`
- `eza-community/eza`, completion source only when `eza` exists
- `tealdeer-rs/tealdeer`, completion source only when `tldr` exists

Tool integrations loaded outside zinit:

- Starship
- fzf
- Atuin
- zoxide
- navi
- nvm, lazy-loaded

The nvm installer owns the baseline Node runtime. It installs a default LTS
Node through nvm and links the runtime tools into `~/.local/bin`; shell lazy
loading is still used for the `nvm` function itself.

Generated completions are cached for command-driven tools such as `starship`,
`atuin`, `chezmoi`, `bat`, `fd`, `rg`, `rustup`, `cargo`, `yq`, `sesh`,
`zellij`, `lazygit`, `lazydocker`, and `pnpm`, plus `uv` and `uvx`. Static
managed completions cover repo-owned helpers such as `fzf-find`.

Keybinding ownership:

- Zsh explicitly uses its Emacs command-line keymap; `VISUAL=nvim` does not
  implicitly switch the shell into Vi command mode.
- `Tab` accepts the current `zsh-autosuggestions` inline suggestion.
- If no inline autosuggestion is present, `Tab` falls through to the
  zsh-autocomplete completion insertion path and inserts the first listed
  completion.
- `Down` enters or navigates the `zsh-autocomplete` completion menu.
- Atuin owns history-oriented bindings such as Up-arrow and Ctrl-R.
- `keybinds.zsh` reapplies managed keybindings at startup, on `precmd`, and
  from delayed zinit `atload` hooks so deferred plugins cannot silently steal
  managed bindings.
- Delayed zinit plugin loads should use `_dotfiles_zinit_delayed_light`, which
  applies the standard delay behavior and shared delayed-load repair hooks.

Interactive shell keybinding inventory:

| Key | zsh | Bash | Fish | Nushell | Owner |
| --- | --- | --- | --- | --- | --- |
| `Tab` / `Ctrl-I` | Accept inline suggestion, otherwise complete | Accept ble.sh inline completion, otherwise complete | Accept autosuggestion, otherwise complete | Accept history hint, otherwise complete | Managed keybind modules |
| `Down` | Enter or navigate zsh-autocomplete menu | Enter ble.sh completion menu; Readline fallback uses `menu-complete` | Enter or navigate Fish completion pager | Open/navigate completion menu, then fall back to cursor down | Managed keybind modules |
| `Up` | Atuin history up-search | Atuin history up-search | Atuin history up-search | Atuin generated init, when available | Atuin plus managed repair binds |
| `Ctrl-R` | Atuin history search | Atuin history search | Atuin history search | Atuin generated init, when available | Atuin plus managed repair binds |
| `Ctrl-T` | fzf file selector | fzf file selector through ble.sh, or `fzf --bash` fallback | fzf file selector | Not bound | fzf generated integration |
| `Alt-C` | fzf directory selector | fzf directory selector through ble.sh, or `fzf --bash` fallback | fzf directory selector | Not bound | fzf generated integration |
| `Ctrl-G` | Navi widget | Navi widget | Navi widget | Navi widget | Navi generated integration; Nushell managed wrapper |
| `Alt-A` | Insert AI-generated command text | Not bound | Not bound | Not bound | `ai-cmd` zsh plugin, configured by `AI_CMD_KEYBINDING=^[a` |
| `Alt-J` | Build and insert a `jq` expression for the current command | Not bound | Not bound | Not bound | `reegnz/jq-zsh-plugin` |
| Home escape variants | Beginning of line | Beginning of line | Shell default | Shell default | Managed keybind modules |
| End escape variants | End of line | End of line | Shell default | Shell default | Managed keybind modules |
| Delete escape variant | Delete character | Delete character | Shell default | Shell default | Managed keybind modules |

Detailed keybinding inventories live under `docs/keybindings/`, including
shell widgets and app/plugin maps for tmux, Zellij, ranger, and Neovim.

`ai-cmd` provides the `ai` command and the `ai-insert` ZLE widget. The generated
environment configures it to use Claude Code by default:

```text
AI_CMD_BACKEND=claude
AI_CMD_CLAUDE_CMD=claude
AI_CMD_KEYBINDING=^[a
```

Claude Code auth, model settings, and provider-specific AI config remain
unmanaged. Override `AI_CMD_BACKEND`, `AI_CMD_CLAUDE_MODEL`, or the Ollama
variables host-locally when a different backend is preferred.

## Shell Data Model

Static shell environment variables live in:

```text
.chezmoidata/shell-env.yaml
```

Static aliases live in:

```text
.chezmoidata/shell-aliases.yaml
```

Generated outputs are shell-native:

- zsh: `.config/zsh/init/env-generated.zsh`
- Bash: `.config/bash/env-generated.bash`
- Fish: `.config/fish/conf.d/00-env-generated.fish`
- Nushell: `.config/nushell/env-generated.nu`
- zsh aliases: `.config/zsh/init/aliases-generated.zsh`
- Bash aliases: `.config/bash/aliases-generated.bash`
- Fish aliases: `.config/fish/conf.d/01-aliases-generated.fish`
- Nushell aliases: `.config/nushell/autoload/aliases-generated.nu`

For env expression catalogs, `zsh` is the canonical expression field. Use
shell-specific overrides only when the zsh expression is not valid or not
idiomatic for that shell.

For aliases, use a canonical `command` with optional shell overrides. Set a shell
override or `command` to `false` to skip an alias for that shell.

## Maintenance Heuristics

### Add a new tool that should install on apply

1. Prefer a metadata-backed `method: installer` node in `install-tools.yaml`
   when the tool is a standard release archive, release executable, or shell
   installer script.
2. Add `command` and `installer` metadata. The loader generates
   `dotfiles_install_<tool>` and `update_<tool>` functions automatically for
   metadata-backed installers.
3. Add `post_install` hooks under `installer:` for cache rebuilds, one-time
   generated setup, or other straightforward argv-based follow-up commands.
4. Create `dot_config/functions/installers/<tool>.sh` only when the tool needs
   custom platform logic, source builds, wrappers, post-install behavior, or
   update behavior that metadata cannot express.
5. Add package mappings to `system-packages.yaml` for system dependencies.

Wrap noisy upstream installers, package manager calls, source builds, and git
operations with `dotfiles_installer_run_logged_current "<method>" ...` so normal
output stays concise and full command output goes to the installer log.

### Add a system dependency

1. Add package mappings to `system-packages.yaml`.
2. Reference the logical name from app dependency entries.
3. Add a `method: system` node in `install-tools.yaml`.

Do not add system package nodes for tools intentionally managed by upstream
installers. For example, Rust uses `rustup` and Go uses the official upstream
tarball installer, even though many package managers also provide `cargo` or
`go` packages.

Use structured dependency entries for support packages that should improve a
tool but should not block it:

```yaml
dependencies:
  - name: python3
    method: system
  - name: file
    method: system
  - name: ranger
    method: installer
    depends_on:
      - python3
    optional_deps:
      - file
```

### Add a language-managed CLI

1. Add a dependency entry with `method: cargo`, `method: go`, `method: npm`, or
   `method: uv`.
2. Set `command` when the executable name differs from the dependency name.
3. Set `package` when the package, crate, module, or package spec differs from
   the dependency name.

Use `cargo_args`, `go_args`, `npm_args`, or `uv_args` only for real arguments to
the underlying install command. For large Cargo builds, prefer manifest-local
job control such as `cargo_args: ["--jobs", "1"]` over global shell settings.
Do not add explicit dependencies on the owning toolchain node: `method: cargo`
depends on `rustup`, `method: go` depends on `go`, `method: npm` depends on
`nvm`, and `method: uv` depends on `uv` automatically. Do not use `pipx` for new
managed Python CLIs unless a specific package cannot be managed correctly by uv.

Manifest entries using `method: cargo`, `method: go`, `method: npm`, or
`method: uv` receive a generated `update_<manifest-name>` shell function. The
updater delegates to `dotfiles-install-tools --force` in a fresh process, so
`claude_code` provides `update_claude_code`; names follow dependency keys rather
than installed command or package names. Punctuation is normalized to
underscores, so `emoji-fzf` provides `update_emoji_fzf`. System entries remain
dispatcher-only.

### Add a zsh plugin

Choose the init location by behavior:

- `completion.zsh`: completion system, completion repositories, or plugins that
  must load before `compinit`.
- `tools.zsh`: command-generated shell integrations such as `tool init zsh`.
- `plugins.zsh`: interactive plugins that need aliases or widgets already loaded.
- `keybinds.zsh`: central managed keybindings and keybinding repair logic.
- `prompt.zsh`: prompt integrations.
- `finalize.zsh`: syntax highlighting or other final integrations.

Use zinit unless the plugin is an external command integration that should be
cached through `_dotfiles_source_generated`. Use `_dotfiles_zinit_delayed_light`
for delayed zinit plugins so shared delayed-load repair hooks are applied.
When zinit can manage the zsh integration cleanly, leave zinit in charge rather
than sourcing the same tool from a managed external copy.

### Add a Bash integration

Choose the init location by behavior:

- `line-editor.bash`: ble.sh runtime loading only. Attach ble.sh in
  `finalize.bash`.
- `completion.bash`: Bash completion providers and command-generated completion
  scripts.
- `history.bash`: native Bash history settings and filtering.
- `tools.bash`: command-generated interactive integrations such as `tool init
  bash`, plus safe lazy loaders.
- `keybinds.bash`: managed Readline/Bash keybindings.
- `prompt.bash`: prompt integrations only.
- `finalize.bash`: final attachment or repair work that must run after prompt
  and widgets.

Guard every external command with `command -v`. Cache generated shell code with
`_dotfiles_source_generated` where practical.

### Add a Nushell generated integration

Nushell `source` and `use` are parse-time keywords, so generated Nu files must
exist before the startup module tries to source them.

1. Add the runtime source logic to the relevant `dot_config/nushell/init/*.nu`
   module.
2. Use `_dotfiles_cache_command_output` from `init/cache.nu` as the startup
   fallback so missing or stale output is regenerated for the next shell.
3. Add the same generator command to `dot_config/nushell/warm-cache.nu` when the
   integration should work in the first real shell after install/apply.
4. Keep `run_onchange_after_install-tools.sh.tmpl` fingerprinting Nu init files
   and the warmer so changed generated integrations rerun the apply hook.

For fzf under ble.sh, use the delayed `ble-import` integration in
`dot_config/blesh/init.sh`; keep `fzf --bash` as the fallback when ble.sh is not
active.

For advisory Bash shell behavior that needs pre-command hooks, prefer ble.sh
hooks such as `blehook PREEXEC` after `line-editor.bash` loads ble.sh. Avoid
generic DEBUG-trap preexec emulation unless there is a concrete need to support
the behavior without ble.sh.

For large static upstream completion files and static theme assets, prefer
`.chezmoiexternal.yaml.tmpl` over vendoring the file manually. Store the
resulting file under the feature that owns it, for example
`~/.config/bash/completions/` for Bash completions or
`~/.config/bat/themes/` for bat themes, and source or select it from the local
managed config.

### Enable zsh completion for a tool

If the tool can generate completion output, add it in `completion.zsh` with:

```zsh
_dotfiles_cache_completion command _command command completion args
```

If completions are shipped in a repo rather than generated by the command, load
or copy them through zinit into `$ZINIT[COMPLETIONS_DIR]`.

### Add or edit an environment variable

Use `.chezmoidata/shell-env.yaml` for static values. If the value needs runtime
logic, implement it in the relevant shell-native template or init fragment rather
than forcing one shell to parse another shell's syntax.

### Add or edit an alias

Use `.chezmoidata/shell-aliases.yaml`. Prefer a canonical command plus
shell-specific overrides only where required.

Set `reminder: false` on aliases that should exist as muscle-memory command
replacements but should not trigger alias reminders. This feeds zsh
`YSU_IGNORED_ALIASES` and removes the alias from generated Bash and Fish
reminder maps.

### Add managed tool config

Put it under:

```text
dot_config/<tool>/
```

Use chezmoi source-state names for dotfiles and empty files. Keep generated
caches, credentials, machine-local paths, and secrets unmanaged unless they are
explicitly templated or encrypted.

When the desired config is a vendored static file or static upstream tree, prefer
`.chezmoiexternal.yaml.tmpl` over copying the files manually. This includes
theme files from upstream theme repositories. If the external uses `exact: true`,
treat that target directory as externally owned and avoid mixing local managed
files into the same directory unless the external strategy is changed first. If
the tree is locally customized, generated from repo data, or managed by a plugin
manager such as zinit, TPM, or Neovim's plugin system, track the local config or
plugin declaration instead of duplicating upstream source files manually.

External entries use target paths, not chezmoi source-state encoded paths. For
example, write `.config/bash/completions/git-completion.bash`, not
`dot_config/bash/completions/git-completion.bash`.

Ranger uses a locally managed Catppuccin Mocha Blue colorscheme at
`dot_config/ranger/colorschemes/catppuccin_mocha.py`. The upstream Dracula
ranger theme is tracked through `.chezmoiexternal.yaml.tmpl` as a reference
colorscheme, but the active theme is the local Catppuccin conversion selected in
`dot_config/ranger/rc.conf`.

Selected browser and task rows use Catppuccin Blue with Crust text, applied
after file-type coloring so directories and other blue roles remain legible.

Current theme ownership:

- Static upstream theme files for Atuin, bat, btop, eza, lazygit, and Zellij are
  managed through `.chezmoiexternal.yaml.tmpl`.
- Fast-syntax-highlighting uses a local managed Catppuccin Mocha theme under
  `dot_config/fsh`.
- The tmux Catppuccin plugin is managed as a chezmoi external archive because
  Catppuccin recommends manual plugin checkout over TPM for that plugin.
- TPM itself is managed as a chezmoi external archive under
  `$XDG_DATA_HOME/tmux/plugins/tpm`; tmux startup should not clone TPM.
- Starship, Nushell, Ranger, and fzf keep local managed theme/config logic
  because those files are customized or generated around this repo's startup
  model.
- Neovim/AstroNvim uses the Catppuccin plugin through the Neovim plugin stack,
  not through a separate static external file.

### Add host-local includes

For files that should exist but preserve machine-local content, use chezmoi
`create_` source-state files. The Git config split is the reference pattern:

- managed base config
- empty `credentials` include
- empty `safedirs` include

## Testing

Run shell syntax checks for edited scripts:

```sh
bash -n tools/wsl/setup-test-user.sh
bash -n tools/wsl/profile-shell-startup.sh
bash -n tools/wsl/teardown-test-user.sh
```

Run whitespace checks:

```sh
git diff --check
```

Run a WSL smoke test:

```sh
tools/wsl/setup-test-user.sh
```

The setup helper defaults to `--shell zsh`. Pass a shell command name or
absolute path to validate another login shell:

```sh
tools/wsl/setup-test-user.sh --shell bash
tools/wsl/setup-test-user.sh --shell fish
tools/wsl/setup-test-user.sh --shell nu
```

If the requested shell is not available before setup, the helper uses a fallback
shell only long enough to run `chezmoi init --apply`. It then fails instead of
opening an interactive fallback shell if the requested shell still cannot be
resolved.

Remove the disposable test user:

```sh
tools/wsl/teardown-test-user.sh --kill
```

Profile shell startup in the applied test user:

```sh
tools/wsl/profile-shell-startup.sh --user dotfiles-test --runs 30
tools/wsl/profile-shell-startup.sh --user dotfiles-test --shell bash --runs 30
tools/wsl/profile-shell-startup.sh --user dotfiles-test --shell fish --runs 30
tools/wsl/profile-shell-startup.sh --user dotfiles-test --shell nu --runs 30
```

The profiler records `zprof` output for zsh. Bash, Fish, and Nushell get
startup timing plus basic state capture for XDG paths, `~/.local/bin`, common
tool availability, zoxide, and Starship state. Nushell profiling uses login
mode so `env.nu` participates in the startup path.

Some profile checks intentionally use forced interactive non-TTY shells. Shell
startup should avoid loading terminal editor widgets in that mode, while still
making safe environment and command integrations available.

The post-zinit zsh baseline from the WSL test user averaged about 0.37 seconds
over 30 interactive startups. The previous znap/Prezto setup averaged about
1.59 seconds, so the zinit migration removed the prior completion-generation
bottleneck.

WSL setup logs default to timestamped run directories under root `logs/`, for
example `logs/20260709-093000/dotfiles-wsl-test-dotfiles-test.log`; `logs/` is
ignored by Git. When setup fails after installer logs exist, the helper copies
only the failed installer step logs into that run directory under
`failed-installers/` and prints commands to retry the installer and log into the
test user for inspection when that user exists.

## External References

- Chezmoi: https://www.chezmoi.io/
- zinit: https://github.com/zdharma-continuum/zinit
- zsh-autocomplete: https://github.com/marlonrichert/zsh-autocomplete
- zsh-autosuggestions: https://github.com/zsh-users/zsh-autosuggestions
- zsh-you-should-use: https://github.com/MichaelAquilina/zsh-you-should-use
- forgit: https://github.com/wfxr/forgit
- ble.sh: https://github.com/akinomyoga/ble.sh
