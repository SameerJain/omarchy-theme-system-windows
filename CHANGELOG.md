# Changelog

## 1.0.0

- Faster applies: the wallpaper/accent helper is compiled once and cached instead of on every apply, Spicetify and the icon cache refresh run without holding up the rest, fixed sleeps became waits that end as soon as the app exits, and the most visible apps (Windows, Terminal, editors, browsers, Discord) go first while restart-heavy ones go last.
- Update keeps the picker open and says what happened: "You're on the latest version", "Updated to X" (then reopens), or a plain reason it couldn't (offline, your own edits in the folder, a release still building).
- Tray app: `OmarchyThemeSystem.exe` sits in the notification area with Open picker, Random theme, a Themes menu, Start with Windows and Random theme at startup. It adds a Start menu entry and an Apps & features entry (Uninstall removes what it added).
- Picker: progress bar and live status for each app while a theme applies, a Random button, one window at a time (a second launch brings it forward), and the whole window repaints to the selected theme with readable text on light and dark themes (selection is an accent outline instead of Windows' blue highlight).
- Fixed one checkbox for all apps and garbled names under Windows PowerShell 5.1.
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
