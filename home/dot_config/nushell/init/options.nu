# Core Nushell behavior.

$env.config.show_banner = false

$env.config.history.file_format = "sqlite"
$env.config.history.max_size = 100_000
$env.config.history.ignore_space_prefixed = true
$env.config.history.isolation = false

$env.config.edit_mode = "emacs"
$env.config.buffer_editor = null

$env.config.show_hints = true
$env.config.completions.algorithm = "fuzzy"
$env.config.completions.sort = "smart"
$env.config.completions.case_sensitive = false
$env.config.completions.quick = true
$env.config.completions.partial = true
$env.config.completions.use_ls_colors = true
$env.config.completions.external.enable = true
$env.config.completions.external.max_results = 50

$env.config.shell_integration.osc9_9 = (($env.DOTFILES_IS_WSL? | default "0") == "1")

$env.config.footer_mode = "auto"
$env.config.table.mode = "rounded"
$env.config.table.index_mode = "always"
$env.config.table.show_empty = true

$env.config.datetime_format.normal = "%y-%m-%d %I:%M:%S%p"

$env.config.filesize.unit = "metric"
$env.config.filesize.show_unit = true
$env.config.filesize.precision = 2

$env.config.display_errors.exit_code = false
