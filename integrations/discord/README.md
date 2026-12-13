# Discord theme support

Discord's own Nitro client themes are account-managed, so no local file can
set them. With Vencord (or Vesktop/Equicord) the applier switches on Vencord's
ClientTheme plugin and an `omarchy.css` theme. That theme sets ClientTheme's
color (`--theme-h/s/l`) plus Discord's accent and text variables. BetterDiscord
gets the same file as `omarchy.theme.css`.

Turning these on is a settings change, and Discord rewrites its settings from
memory, so the first apply restarts Discord once. After that a theme switch
only rewrites the theme file, which both clients reload live.

Discord updates can rename its CSS variables, so this stays opt-in.
