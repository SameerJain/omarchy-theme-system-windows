# Changelog

## Unreleased

- Wallpapers match upstream Omarchy for every theme: added Anduril Bluechip, Jade Horse, Last Horizon, Lupine, Osaka Jade, Solitude and Starship, plus new Tokyo Night and Ethereal stills; kept our higher-resolution copies where upstream downscaled to 6144px.
- Discord: one `omarchy.css` theme that Vencord/BetterDiscord reload live; the first apply restarts Discord once to switch it on (it used to be skipped while Discord sat in the tray).
- Chrome, Chromium, Edge and Brave recolor open windows at once (upstream's `BrowserColorScheme` + `--refresh-platform-policy`); admin is asked only the first time.
- Added Chromium.
- VS Code/Cursor applies no longer start the editor CLI when the theme extension is already installed.
- The apply/restore test runs each apply with a 3 minute limit and never installs extensions, prompts for admin, or closes your apps.

- Added a self-contained Windows release package with SHA-256 checksum output.
- Added release-based updates for ZIP installations without a Git checkout.
- Added theme package validation to CI.
- Added random theme selection and startup randomization.
- Improved Vencord/Discord current-variable support and Chrome/Edge restart handling.
