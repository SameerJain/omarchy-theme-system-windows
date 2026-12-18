# Omarchy Theme System for Windows — agent guide

PowerShell/WPF theme picker + applier. No third-party runtime dependency.
Themes use Omarchy's own folder format (`themes/<theme>/colors.toml`, ...).

## Layout

- `picker/OmarchyPicker.ps1` — the GUI picker.
- `scripts/Set-OmarchyTheme.ps1` — apply/restore entry point (`-Theme`, `-Apps`, `-Wallpaper`, `-Restore`); helpers in `Theme.ps1`/`Colors.ps1`.
- `integrations/<app>.ps1` — one file per app, run with `$T`, `$Restore`, `Backup-File`. `integrations/apps.json` lists labels, detection, order. Adding an app = new integration file + entry in apps.json + sample config in `tests/Test-ApplyRestore.ps1`.
- `themes/`, `templates/`, `icons/` — palettes, Omarchy app templates, generated icons.
- `app/` — native WinExe launcher (source). `factory/` — machine-local restore baseline, gitignored, never commit.
- `vendor/omarchy-wm/` — optional tiling-WM dependency, gitignored/local only.

## Build & test

```powershell
dotnet publish app\OmarchyThemeSystem.csproj -c Release -r win-x64 --self-contained true -p:PublishSingleFile=true -o dist
./tests/Test-Parse.ps1
./tests/Test-Themes.ps1
./tests/Test-ApplyRestore.ps1   # sandboxed apply twice, then restore must return originals
```

CI (`.github/workflows/tests.yml`) runs all three tests on Windows under both `powershell` and `pwsh`. Pushing a `v*` tag builds the release zip (`build-windows.yml`).

## Guardrails

- Never apply a theme to the real user profile while testing — use the sandboxed `Test-ApplyRestore.ps1`. Real applies only on the owner's explicit ask.
- `factory/baseline.json` and `*.bak-omarchy` are machine-local restore data; keep them out of commits and output.
- Apps that hold settings in memory (Flow, Obsidian, Discord) are stopped before writing, never force-written while open — keep that pattern for new integrations.
- `README.md` is the user-facing spec ("What gets themed", honest limits); update it with any integration or behavior change.
- Pushes to `main` and `v*` tags go out as-is — commit/push only when the owner asks.
