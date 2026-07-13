# Compatibility entrypoint for callers that source the old Bash env path.

[ -r "${XDG_CONFIG_HOME:-$HOME/.config}/bash/init/env.bash" ] && . "${XDG_CONFIG_HOME:-$HOME/.config}/bash/init/env.bash"
