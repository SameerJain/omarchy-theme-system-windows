# Sourced by scripts\Set-OmarchyTheme.ps1, which provides $T, $Restore, $O, $B and the helpers.
# ---------- Rainmeter (Omarchy skin, rewritten per theme) ----------
try {
  $rmExe = "C:\Program Files\Rainmeter\Rainmeter.exe"
  if (-not (Test-Path $rmExe)) { try { $rmExe = (Get-Command Rainmeter.exe -ErrorAction Stop).Source } catch { $rmExe = $null } }
  $skinDir = "$env:USERPROFILE\Documents\Rainmeter\Skins\Omarchy"
  if ($Restore) {
    if (Get-Process Rainmeter -ErrorAction SilentlyContinue) { & $rmExe "!DeactivateConfig" "Omarchy" }
    Write-Host "  Rainmeter Omarchy skin -> deactivated" -ForegroundColor Green
  } elseif (-not $rmExe) {
    Write-Host "  Rainmeter not found, skipped (skin stays staged in omarchy-windows\rainmeter\)" -ForegroundColor DarkGray
  } else {
    New-Item $skinDir -ItemType Directory -Force | Out-Null
    # Rainmeter colors have no #
    @("; created by Omarchy for Windows - $($T.displayName): clock + date + accent bar",
      "[Rainmeter]", "Update=1000", "AccurateText=1",
      "[Variables]", "Accent=$($T.accent.TrimStart('#'))", "Fg=$($T.foreground.TrimStart('#'))", "FgBright=$($T.foregroundBright.TrimStart('#'))",
      "[MeasureTime]", "Measure=Time", "Format=%H:%M",
      "[MeasureDate]", "Measure=Time", "Format=%A, %d %B",
      "[Bar]", "Meter=Shape", "Shape=Rectangle 0,0,200,4,2 | Fill Color #Accent# | StrokeWidth 0",
      "[Clock]", "Meter=String", "MeasureName=MeasureTime", "X=0", "Y=8", "FontFace=JetBrainsMono Nerd Font",
      "FontColor=#FgBright#", "FontSize=42", "FontWeight=600", "AntiAlias=1", "Text=%1",
      "[Date]", "Meter=String", "MeasureName=MeasureDate", "X=0", "Y=0R", "FontFace=JetBrainsMono Nerd Font",
      "FontColor=#Fg#", "FontSize=13", "AntiAlias=1", "Text=%1") -join "`r`n" |
      Set-Content (Join-Path $skinDir "Omarchy.ini") -Encoding Unicode
    # commands only reach a running Rainmeter
    if (-not (Get-Process Rainmeter -ErrorAction SilentlyContinue)) { Start-Process $rmExe; Start-Sleep -Seconds 3 }
    # Rainmeter only sees a new skin folder after a refresh, so refresh first, then switch it on
    & $rmExe "!RefreshApp"
    Start-Sleep -Seconds 2
    & $rmExe "!ActivateConfig" "Omarchy" "Omarchy.ini"
    & $rmExe "!Refresh" "Omarchy"
    Write-Host "  Rainmeter -> Omarchy skin ($($T.displayName))" -ForegroundColor Green
  }
} catch { Write-Warning "Rainmeter failed: $_" }
