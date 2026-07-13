# Final Nushell startup cleanup.

$env.PATH = ($env.PATH | uniq)

if $nu.is-interactive and (which direnv | is-not-empty) {
  $env.config.hooks.env_change.PWD = (
    ($env.config.hooks.env_change.PWD? | default [])
    | append { ||
        if (which direnv | is-empty) {
          return
        }

        direnv export json | from json | default {} | load-env
      }
  )
}
