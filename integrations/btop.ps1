# Sourced by scripts\Set-OmarchyTheme.ps1, which provides $T, $Restore, $O, $B and the helpers.
# ---------- btop (staged omarchy-<theme>.theme + color_theme) ----------
try {
  # btop4win reads btop.conf and themes\ from its own folder, not ~/.config/btop
  $btExe = (Get-Command btop -ErrorAction SilentlyContinue).Source
  if ($btExe) { $tgt = (Get-Item $btExe).Target; if ($tgt) { $btExe = @($tgt)[0] } }
  $btConf = if ($btExe) { Join-Path (Split-Path $btExe -Parent) "btop.conf" } else { $null }
  if (-not $btConf -or -not (Test-Path $btConf)) { Write-Host "  btop config not found (run btop once to create it), skipped" -ForegroundColor DarkGray }
  else {
    $btThemes = Join-Path (Split-Path $btConf -Parent) "themes"
    $cl = [IO.File]::ReadAllText($btConf)
    if ($Restore) {
      $orig = 'color_theme = "Default"'
      if (Test-Path "$btConf.bak-omarchy") { $hit = Select-String -Path "$btConf.bak-omarchy" -Pattern '^color_theme\s*=' | Select-Object -First 1; if ($hit) { $orig = $hit.Line } }
      Remove-Item (Join-Path $btThemes "omarchy-*.theme") -Force -ErrorAction SilentlyContinue
      $line = $orig
    } else {
      # the theme's own btop.theme, else Omarchy's template filled from the palette
      $staged = Join-Path $ThemeDir 'btop.theme'
      $btText = if (Test-Path $staged) { [IO.File]::ReadAllText($staged) } else { Render-Template 'btop.theme.tpl' }
      Backup-File $btConf
      New-Item $btThemes -ItemType Directory -Force | Out-Null
      [IO.File]::WriteAllText((Join-Path (Convert-Path $btThemes) "omarchy-$Theme.theme"), $btText, (New-Object Text.UTF8Encoding $false))
      $line = "color_theme = `"omarchy-$Theme`""
    }
    if ($line) {
      # only the theme line changes; btop owns the rest of the file
      [IO.File]::WriteAllText($btConf, ($cl -replace '(?m)^color_theme\s*=.*$', $line), (New-Object Text.UTF8Encoding $false))
      Write-Host "  btop -> $line" -ForegroundColor Green
    }
  }
} catch { Write-Warning "btop failed: $_" }
