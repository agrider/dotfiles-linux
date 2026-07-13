def navi_widget [] {
  let current_input = (commandline)
  let last_command = ($current_input | navi fn widget::last_command | str trim)

  let replacement = if ($last_command | is-empty) {
    ^navi --print | complete | get stdout
  } else {
    let find = $"($last_command)_NAVIEND"
    let navi_result = (^navi --print --query $last_command | complete | get stdout)

    if ($navi_result | str trim | is-empty) {
      $current_input
    } else {
      $"($current_input)_NAVIEND" | str replace $find $navi_result
    }
  }

  $replacement
  | str trim
  | commandline edit --replace $in

  commandline set-cursor --end
}
