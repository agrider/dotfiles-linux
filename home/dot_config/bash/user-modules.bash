# Compatibility entrypoint for callers that source the old Bash modules path.

[ -r "${XDG_CONFIG_HOME:-$HOME/.config}/bash/init/user-modules.bash" ] && . "${XDG_CONFIG_HOME:-$HOME/.config}/bash/init/user-modules.bash"
