# Sourced by scripts\Set-OmarchyTheme.ps1, which provides $T, $Restore, $O, $B and the helpers.
# ---------- Discord (Vencord/BetterDiscord CSS theme) ----------
try {
  $discordDirs = @("$env:APPDATA\Vencord\themes", "$env:APPDATA\BetterDiscord\themes") | Where-Object { Test-Path $_ }
  $staged = -not $discordDirs
  if ($staged) { $discordDirs = @(Join-Path $Root 'integrations\discord\generated'); New-Item $discordDirs[0] -ItemType Directory -Force | Out-Null }
  foreach ($dir in $discordDirs) {
    $cssPath = Join-Path $dir "omarchy-$Theme.css"
    if ($Restore) { Remove-Item (Join-Path $dir 'omarchy-*.css') -Force -ErrorAction SilentlyContinue; continue }
    $css = @("/* Omarchy Theme System for Windows: $($T.displayName) */",
      ":root { --omarchy-bg: $($T.background); --omarchy-bg-dark: $($T.backgroundDark); --omarchy-fg: $($T.foregroundBright); --omarchy-muted: $($T.brightBlack); --omarchy-accent: $($T.accent); --omarchy-selection: $($T.selectionBackground); --background-primary: var(--omarchy-bg); --background-secondary: var(--omarchy-bg-dark); --background-tertiary: var(--omarchy-bg-dark); --background-floating: var(--omarchy-bg-dark); --background-modifier-hover: var(--omarchy-selection); --background-modifier-selected: var(--omarchy-selection); --brand-experiment: var(--omarchy-accent); --brand-experiment-560: var(--omarchy-accent); --text-normal: var(--omarchy-fg); --text-muted: var(--omarchy-muted); --interactive-normal: var(--omarchy-fg); --interactive-active: var(--omarchy-accent); --header-primary: var(--omarchy-fg); --header-secondary: var(--omarchy-muted); }")
    [IO.File]::WriteAllLines($cssPath, [string[]]$css)
    Write-Host "  Discord theme plugin -> $cssPath" -ForegroundColor Green
  }
  if ($staged -and -not $Restore) {
    Write-Host "  Discord: install Vencord (https://vencord.dev/download) or BetterDiscord (https://betterdiscord.app), re-apply, then enable omarchy-$Theme in Settings > Themes" -ForegroundColor Yellow
    # only when Discord was ticked on purpose, so a plain -Apps all run doesn't pop a window
    if ($AppSet -contains 'discord') { Start-Process explorer.exe $discordDirs[0] }
  } elseif (-not $Restore) { Write-Host "  Discord: enable omarchy-$Theme in Settings > Themes" -ForegroundColor Yellow }
} catch { Write-Warning "Discord theme plugin failed: $_" }
