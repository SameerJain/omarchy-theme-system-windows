# Omarchy Theme System for Windows

Match your Windows desktop, terminal, editor and other apps with one theme.
Choose from **88 themes and 180 wallpapers**, or import a theme from GitHub.

**[Download the Windows x64 installer](https://github.com/SameerJain/omarchy-theme-system-windows/releases/latest/download/OmarchyThemeSystem-Setup.exe)** · [Release notes](https://github.com/SameerJain/omarchy-theme-system-windows/releases/latest)

Open the installer to launch the picker. No admin rights required. The installer
is unsigned, so Windows may show a SmartScreen warning.

## Apply a theme

1. Open Omarchy from Start or press **Ctrl+Alt+O**.
2. Search for a theme and preview its wallpaper, Terminal and VS Code colors.
3. Select the apps to change and click **Apply theme**. Check **App status** for failures or restart instructions.

Star themes with **Favorite**. Open **Favorites** to pick a random favorite,
or use the tray menu to switch themes daily. **History** recalls the last 20 changes.

## Import from GitHub

Open **Install theme**, paste a trusted GitHub repository or theme folder URL,
then click **Install**. Find it under **Non-Omarchy**. Use **Manage** to update or remove it.

Themes can install editor extensions and run Lua code in Neovim. Check the source first.

## What gets themed

Windows colors, wallpaper and icons, plus apps such as Terminal, VS Code,
Cursor, Chrome, Firefox, Obsidian and Spotify. Some apps need a restart.
Chrome may show “Managed by your organization” while its color policy is active.
File Explorer and context menus keep their native styling.

[All supported apps and limitations](https://github.com/SameerJain/omarchy-theme-system-windows/blob/main/docs/reference.md#what-gets-themed) · [Themes, build instructions and CLI](https://github.com/SameerJain/omarchy-theme-system-windows/blob/main/docs/reference.md)

## Update or undo

- **Update** checks the download’s SHA-256. Restart the tray app afterward. Back up edited themes before upgrading from 2.0.
- **Undo last change** reverts the apps that changed successfully. If it fails, retry before applying another theme.
- **Restore originals** returns to your pre-Omarchy settings. Keep the `factory` folder and `.bak-omarchy` files.
