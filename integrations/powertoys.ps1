# Sourced by scripts\Set-OmarchyTheme.ps1, which provides $T, $Restore, $O, $B and the helpers.
# ---------- PowerToys (lock dark to match Omarchy dark themes) ----------
try {
  $ptPath = "$env:LOCALAPPDATA\Microsoft\PowerToys\settings.json"
  if (-not (Test-Path $ptPath)) { Write-Host "  PowerToys settings not found, skipped" -ForegroundColor DarkGray }
  else {
    $ptRaw = Get-Content $ptPath -Raw -Encoding UTF8
    if ([string]::IsNullOrWhiteSpace($ptRaw)) {
      Write-Host "  PowerToys settings empty (PowerToys will regenerate it on next launch), skipped" -ForegroundColor Yellow
    } else {
      $pt = $ptRaw | ConvertFrom-Json
      $want = "dark"
      if ($T.windows.personalizeAppsLight -eq 1) { $want = "light" }
      if ($Restore) {
        if (Test-Path "$ptPath.bak-omarchy") { Copy-Item "$ptPath.bak-omarchy" $ptPath -Force; Write-Host "  PowerToys theme -> original (restored)" -ForegroundColor Green; return }
        $want = $O.powertoysTheme
      }
      $cur = $null; try { $cur = $pt.theme } catch {}
      if ($cur -ne $want) {
        Backup-File $ptPath
        $pt | Add-Member -NotePropertyName theme -NotePropertyValue $want -Force
        $out = $pt | ConvertTo-Json -Depth 20
        [IO.File]::WriteAllText($ptPath, $out, (New-Object Text.UTF8Encoding $false))
        Write-Host "  PowerToys theme -> $want" -ForegroundColor Green
      } else { Write-Host "  PowerToys theme already $want" -ForegroundColor DarkGray }
    }
  }
} catch { Write-Warning "PowerToys failed: $_" }
