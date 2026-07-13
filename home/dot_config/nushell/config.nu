# Nushell interactive configuration.
#
# Keep startup behavior in ordered init fragments so Nushell mirrors the zsh,
# Bash, and Fish layout as closely as Nushell semantics allow.

source ($nu.default-config-dir | path join "init" "platform.nu")
source ($nu.default-config-dir | path join "init" "gpg-agent.nu")
source ($nu.default-config-dir | path join "init" "options.nu")
source ($nu.default-config-dir | path join "init" "theme.nu")
source ($nu.default-config-dir | path join "init" "cache.nu")
source ($nu.default-config-dir | path join "init" "completion.nu")
source ($nu.default-config-dir | path join "init" "tools.nu")
source ($nu.default-config-dir | path join "init" "keybinds.nu")
source ($nu.default-config-dir | path join "init" "prompt.nu")
source ($nu.default-config-dir | path join "init" "finalize.nu")
