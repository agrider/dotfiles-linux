# Keybinding Source Inventory

These files are source material for later AI-generated cheat sheets and
infographics. They intentionally prefer raw, complete binding source over
polished prose.

Scope rules:

- Include repo-managed bindings.
- Include upstream defaults when they are active or intentionally copied into the
  managed config.
- Include keybindings added by generated shell integrations, shell hooks,
  plugin managers, and enabled app plugins.
- Keep one Markdown file per app so each file can be fed to an AI independently.
- Prefer live/generated output when available; use official docs to fill in
  plugin-owned defaults that are not represented as local static files.
- Mark source ownership clearly: repo-managed, generated integration, app
  default, or plugin default.

Files:

- [shells.md](shells.md)
- [tmux.md](tmux.md)
- [zellij.md](zellij.md)
- [ranger.md](ranger.md)
- [neovim.md](neovim.md)

Maintenance rule:

- When adding, removing, or changing an interactive keybinding from any source,
  update the matching file here and the short README table if it affects shell
  command-line behavior.
