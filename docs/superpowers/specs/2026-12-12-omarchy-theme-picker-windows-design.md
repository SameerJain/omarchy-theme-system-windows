# Omarchy Theme System for Windows

## Intent

Turn the existing Omarchy-inspired Windows theming utility into a portable,
public project named **Omarchy Theme System for Windows**. It should make one
theme choice feel coherent across Windows, terminals, editors, launchers,
browsers, shells, bars, and other common desktop apps.

## Goals

- Keep the current `Ctrl+Alt+O` launcher and no-runtime-dependency approach.
- Make themes self-contained and portable for a fresh clone.
- Use Omarchy's semantic palette, preview-first picker, and per-app theme-file
  model as the design reference.
- Add safe, detected integrations for common apps even when they are not
  installed on the author's machine.
- Keep unsupported or invasive integrations opt-in and clearly labeled.

## Non-goals

- Replacing Windows shell files or patching Explorer.
- Editing Discord's private client storage as if it were a supported API.
- Installing third-party client mods, Spicetify, or marketplace plugins
  without an explicit opt-in.

## Approaches

1. Keep the current scattered JSON/folder layout and add more conditionals.
   This is the smallest short-term diff but makes public theme authoring and
   app support harder to maintain.
2. Move to Omarchy-style self-contained theme folders and generate compatible
   per-app outputs from one semantic palette. This is the recommended path:
   it removes duplication while preserving the existing PowerShell engine.
3. Rebuild the picker as Electron or a web app. It would make richer UI easier,
   but adds a runtime and packaging burden that does not help the theming core.

## Design

Use approach 2. Each theme owns its palette, mode, preview, optional wallpaper
and app overrides. The applier reads that package and applies only integrations
that are detected and selected. The picker shows a preview, theme metadata,
app availability, and an explicit capability note for each integration.

Common-app support will be capability-driven rather than machine-driven:
Windows Terminal, PowerShell, VS Code, Cursor, JetBrains, Windows, Chrome,
Edge, Firefox, Flow Launcher, PowerToys Run, Obsidian, Discord, Slack,
Notion, Docker Desktop, GitHub Desktop, Windows Terminal, WezTerm, Alacritty,
Kitty, Starship, Neovim, Helix, lazygit, btop, bat, delta, fzf, eza,
Rainmeter, YASB, GlazeWM, and common Chromium web apps will be represented
when there is a stable local setting or a clearly marked plugin/theme route.

Discord Nitro colors and other account-owned settings will be exposed as
manual/plugin guidance until a stable supported write path exists. An optional
Vencord plugin can be developed separately to apply CSS variables from the
selected Omarchy palette.

## Success criteria

- A fresh clone launches from any path and does not contain personal state.
- The picker keeps `Ctrl+Alt+O`, previews themes before applying, and clearly
  distinguishes installed, available, and unsupported integrations.
- Theme application remains idempotent and restore failures are explicit.
- PowerShell parse checks and focused state tests pass.
- The public GitHub repository contains only release files and is cloneable.
