# Omarchy Theme System for Windows — agent guide

Rust/egui theme picker + applier. No third-party runtime dependency.
Themes use Omarchy's own folder format (`themes/<theme>/colors.toml`, ...).

## Layout

- `native/src/` contains the picker, tray, theme loader, updater and integrations. The app manifest is `integrations/apps.json`. Add fixture coverage when adding an integration.
- `themes/`, `templates/`, `icons/` — palettes, Omarchy app templates, generated icons.
- `picker/OmarchyPicker.ps1` — stub that lets a 1.x picker reopen into the Rust app after updating.
- `app/` — Windows icon. `factory/` — machine-local restore baseline, gitignored, never commit.
- `vendor/omarchy-wm/` — optional tiling-WM dependency, gitignored/local only.

## Build & test

```powershell
cargo test --locked --release --manifest-path native/Cargo.toml
cargo build --locked --release --manifest-path native/Cargo.toml
./tests/Test-Parse.ps1
./tests/Test-ApplyRestore.ps1   # sandboxed apply twice, then restore must return originals
```

CI runs the native suite and sandbox on Windows and parses the remaining scripts with both PowerShell versions. The theme palette and contrast checks are in the Rust tests. Pushing a `v*` tag builds the release zip (`build-windows.yml`).

## Guardrails

- Never apply a theme to the real user profile while testing — use the sandboxed `Test-ApplyRestore.ps1`. Real applies only on the owner's explicit ask.
- `factory/baseline.json` and `*.bak-omarchy` are machine-local restore data; keep them out of commits and output.
- Apps that hold settings in memory (Flow, Obsidian, Discord) are stopped before writing, never force-written while open — keep that pattern for new integrations.
- `README.md` is the user-facing spec ("What gets themed", honest limits); update it with any integration or behavior change.
- Pushes to `main` and `v*` tags go out as-is — commit/push only when the owner asks.
