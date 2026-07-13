source "$__fish_data_dir/completions/git.fish"

set --local forgit_completion "$XDG_CONFIG_HOME/forgit/completions/git-forgit.fish"
test -r "$forgit_completion"; and source "$forgit_completion"
