if not status is-interactive
  return
end

set -g DOTFILES_FISH_GENERATED_DIR "$XDG_CACHE_HOME/fish/generated"
set -g DOTFILES_FISH_COMPLETIONS_DIR "$XDG_CACHE_HOME/fish/completions"
mkdir -p "$DOTFILES_FISH_GENERATED_DIR" "$DOTFILES_FISH_COMPLETIONS_DIR"
contains -- "$DOTFILES_FISH_COMPLETIONS_DIR" $fish_complete_path; or set -g fish_complete_path "$DOTFILES_FISH_COMPLETIONS_DIR" $fish_complete_path

function _dotfiles_cache_command_output --argument-names kind name command_name
  set -l command_path (command -v "$command_name" 2>/dev/null)
  test -n "$command_path"; or return 1

  switch "$kind"
    case generated
      set output "$DOTFILES_FISH_GENERATED_DIR/$name"
    case completions
      set output "$DOTFILES_FISH_COMPLETIONS_DIR/$name"
    case '*'
      return 2
  end
  set -l stamp "$output.stamp"
  set -l failed "$output.failed"
  set -l tmp "$output.$fish_pid"
  set -l signature "$command_path
$command_name $argv[4..-1]"

  if not test -s "$output"; or test "$command_path" -nt "$output"; or not test -r "$stamp"; or test (string collect < "$stamp") != "$signature"
    if not test -s "$output"; and test -r "$failed"; and not test "$command_path" -nt "$failed"; and test (string collect < "$failed") = "$signature"
      return 1
    end
    if command "$command_name" $argv[4..-1] > "$tmp" 2>/dev/null; and test -s "$tmp"
      mv -f -- "$tmp" "$output"
      printf '%s\n' "$signature" > "$stamp"
      rm -f -- "$failed"
    else
      rm -f -- "$tmp"
      printf '%s\n' "$signature" > "$failed"
      return 1
    end
  end

  printf '%s\n' "$output"
end

function _dotfiles_source_generated --argument-names name
  set -l file (_dotfiles_cache_command_output generated "$name.fish" $argv[2..-1])
  test -n "$file"; or return
  source "$file"
end

function _dotfiles_cache_completion --argument-names name
  _dotfiles_cache_command_output completions "$name.fish" $argv[2..-1] >/dev/null
end
