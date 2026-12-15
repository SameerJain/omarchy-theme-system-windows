# Changelog

## 1.1.0

- Wallpapers are no longer zoomed: the desktop is set to Fit (`WallpaperStyle 6`), so the whole image shows instead of being cropped to fill the screen.
- Faster picker startup: the window opens instantly with all 29 themes listed; wallpaper previews decode a few at a time after it is up instead of blocking the first frame.
- Change theme daily: the tray app can switch to a new random theme each calendar day (starts with Windows, rolls over at midnight, records the last date in `app.json`).
- Pre-install all themes: one switch stages everything for all 29 themes without changing your current look — VS Code/Cursor extensions, OpenCode custom themes, Obsidian snippets per vault, btop themes, and every Windows Terminal scheme.
- OpenCode now uses a generated custom theme per palette (`~/.config/opencode/themes/omarchy-<theme>.json`) instead of the closest built-in.
- New Claude Code integration (custom theme in `~/.claude/themes`, hot-reloads in running sessions) and Windows Terminal support for Store, Preview and unpackaged settings paths.
- Discord CSS now covers highlight matching: message highlight, mention, keyword highlight, hover/active, interactive selection and `::selection`, all tinted from the accent.
- Browsers (Chrome/Chromium/Edge/Brave) and Zen/Firefox/Thunderbird skip registry and file writes when nothing changed, so re-applying the same theme is near-instant.
- Added 4 community Omarchy themes (bluedotrb, dotrb, flexoki-dark, void) with generated icons; 29 themes and 121 highest-resolution wallpapers total.
- Picker WPF smoke test in CI (`tests/Test-PickerSmoke.ps1`); sandboxed apply/restore never closes your apps.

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
