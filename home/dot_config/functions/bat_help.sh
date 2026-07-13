#function to redirect help to the bathelp command
help() {
  "$@" --help 2>&1 | bathelp
}
