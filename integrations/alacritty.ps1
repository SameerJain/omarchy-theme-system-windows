# Sourced by scripts\Set-OmarchyTheme.ps1, which provides $T, $Restore, $O, $B and the helpers.
# ---------- Alacritty (imported omarchy.toml palette) ----------
$ansi = @($T.black, $T.red, $T.green, $T.yellow, $T.blue, $T.magenta, $T.cyan, $T.white)
$brights = @($T.brightBlack, $T.brightRed, $T.brightGreen, $T.brightYellow, $T.brightBlue, $T.brightMagenta, $T.brightCyan, $T.brightWhite)
$utf8 = New-Object Text.UTF8Encoding $false
try {
  $alaDir = "$env:APPDATA\alacritty"; $alaCfg = Join-Path $alaDir 'alacritty.toml'; $alaTheme = Join-Path $alaDir 'omarchy.toml'
  $importLine = 'import = ["omarchy.toml"] # Omarchy'
  if (-not (Test-Path $alaDir)) { Write-Host "  Alacritty not found, skipped" -ForegroundColor DarkGray }
  elseif ($Restore) {
    if (Test-Path $alaCfg) { [IO.File]::WriteAllText($alaCfg, ([IO.File]::ReadAllText($alaCfg) -replace '(?m)^import = \["omarchy\.toml"\] # Omarchy\r?\n?', ''), $utf8) }
    Remove-Item $alaTheme -Force -ErrorAction SilentlyContinue
    Write-Host "  Alacritty -> Omarchy colors removed" -ForegroundColor Green
  } else {
    $names = 'black','red','green','yellow','blue','magenta','cyan','white'
    $toml = @("# created by Omarchy for Windows: $($T.displayName)",
      '[colors.primary]', "background = `"$($T.background)`"", "foreground = `"$($T.foreground)`"",
      '[colors.cursor]', "text = `"$($T.background)`"", "cursor = `"$($T.cursor)`"",
      '[colors.selection]', "text = `"$($T.selectionForeground)`"", "background = `"$($T.selectionBackground)`"", '[colors.normal]')
    for ($i = 0; $i -lt 8; $i++) { $toml += "$($names[$i]) = `"$($ansi[$i])`"" }
    $toml += '[colors.bright]'
    for ($i = 0; $i -lt 8; $i++) { $toml += "$($names[$i]) = `"$($brights[$i])`"" }
    [IO.File]::WriteAllLines($alaTheme, [string[]]$toml, $utf8)
    $cfg = if (Test-Path $alaCfg) { [IO.File]::ReadAllText($alaCfg) } else { '' }
    if ($cfg -match 'omarchy\.toml') { }
    elseif ($cfg -match '(?m)^\s*import\s*=') { Write-Host "  Alacritty: add `"omarchy.toml`" to your existing import list" -ForegroundColor Yellow }
    else { Backup-File $alaCfg; [IO.File]::WriteAllText($alaCfg, ($importLine + "`r`n" + $cfg), $utf8) }
    Write-Host "  Alacritty -> $($T.displayName) ($alaTheme)" -ForegroundColor Green
  }
} catch { Write-Warning "Alacritty failed: $_" }
