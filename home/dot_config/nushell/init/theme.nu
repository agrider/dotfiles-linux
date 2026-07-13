# Theme and syntax highlighting colors.

$env.config.highlight_resolved_externals = true

source ($nu.default-config-dir | path join "modules" "themes" "catppuccin-mocha.nu")
