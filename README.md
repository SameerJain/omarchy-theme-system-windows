# Omarchy Theme System for Windows

The Windows picker, tray, updater and app integrations run in Rust.
Themes use Omarchy's own theme folder format,
so community Omarchy themes install straight from their GitHub URL.

## Install

Download [OmarchyThemeSystem-Setup.exe](https://github.com/SameerJain/omarchy-theme-system-windows/releases/latest/download/OmarchyThemeSystem-Setup.exe)
and open it. It installs to `%LOCALAPPDATA%\Programs\OmarchyThemeSystem` without
asking for admin, adds a Start menu entry and opens the picker. Running it over an
existing install updates it and keeps themes you edited. `--quiet` installs without
a window. Nothing else needs to be installed first.

The installer isn't signed, so Windows may say it protected your PC. If you trust
this download, choose **More info**, then **Run anyway**.

The release also has `OmarchyThemeSystem-win-x64.zip`. The **Update** button uses
it, and you can extract it anywhere and run `dist\OmarchyThemeSystem.exe`.
Or build from source:

```powershell
git clone https://github.com/SameerJain/omarchy-theme-system-windows.git
cd omarchy-theme-system-windows
cargo build --locked --release --manifest-path native/Cargo.toml
New-Item dist -ItemType Directory -Force
Copy-Item native/target/release/omarchy-theme-system.exe dist/OmarchyThemeSystem.exe
dist\OmarchyThemeSystem.exe
```

The desktop shortcut uses `Ctrl+Alt+O` and targets the native GUI launcher, so
the app opens without a terminal window. For a source checkout, build with
stable Rust and the Windows MSVC build tools. Run `git pull --ff-only` and rebuild to update.
On a release install, **Update** downloads the release and checks its SHA-256
before installation. Exit the tray app and reopen it to use the new version.
From the command line, use `dist\OmarchyThemeSystem.exe --update`.
**Upgrading from 2.0?** Back up edited theme folders first. The older updater
can overwrite local edits. Starting with 2.1, the updater compares each theme
against the previous release's file hashes. It leaves changed folders alone,
including themes with added or missing files. If the previous hashes are
missing, it keeps existing theme folders. Failed file replacements roll back.
Keep a separate backup in case of power loss.
Keep the factory folder and your .bak-omarchy files for restore.

Pushing a `v*` tag builds the executable, packages it with templates, icons,
and themes, and publishes the zip as a GitHub Release.


Coordinated Omarchy-style theming across the whole PC. One theme switch updates
everything below. The **Omarchy** list is Omarchy's own palettes
(`omacom/omarchy` quattro branch); the **Non-Omarchy** list is fan-made
themes (see Themes below).
**88 themes (29 Omarchy + 59 Non-Omarchy), 180 wallpapers, 264 icons.**

## App and picker
- Double-click `dist\OmarchyThemeSystem.exe`. It opens the picker and stays in
  the notification area: right-click the icon for **Random theme**, every theme,
  **Start with Windows**, **Random theme at startup**, **Change theme daily**
  (a new random theme each calendar day; the tray app starts with Windows and
  rolls over at midnight; the picker's **New random theme every day** box is
  the same setting) and **Pre-install all themes** (all VS Code/Cursor
  extensions, OpenCode themes, Obsidian snippets, btop themes and Windows
  Terminal schemes, without switching your current look). On launch it also
  checks GitHub quietly and shows a notice if a newer release exists.
  It adds itself to the
  Start menu and to Apps & features (Uninstall there removes what it added).
- Or use the Desktop shortcut **Omarchy Theme System for Windows**
  (`Ctrl+Alt+O`). Only one picker opens at a time.
- While a theme applies, the picker shows the current app. When it finishes, it
  names any app that failed or needs reopening. Open **Details** for the log.
```powershell
dist\OmarchyThemeSystem.exe
```
Switch between the **Omarchy** and **Non-Omarchy** tabs, type to search both, browse with the arrow keys, and press Enter to apply (Esc
closes). Wallpaper previews load in the background. Choose **Restore originals** to put back your pre-Omarchy look. Choose a
wallpaper with live preview, tick the apps, hit **Apply**. The picker remembers
your last successful selection. Hover over an app for detection and restart details.

### Favorites, previews and recovery

- Click **Favorite** next to the theme name. **Random** picks from the visible
  list, so open **Favorites** to limit it to starred themes. **Manage** also
  lets you limit tray and scheduled random changes to favorites.
- The wallpaper preview crops to the current monitor's proportions. Omarchy
  remembers the last wallpaper choice for each applied theme. If the image
  disappears, the picker falls back to the theme wallpaper.
- **Terminal** and **VS Code** show live palette samples. Your fonts and
  installed extensions can change the final appearance. The picker uses Arial
  when installed, with fallback fonts for missing symbols.
- **App status** shows whether the last theme change worked in each app. Failed
  apps come first with the reason, then working apps, installed apps without a
  result yet, and apps that aren't on this PC. It only reports and changes nothing.
- **History** loads one of your last 20 theme changes for review. Click
  **Apply theme** to reuse its wallpaper and successful app selection.
- **Undo last change** (or `--undo`) reapplies each affected app's previous
  theme, using its original settings when no earlier theme is recorded.
  It covers apps that reported success. If an undo fails, retry it before
  applying another theme. Undo cannot reconstruct deleted files, external
  edits or a multi-monitor layout that Windows did not record.
- **Restore originals** asks for confirmation and lists the apps that
  will be restored. Save your work before confirming either action.

### Community themes

To add a community theme, paste its GitHub URL (for example one listed in
[awesome-omarchy](https://github.com/Wheel-Smith/awesome-omarchy)) into the box
under **Install theme** and press **Install**. From the command line:
```powershell
dist\OmarchyThemeSystem.exe --install https://github.com/owner/omarchy-name-theme
```
Installed themes land in the **Non-Omarchy** list of the picker and tray
menu. Paste a repository URL or a link like
`https://github.com/owner/repo/tree/main/themes/moon`. Branch and folder
names can contain ASCII letters, digits, underscores, dots and hyphens.
For a repository with several palettes, link to the specific folder.
Omarchy reads numbered or named colors in `colors.toml` and standard
Alacritty color sections in `alacritty.toml`.

Use **Manage** to update, reinstall or remove a theme installed with 2.1.
The previous folder stays under `theme-backups`. Bundled themes, older
installs, active themes and themes needed by Undo are protected.
Only install or update repositories you trust. Themes can install editor
extensions. A theme's `neovim.lua` is a LazyVim plugin spec that Neovim runs, so only
install themes you trust, as on Omarchy itself.
Direct (no GUI):
```powershell
dist\OmarchyThemeSystem.exe -Theme nord -Apps terminal,vscode -Wallpaper keep
dist\OmarchyThemeSystem.exe -Restore -Apps flow,obsidian
```

## What gets themed
- **Windows Terminal** — scheme `Omarchy <Name>`, set as default. Works with
  Store, Preview and unpackaged installs (each keeps settings.json in a
  different folder); pre-install puts every theme's scheme in, keeping yours.
- **VS Code** — `workbench.colorTheme` set to Omarchy's own choice per theme
  (name + extension from the theme's `vscode.json`). Extensions auto-install on
  apply. Only the theme line changes, so comments and your own
  `colorCustomizations` stay as they are. The six themes with no upstream editor
  theme (anduril-bluechip, jade-horse, last-horizon, lupine, solitude, starship)
  get a generated local palette extension (`omarchy-local.palette-themes`),
  built offline from the palette by the native editor integration.
- **Cursor** — same theme-name treatment as VS Code (it shares the settings format),
  including the generated palette extension and the copy-from-VS-Code fallback
  for marketplace-only themes.
- **Windows** — dark/light mode, accent color, desktop wallpaper (Omarchy's own
  art from `themes\<theme>\backgrounds\`, first file by name). Windows uses **Fill** by default.
  It crops the edges when the image and screen have different aspect ratios.
  If a theme has several backgrounds, Omarchy assigns one per monitor via `IDesktopWallpaper`. The set and order match upstream [omarchy-themes-backgrounds](https://github.com/omacom/omarchy-themes-backgrounds); where we had the same picture at a higher resolution we kept ours. Some are `.webp`. Windows 11 shows them directly, and Windows 10 gets a PNG copy. `-Wallpaper <path|keep>` overrides.
- **Flow Launcher** — `Win11Dark`/`Win11Light` to match (stopped first so it
  can't revert the write, then restarted).
- **PowerToys** — theme locked to dark/light/system to match (was `system`).
- **PowerShell (5.1 + 7, incl. VS Code integrated)** — PSReadLine colors + prompt
  in theme green/accent. Idempotent block marked `# >>> Omarchy`. Windows
  blocks PowerShell 5.1 scripts by default, so Omarchy skips 5.1 until you run
  `Set-ExecutionPolicy -Scope CurrentUser RemoteSigned` in it.
- **Obsidian** — per-theme snippet `omarchy-<theme>.css`, rendered into every
  vault from Omarchy's official `obsidian.css.tpl` template and enabled
  automatically; base theme flips dark/light with the palette. Stopped first so
  it can't revert the write, then relaunched.
- **Browsers** — Chrome, Chromium, Edge and Brave get Omarchy's browser color
  the way upstream Omarchy sets it: the `BrowserThemeColor` policy (theme's
  `chromium.theme`, else background) plus `BrowserColorScheme = device`, so
  dark/light follows Windows. Open browsers reload it at once
  (`--refresh-platform-policy`). `HKCU\SOFTWARE\Policies` is admin-owned, so
  the first apply asks Windows for admin once to let you write those keys;
  later switches never prompt.
- **Zen Browser** — writes a backed-up `userChrome.css` block that themes Zen's
  sidebars, tab list, URL bar, toolbar, selection, and status panel. Restart
  Zen after applying so Firefox chrome reloads the stylesheet.
- **Firefox and Thunderbird** — same backed-up `userChrome.css` block as Zen,
  for every profile. Restart them after applying.
- **Alacritty** — writes `omarchy.toml` next to `alacritty.toml` and adds an
  `import` line (or asks you to add it if you already import other files).
- **WezTerm** — writes an `Omarchy` color scheme to `~/.config/wezterm/colors`.
  Set `config.color_scheme = 'Omarchy'` once; later applies update it live.
- **Discord** — Discord's own Nitro client themes are saved on your account,
  so no app can set them locally. With Vencord (or Vesktop/Equicord), the
  built-in **ClientTheme** plugin, Vencord's recreation of that Nitro feature,
  is switched on and an `omarchy.css` theme sets its color plus accent and
  text. BetterDiscord gets the same theme. The CSS covers Discord's
  highlight/match colors too (hover, active, message/keyword highlight,
  mention, interactive selection, and `::selection` tinted from the accent),
  so search and message highlights match the theme. The first apply restarts Discord
  once to switch these on (Discord rewrites its settings from memory); after
  that the theme file is just rewritten and Discord updates live. With neither installed it stages the CSS and links the
  Vencord and BetterDiscord downloads. **Discord Phoenix** has no local theme
  file to write, so it follows Windows light/dark instead (Appearance >
  Same as Device Theme, set once); its own colors stay in Discord and the
  picker never closes it.
- **Spotify** — with [Spicetify](https://spicetify.app) installed, an `Omarchy`
  color scheme is generated and applied (`spicetify apply`). Without it Spotify
  is skipped; Spotify has no color setting of its own.
- **Microsoft Office** — set to "Use system setting", so it follows the
  dark/light mode above. Office has no custom colors.
- **Starship** — `[palettes.omarchy]` generated from the palette, `palette`
  set at the top of the file where TOML reads it.
- **Console** — classic `cmd`/PS 5.1 palette slots recolored (slots 0/7 take
  background/foreground so text stays readable).
- **Desktop + folder icons** — generated per-theme folder/Recycle Bin/This PC icons.
- **lazygit** — generated theme from the palette. **btop** — Omarchy's own
  `btop.theme` per theme; themes without one get Omarchy's btop template filled
  from the palette.
- **bat + delta** — closest bundled syntax theme per Omarchy theme (verified
  names). Restore only puts the theme setting back; the rest of the config stays.
- **fzf + eza** — `FZF_DEFAULT_OPTS` / `EZA_COLORS` generated from the palette.
- **mintty (Git Bash)** — `~/.minttyrc` palette generated (only if you had none).
- **Neovim** — for a LazyVim config, drops Omarchy's own `neovim.lua` plugin
  spec into `lua\plugins\omarchy-theme.lua` (themes that have their own spec);
  for a plain vanilla config (no `lua\plugins`), writes a `colors\omarchy.vim`
  colorscheme generated from the palette, set with `:colorscheme omarchy`.
- **OpenCode TUI** — a custom Omarchy V2 theme per palette is generated
  (`~/.config/opencode/themes/omarchy-<theme>.json`, hue steps derived from
  the palette) and selected in `cli.json` (`theme.name` + light/dark mode).
  Restore only puts the theme setting back.
- **Claude Code** — a custom theme rendered from the palette
  (`~/.claude/themes/omarchy.json`, `theme: custom:omarchy`); running sessions
  hot-reload it when the file changes.
- **JetBrains IDEs** (CLion/GoLand/IntelliJ/PyCharm/RustRover/WebStorm) —
  a generated `Omarchy.icls` editor scheme (background, text, caret, selection,
  gutter and syntax accents from the palette, on the `Default`/`Darcula` parent
  for everything else) is written per IDE and selected; reopen the IDE to load
  it. IDE chrome and plugins are untouched, and an `Omarchy.icls` you wrote
  yourself is left alone. The baseline records each IDE's scheme, so restore
  puts your own back and removes the generated scheme.
- **Rainmeter** — `Omarchy` skin (clock + date + accent bar); `Omarchy.ini` is
  rewritten with the theme colors on each apply.
- **qBittorrent** — a folder UI theme (`%APPDATA%\qBittorrent\omarchy-theme`:
  `config.json` palette, torrent-state and log colors, plus a small
  `stylesheet.qss`) is rewritten on each apply and selected in
  `qBittorrent.ini`. qBittorrent loads it at startup, so reopen it. It keeps
  its settings in memory, so the first switch to the theme waits until you
  quit it from the tray; after that, every apply just rewrites the folder.
  Restore puts your original `qBittorrent.ini` back and removes the folder.
- **Lively Wallpaper** — installed (`winget`, free/open-source) for animated
  wallpapers; static Omarchy art remains the default.
- **Tiling desktop** (GlazeWM + Zebar top bar, from
  [partham20/omarchy-windows](https://github.com/partham20/omarchy-windows)) —
  the bar (`styles.css` + `popup.css` variables and hover tint), popups, and
  both GlazeWM border colors (focused/other) follow every theme. It recolors
  the installed files under `~/.glzr` in place, so it works from the release
  ZIP with no `vendor\omarchy-wm` checkout; the pre-Omarchy copies are saved
  under `~/.glzr\omarchy-originals` and restore puts them back. Tick
  **Tiling WM + bar**.
- **glow / lazydocker** — follow the terminal palette already; nothing to set.

## Honest limits (Windows, not Linux)
No full File Explorer theming, native context-menu theming, or Hyprland-style
animations without hacky system patchers — not doing that to your PC. Apps
that hold settings in memory (Flow, Obsidian, Discord) are stopped first,
never force-written while open. The browser color is a browser policy, so
Chrome shows "Managed by your organization" while it's set (`-Restore` removes
it). Zen and Firefox only read `userChrome.css` at startup, so they need a
restart (**Apply + restart** does it).

## Not auto-modified (by design)
Notion and Slack have no local theme files; Slack's sidebar colors are a
per-account setting. Discord's Nitro client themes are account state, which is
why the Vencord ClientTheme route above is used. Kitty has no native Windows
build, so it isn't covered (use WezTerm or Alacritty).

## Restore data

`factory\baseline.json` is machine-specific and ignored by Git. The first apply
on a machine records the current Windows, editor, launcher, console, and icon
settings there, before changing anything, and `-Restore` puts those back.

## Themes

### Omarchy (29)
anduril-bluechip, bluedotrb, catppuccin, catppuccin-latte, dotrb, ethereal,
everforest, flexoki-dark, flexoki-light, gruvbox, hackerman, jade-horse,
kanagawa, last-horizon, lumon, lupine, matte-black, miasma, nord, osaka-jade,
retro-82, ristretto, rose-pine, solitude, starship, tokyo-night, vantablack,
void, white.

The first 24 plus Osaka Jade track upstream Omarchy; bluedotrb, dotrb,
flexoki-dark and void are community Omarchy themes (from
[awesome-omarchy](https://github.com/Wheel-Smith/awesome-omarchy)) vendored
with the same folder format and highest-resolution wallpapers available.

### Non-Omarchy (59)
aetheria, agentuity, akane, ash, aura, ayu-dark, ayu-light, ayu-mirage,
batou, blackgold, blackmoney, blackturq, city-783, cobalt2, coppernight,
crimson-gold, dracula, elysian, event-horizon, evergarden, felix,
fiery-ocean, fire-and-shadow, fireside, firesky, flower-fruit-mountain,
forest-night, frost, futurism, giants, gold-rush, green-garden, harbor,
harbordark, hermarchy, hollow-knight, ibm, inkypinky, kimiko, liftoff,
matrix, mechanoonna, midnight, monokai, moodpeak, nes, one-dark-pro, pina,
pulsar, purplewave, sakura, serenity, snow, solarized, solarized-light,
space-monkey, synthwave-84, vhs80, zonda-zoom.

Fan-made Omarchy-format themes vendored from their authors' GitHub repos
(each folder's `windows.json` `source` credits the repo; most came via
[awesome-omarchy](https://github.com/Wheel-Smith/awesome-omarchy) and
[aorumbayev/awesome-omarchy](https://github.com/aorumbayev/awesome-omarchy)).
Where a repo used the newer named palette keys (`red =`, `bright_red =`, …)
or an `alacritty.toml`, the palette was converted to canonical
`color0`–`color15` form; each theme ships its author's first wallpaper
resized to 2560px JPEG to keep the release zip sane. Their `btop.theme` and
`chromium.theme` are kept where provided; `neovim.lua` is deliberately not
bundled (it is executable LazyVim spec — vanilla Neovim gets the
palette-generated colorscheme and LazyVim keeps yours), and editor mappings
with no working marketplace extension use the generated local palette theme.
Use the install box above to add any other fan theme; it lands in this
section.

## Backups
Keep the original `.bak-omarchy` files, the factory folder and app-specific backups.
Removing them can prevent restore.

## Layout
```
omarchy-theme-system-windows/
  themes/        one Omarchy theme folder per theme:
                 colors.toml, backgrounds/, optional light.mode, vscode.json,
                 btop.theme, neovim.lua, chromium.theme, preview.png, and
                 windows.json (Windows-only extras: backgroundDark, display
                 name, section — omarchy or non-omarchy)
  templates/     Omarchy's app templates (Obsidian, btop, Chromium)
  native/src/    Rust picker, tray, updater, palette parser and integrations
  integrations/  apps.json lists labels, detection and order
  icons/         generated folder/recycle/this-pc icons per theme
  native/tests/  sandboxed apply, undo and restore check
  factory/       local-only restore baseline (not committed)
  vendor/        optional tiling WM dependency instructions
  app/           Windows icon
```

## Adding an app
Add the handler to the matching module in `native/src`, route the app key in
`main.rs`, then add an entry to
`integrations/apps.json` with its key, label, detection expression and an
optional note. Set `restart` if the app must reopen to show the theme. Add a
sample config to `native/tests/apply_restore.rs` so CI checks apply and restore.

## Tiling desktop (Omarchy keys)
If installed from the optional `vendor/omarchy-wm` dependency, it runs at
sign-in from the Startup folder: GlazeWM (tiles windows, starts the Zebar top
bar) and `~/omarchy/omarchy.ahk` (Omarchy's app keys). Windows Snap is off and
the taskbar hides while the script runs.
- `Win+K` all keys. `Win+Space` Flow. `Win+Enter` terminal. `Win+Shift+B` Chrome.
- `Win+1..0` workspaces, `Win+Arrows` focus, `Win+Shift+Arrows` move, `Win+W` close,
  `Win+T` float, `Win+F` fullscreen.
- `Win+Shift+Space` shows/hides the Windows taskbar. `Win+Esc` power menu.

To turn it off: quit GlazeWM and omarchy.ahk from the tray, delete
`GlazeWM.lnk` and `omarchy.ahk.lnk` from `shell:startup`, and switch Snap
windows back on in Settings > System > Multitasking. To update the optional
dependency, clone or pull it under `vendor/omarchy-wm`, read the diff, run its
`install.ps1 -SkipInstall`, then re-apply a theme with **Tiling WM + bar**
ticked.

## Omarchy hotkey note
`.lnk` hotkeys can't use Win, so the shortcut uses `Ctrl+Alt+O`.
For true `Win+Ctrl+Shift+Space`, use PowerToys Keyboard Manager
to remap it to `Ctrl+Alt+O`.
