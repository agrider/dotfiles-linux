# Centralized managed Nushell keybindings and menus.

$env.config.keybindings ++= [
  {
    name: tab_accept_hint_or_complete
    modifier: none
    keycode: tab
    mode: [emacs, vi_insert, vi_normal]
    event: {
      until: [
        { send: HistoryHintComplete }
        { edit: Complete }
      ]
    }
  }
  {
    name: down_completion_menu
    modifier: none
    keycode: down
    mode: [emacs, vi_insert, vi_normal]
    event: {
      until: [
        { send: menu name: completion_menu }
        { send: MenuDown }
        { send: Down }
      ]
    }
  }
  {
    name: help_menu
    modifier: none
    keycode: f1
    mode: [emacs, vi_insert, vi_normal]
    event: { send: menu name: help_menu }
  }
]

$env.config.menus ++= [
  {
    name: completion_menu
    only_buffer_difference: false
    marker: ""
    type: {
      layout: columnar
      columns: 4
      col_width: 20
      col_padding: 2
    }
    style: {
      text: green
      selected_text: green_reverse
      description_text: yellow
    }
  }
  {
    name: help_menu
    only_buffer_difference: true
    marker: "? "
    type: {
      layout: description
      columns: 4
      col_width: 20
      col_padding: 2
      selection_rows: 4
      description_rows: 10
    }
    style: {
      text: green
      selected_text: green_reverse
      description_text: yellow
    }
  }
]

if ($nu.is-interactive and (which navi | is-not-empty)) {
  source ($nu.default-config-dir | path join "init" "navi.nu")

  $env.config.keybindings ++= [
    {
      name: navi
      modifier: control
      keycode: char_g
      mode: [emacs, vi_normal, vi_insert]
      event: {
        send: executehostcommand
        cmd: navi_widget
      }
    }
  ]
}
