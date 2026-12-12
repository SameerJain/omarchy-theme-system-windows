# Sourced by scripts\Set-OmarchyTheme.ps1, which provides $T, $Restore, $O, $B and the helpers.
# ---------- Microsoft Office (follow the Windows light/dark mode) ----------
# Office has no custom colors, only Colorful/Dark Gray/Black/White/"Use system setting" (6).
# 6 makes Office follow the dark/light mode the Windows step sets. A Microsoft account can roam its own choice back.
try {
  $key = 'HKCU:\SOFTWARE\Microsoft\Office\16.0\Common'
  if (-not (Test-Path $key)) { Write-Host "  Microsoft Office not found, skipped" -ForegroundColor DarkGray }
  else {
    $want = if ($Restore) { Get-BaselineProp $O 'officeUiTheme' } else { 6 }
    if ($null -eq $want) { Remove-ItemProperty $key -Name 'UI Theme' -ErrorAction SilentlyContinue }
    else { Set-ItemProperty $key -Name 'UI Theme' -Value ([int]$want) -Type DWord }
    Write-Host "  Microsoft Office -> $(if ($Restore) { 'original theme' } else { 'follows Windows dark/light' }) (reopen Office apps)" -ForegroundColor Green
  }
} catch { Write-Warning "Microsoft Office failed: $_" }
