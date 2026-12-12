# Omarchy Theme System for Windows

An Omarchy-inspired Windows theme picker. It is a PowerShell/WPF utility with
no third-party runtime dependency; clone it anywhere and launch the picker
from that checkout.

## Install

Download `OmarchyThemeSystem-win-x64.zip` from the
[latest release](https://github.com/SameerJain/omarchy-theme-system-windows/releases/latest),
extract it anywhere, and run `dist\OmarchyThemeSystem.exe` (needs the .NET 8
Desktop Runtime). Or build from source:

```powershell
git clone https://github.com/SameerJain/omarchy-theme-system-windows.git
cd omarchy-theme-system-windows
dotnet publish app\OmarchyThemeSystem.csproj -c Release -r win-x64 --self-contained false -o dist
dist\OmarchyThemeSystem.exe
```

The desktop shortcut uses `Ctrl+Alt+O` and targets the native GUI launcher, so
the app opens without a terminal window. For a source checkout, use
`Launch-Picker.vbs` or build the launcher with `dotnet publish`.
The picker’s **Update** button runs a fast-forward-only Git update for a clone,
or downloads the latest release zip for a release install, then relaunches the
app. It never overwrites machine-local restore data or logs.

Pushing a `v*` tag builds the launcher, packages it with the picker, scripts,
and themes, and publishes the zip as a GitHub Release.

![Omarchy Theme System for Windows picker](screenshots/picker.png)

Coordinated Omarchy-style theming across the whole PC. One theme switch updates
everything below. Palettes are Omarchy's own (`omacom/omarchy` quattro branch).
**24 themes, 72 real Omarchy wallpapers, 24 Obsidian snippets, 72 icons.**
Active now: **Tokyo Night**.

## Picker (graphical)
- Double-click `dist\OmarchyThemeSystem.exe`, or use the Desktop shortcut
  **Omarchy Theme System for Windows** (`Ctrl+Alt+O`), or run `Launch-Picker.vbs`
  from a source checkout.
```powershell
powershell -ExecutionPolicy Bypass -File "$HOME\omarchy-theme-system-windows\picker\OmarchyPicker.ps1"
```
Pick any theme (or **<< Normal** to put back your pre-Omarchy look), choose a
wallpaper with live preview, tick the apps, hit **Apply**.
Direct (no GUI):
```powershell
powershell -ExecutionPolicy Bypass -File "$HOME\omarchy-theme-system-windows\scripts\Set-OmarchyTheme.ps1" -Theme nord
powershell -ExecutionPolicy Bypass -File "$HOME\omarchy-theme-system-windows\scripts\Set-OmarchyTheme.ps1" -Theme nord -Apps terminal,vscode -Wallpaper keep
powershell -ExecutionPolicy Bypass -File "$HOME\omarchy-theme-system-windows\scripts\Set-OmarchyTheme.ps1" -Restore
powershell -ExecutionPolicy Bypass -File "$HOME\omarchy-theme-system-windows\scripts\Set-OmarchyTheme.ps1" -Restore -Apps flow,obsidian
```

## What gets themed (verified working, apply -> restore -> re-apply tested)
- **Windows Terminal** — scheme `Omarchy <Name>`, set as default.
- **VS Code** — `workbench.colorTheme` set to Omarchy's own choice per theme
  (name + extension from upstream `vscode.json`, 18 themes; the 6 without
  upstream art keep your current theme). Extensions auto-install on apply.
  No homemade chrome overrides — the extension themes the whole workbench.
  A leftover Omarchy override block from older applies is removed automatically
  (your own `colorCustomizations` keys are never touched).
- **Cursor** — same theme-name treatment as VS Code (it shares the settings format).
- **Windows** — dark/light mode, accent color, desktop wallpaper (Omarchy's own
  art from `wallpapers\<theme>\`, first file by name; 6 themes without Omarchy
  art keep your current wallpaper). `-Wallpaper <path|keep>` overrides.
- **Flow Launcher** — `Win11Dark`/`Win11Light` to match (stopped first so it
  can't revert the write, then restarted).
- **PowerToys** — theme locked to dark/light/system to match (was `system`).
- **PowerShell (5.1 + 7, incl. VS Code integrated)** — PSReadLine colors + prompt
  in theme green/accent. Idempotent block marked `# >>> Omarchy`.
- **Obsidian** — per-theme snippet `omarchy-<theme>.css` (24 total, rendered
  from Omarchy's official `obsidian.css.tpl` template), enabled
  automatically; base theme flips dark/light with the palette. Stopped first so
  it can't revert the write, then relaunched.
- **Browsers** — Chrome/Edge get Omarchy's toolbar tint via the
  `BrowserThemeColor` policy (theme's `chromium.theme`, else background;
  needs an admin run — `HKCU\SOFTWARE\Policies` is admin-owned — otherwise it
  skips with a hint). Dark/light mode follows the theme (skipped safely
  while running — close and re-apply).
- **Zen Browser** — writes a backed-up `userChrome.css` block that themes Zen's
  sidebars, tab strip, URL bar, toolbar, selection, and status panel. Restart
  Zen after applying so Firefox chrome reloads the stylesheet.
- **Firefox** — same backed-up `userChrome.css` block as Zen, for every
  Firefox profile. Restart Firefox after applying.
- **Alacritty** — writes `omarchy.toml` next to `alacritty.toml` and adds an
  `import` line (or asks you to add it if you already import other files).
- **WezTerm** — writes an `Omarchy` color scheme to `~/.config/wezterm/colors`.
  Set `config.color_scheme = 'Omarchy'` once; later applies update it live.
- **Discord** — generates a per-theme Vencord/BetterDiscord CSS theme when one
  of those theme directories exists, then enable it in Settings > Themes. With
  neither installed it stages the CSS under `integrations\discord\generated`,
  opens that folder, and links the Vencord and BetterDiscord downloads.
- **Starship** — `[palettes.omarchy]` generated from the palette, `palette`
  set at the top of the file where TOML reads it.
- **Console** — classic `cmd`/PS 5.1 palette slots recolored (slots 0/7 take
  background/foreground so text stays readable).
- **Desktop + folder icons** — generated per-theme folder/Recycle Bin/This PC icons.
- **lazygit** — generated theme from the palette. **btop** — Omarchy's own
  `btop.theme` per theme (18 upstream files; the 6 without upstream art keep
  the generated fallback).
- **bat + delta** — closest bundled syntax theme per Omarchy theme (verified names).
- **fzf + eza** — `FZF_DEFAULT_OPTS` / `EZA_COLORS` generated from the palette.
- **mintty (Git Bash)** — `~/.minttyrc` palette generated (only if you had none).
- **Neovim** — switches your installed `tokyonight.nvim` style
  (`tokyonight-night` dark / `tokyonight-day` light).
- **OpenCode TUI** — `cli.json` theme name + mode (closest documented built-in,
  e.g. `tokyonight`; see `opencode.ai/docs/themes`).
- **JetBrains IDEs** (CLion/GoLand/IntelliJ/PyCharm/RustRover/WebStorm) —
  editor scheme flips light/dark only (`Default`/`Darcula`); full chrome needs a
  theme plugin from the marketplace.
- **Rainmeter** — `Omarchy` skin (clock + date + accent bar), `Variables.inc`
  rewritten per theme.
- **Lively Wallpaper** — installed (`winget`, free/open-source) for animated
  wallpapers; static Omarchy art remains the default.
- **Tiling desktop** (GlazeWM + Zebar top bar, from
  [partham20/omarchy-windows](https://github.com/partham20/omarchy-windows)) —
  the bar and the window borders follow the theme. Tick **Tiling WM + bar**.
- **YASB** — not installed; a staged Tokyo Night config sits in `yasb/`.
- **glow / lazydocker** — follow the terminal palette already; nothing to set.

## Honest limits (Windows, not Linux)
No full File Explorer theming, native context-menu theming, or Hyprland-style
animations without hacky system patchers — not doing that to your PC. Apps
that hold settings in memory (Flow, Obsidian, Chrome/Edge) are stopped first
or skipped with a warning, never force-written while open. The Chrome/Edge
toolbar tint is a browser policy, so Apply asks Windows for admin once when the
color changes, and Chrome shows "Managed by your organization" while it's set
(`-Restore` removes it).

## Not auto-modified (by design)
Spotify theming needs Spicetify (installs hooks — ask first).
Notion/Slack remain plugin-only. Discord Nitro's two accent colors are
account/UI state, so the generated CSS route is opt-in and does not edit
Discord's private files.

## Restore data

The restore files `factory\baseline.json` and `factory\original.theme` are
machine-specific and intentionally ignored by Git. A fresh clone can apply
themes immediately; `-Restore` is available only after that machine has a
local baseline. If no baseline exists, the script stops with a clear message.

## Themes (24)
anduril-bluechip, catppuccin, catppuccin-latte, ethereal, everforest,
flexoki-light, gruvbox, hackerman, jade-horse, kanagawa, last-horizon, lumon,
lupine, matte-black, miasma, nord, retro-82, ristretto, rose-pine, solitude,
starship, tokyo-night, vantablack, white.

## Backups
Every touched file keeps a `.bak-omarchy` copy beside it. Delete them when happy.

## Layout
```
omarchy-theme-system-windows/
  themes/      24 x <theme>.json
  wallpapers/  18 themes x Omarchy art (72 files); 6 themes keep yours
  icons/       72 generated (folder/recycle/this-pc per theme)
  btop/        24 staged btop themes
  scripts/     Set-OmarchyTheme.ps1 (-Theme/-RestartApps/-Apps/-Restore/-Wallpaper)
  picker/      OmarchyPicker.ps1 (search, per-app toggles, wallpaper preview, log tail)
  tests/       Check-State.ps1 (prints live state for every app)
  factory/     local-only restore snapshots (not committed)
  yasb/        staged config + styles
  glazewm/     old staged config (superseded by vendor/omarchy-wm)
  vendor/             optional tiling WM dependency instructions
  upstream/    Omarchy's own per-theme files (btop, vscode, chromium, colors)
  logs/        per-run transcripts
  Launch-Picker.bat   README.md   LICENSE
  app/                # native WinExe launcher source
```

## Tiling desktop (Omarchy keys)
If installed from the optional `vendor/omarchy-wm` dependency, it runs at
sign-in from the Startup folder: GlazeWM (tiles windows, starts the Zebar top
bar) and `~/omarchy/omarchy.ahk` (Omarchy's app keys). Windows Snap is off and
the taskbar hides while the script runs.
- `Win+K` all keys. `Win+Space` Flow. `Win+Enter` terminal. `Win+Shift+B` Chrome.
- `Win+1..0` workspaces, `Win+Arrows` focus, `Win+Shift+Arrows` move, `Win+W` close,
  `Win+T` float, `Win+F` fullscreen.
- `Win+Shift+Space` shows/hides the Windows taskbar. `Win+Esc` power menu.
- Your own `Documents\AutoHotkey\shortcuts.ahk` keys (Alt+1..9, Ctrl+Alt+arrows,
  Win+Alt+Left/Right desktops) don't overlap and keep working.

To turn it off: quit GlazeWM and omarchy.ahk from the tray, delete
`GlazeWM.lnk` and `omarchy.ahk.lnk` from `shell:startup`, and switch Snap
windows back on in Settings > System > Multitasking. To update the optional
dependency, clone or pull it under `vendor/omarchy-wm`, read the diff, run its
`install.ps1 -SkipInstall`, then re-apply a theme with **Tiling WM + bar**
ticked.

## Omarchy hotkey note
`.lnk` hotkeys can't use Win, so the shortcut uses `Ctrl+Alt+O`.
For true `Win+Ctrl+Shift+Space`, use PowerToys Keyboard Manager
(already installed) to remap it to `Ctrl+Alt+O`.
