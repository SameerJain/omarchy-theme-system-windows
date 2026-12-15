# Sourced by scripts\Set-OmarchyTheme.ps1, which provides $T, $Restore, $O, $B and the helpers.
# ---------- Starship prompt palette ----------
try {
  $sp = "$env:USERPROFILE\.config\starship.toml"
  if (-not (Test-Path $sp)) { Write-Host "  Starship config not found, skipped" -ForegroundColor DarkGray }
  elseif ((Get-Content $sp -Raw) -match '(?m)^\[palettes\.(?!omarchy)|^palette\s*=\s*"(?!omarchy")') {
    Write-Host "  Starship has a custom palette, left alone" -ForegroundColor Yellow
  } else {
    Backup-File $sp
    $st = Get-Content $sp -Raw -Encoding UTF8
    $st = $st -replace '(?m)^palette\s*=\s*"omarchy"\r?\n?', ''
    # our block: the marker line, then only palette lines (older versions also had palette = inside it)
    $st = $st -replace '(?m)^# >>> Omarchy [^\r\n]*palette <<<\r?\n(?:(?:\[palettes\.omarchy\]|\w+ = "#[0-9A-Fa-f]{6}")\r?\n?)*', ''
    if ($Restore) {
      # put back the exact bytes we backed up, so restore is byte-identical
      if (Test-Path "$sp.bak-omarchy") { Copy-Item "$sp.bak-omarchy" $sp -Force; Write-Host "  Starship palette removed (original restored)" -ForegroundColor Green }
      else { ($st.TrimEnd() + "`r`n") | Set-Content $sp -Encoding UTF8; Write-Host "  Starship palette removed" -ForegroundColor Green }
    } else {
      $pal = @("# >>> Omarchy $($T.displayName) palette <<<", '[palettes.omarchy]',
        "cyan = `"$($T.brightCyan)`"", "blue = `"$($T.accent)`"", "magenta = `"$($T.brightMagenta)`"",
        "green = `"$($T.green)`"", "yellow = `"$($T.yellow)`"", "red = `"$($T.red)`"")
      # palette must sit above every [table], or TOML files it under the last one and starship ignores it
      ('palette = "omarchy"' + "`r`n" + $st.TrimEnd() + "`r`n" + ($pal -join "`r`n") + "`r`n") | Set-Content $sp -Encoding UTF8
      Write-Host "  Starship palette -> omarchy ($($T.displayName))" -ForegroundColor Green
    }
  }
} catch { Write-Warning "Starship failed: $_" }
