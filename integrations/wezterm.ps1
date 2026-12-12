# Sourced by scripts\Set-OmarchyTheme.ps1, which provides $T, $Restore, $O, $B and the helpers.
# ---------- WezTerm (Omarchy color scheme file) ----------
$ansi = @($T.black, $T.red, $T.green, $T.yellow, $T.blue, $T.magenta, $T.cyan, $T.white)
$brights = @($T.brightBlack, $T.brightRed, $T.brightGreen, $T.brightYellow, $T.brightBlue, $T.brightMagenta, $T.brightCyan, $T.brightWhite)
$utf8 = New-Object Text.UTF8Encoding $false
try {
  $wezDir = "$env:USERPROFILE\.config\wezterm"; $wezScheme = Join-Path $wezDir 'colors\Omarchy.toml'
  if (-not ((Test-Path $wezDir) -or (Test-Path "$env:USERPROFILE\.wezterm.lua"))) { Write-Host "  WezTerm not found, skipped" -ForegroundColor DarkGray }
  elseif ($Restore) {
    Write-Host "  WezTerm: set color_scheme in your wezterm.lua back to your own (Omarchy scheme file left in place)" -ForegroundColor Yellow
  } else {
    New-Item (Split-Path $wezScheme) -ItemType Directory -Force | Out-Null
    $toml = @("# created by Omarchy for Windows: $($T.displayName)", '[colors]',
      "foreground = `"$($T.foreground)`"", "background = `"$($T.background)`"",
      "cursor_bg = `"$($T.cursor)`"", "cursor_border = `"$($T.cursor)`"", "cursor_fg = `"$($T.background)`"",
      "selection_bg = `"$($T.selectionBackground)`"", "selection_fg = `"$($T.selectionForeground)`"",
      ('ansi = [' + (($ansi | ForEach-Object { "`"$_`"" }) -join ', ') + ']'),
      ('brights = [' + (($brights | ForEach-Object { "`"$_`"" }) -join ', ') + ']'),
      '[metadata]', 'name = "Omarchy"')
    [IO.File]::WriteAllLines($wezScheme, [string[]]$toml, $utf8)
    Write-Host "  WezTerm -> $($T.displayName) scheme 'Omarchy' (set config.color_scheme = 'Omarchy' once; it reloads on change)" -ForegroundColor Green
  }
} catch { Write-Warning "WezTerm failed: $_" }
