# Cache command-generated Nushell code so startup avoids repeated generator work.

$env.DOTFILES_NU_GENERATED_DIR = ($nu.cache-dir | path join "generated")
try { mkdir $env.DOTFILES_NU_GENERATED_DIR } catch {}

def _dotfiles_command_path [command_name: string] {
  let matches = (which $command_name)
  if ($matches | is-empty) {
    null
  } else {
    $matches | get path.0
  }
}

def _dotfiles_command_signature [
  command_path: string
  command_name: string
  args: list<string>
] {
  [$command_path ([$command_name] ++ $args | str join " ")] | str join "\n"
}

def --wrapped _dotfiles_cache_command_output_to [
  output: path
  command_name: string
  ...args: string
] {
  let command_path = (_dotfiles_command_path $command_name)
  if $command_path == null {
    return null
  }

  let output = ($output | path expand)
  let output_dir = ($output | path dirname)
  let stamp = $"($output).stamp"
  let signature = (_dotfiles_command_signature $command_path $command_name $args)

  let output_missing = not ($output | path exists)
  let output_empty = if ($output | path exists) {
    ((ls $output | get size.0) == 0B)
  } else {
    true
  }
  let command_newer = if ($output | path exists) {
    ((ls $command_path | get modified.0) > (ls $output | get modified.0))
  } else {
    true
  }
  let stamp_stale = if ($stamp | path exists) {
    ((open --raw $stamp | str trim --right) != $signature)
  } else {
    true
  }

  if ($output_missing or $output_empty or $command_newer or $stamp_stale) {
    let result = (run-external $command_name ...$args | complete)
    if (($result.exit_code == 0) and not ($result.stdout | str trim | is-empty)) {
      try {
        mkdir $output_dir
        $result.stdout | save -f $output
        $signature | save -f $stamp
      } catch {
        return null
      }
    } else {
      return null
    }
  }

  $output
}

def --wrapped _dotfiles_cache_command_output [
  name: string
  command_name: string
  ...args: string
] {
  _dotfiles_cache_command_output_to ($env.DOTFILES_NU_GENERATED_DIR | path join $name) $command_name ...$args
}
