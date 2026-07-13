# Command-generated completion definitions.

if $nu.is-interactive {
  _dotfiles_cache_command_output "starship-completion.nu" starship completions nushell | ignore
  _dotfiles_cache_command_output "atuin-completion.nu" atuin gen-completions --shell nushell | ignore
}

const starship_completion_path = ($nu.cache-dir | path join "generated" "starship-completion.nu")
const starship_completion = if ($starship_completion_path | path exists) { $starship_completion_path } else { null }
source $starship_completion

const atuin_completion_path = ($nu.cache-dir | path join "generated" "atuin-completion.nu")
const atuin_completion = if ($atuin_completion_path | path exists) { $atuin_completion_path } else { null }
source $atuin_completion

const atuin_data_completion_path = ($nu.data-dir | path join "completions" "atuin.nu")
const atuin_data_completion = if ($atuin_data_completion_path | path exists) { $atuin_data_completion_path } else { null }
export use $atuin_data_completion *

extern "fzf-find" [
  --files
  --dirs
  --all
  --chezmoi
  --pass
  --emoji
  --packages
  --print
  --edit
  --page
  --copy
  --install
  --dry-run
  --list
  --root: path
  --query: string
  --multi
  --absolute
  --describe: string
  -h
  --help
]

extern "fzf-files" [
  --print
  --edit
  --page
  --copy
  --list
  --root: path
  --query: string
  --multi
  --absolute
  -h
  --help
]

extern "fzf-dirs" [
  --print
  --edit
  --page
  --copy
  --list
  --root: path
  --query: string
  --multi
  --absolute
  -h
  --help
]

extern "fzf-paths" [
  --print
  --edit
  --page
  --copy
  --list
  --root: path
  --query: string
  --multi
  --absolute
  -h
  --help
]

extern "fzf-chezmoi" [
  --print
  --edit
  --page
  --copy
  --list
  --root: path
  --query: string
  --multi
  --absolute
  -h
  --help
]

extern "fzf-pass" [
  --print
  --edit
  --page
  --copy
  --list
  --root: path
  --query: string
  --multi
  -h
  --help
]

extern "fzf-emoji" [
  --print
  --copy
  --list
  --query: string
  --multi
  --describe: string
  -h
  --help
]

extern "emoji-picker" [
  --print
  --copy
  --list
  --query: string
  --multi
  --describe: string
  -h
  --help
]

extern "fzf-packages" [
  --print
  --copy
  --install
  --dry-run
  --list
  --query: string
  --multi
  --describe: string
  -h
  --help
]
