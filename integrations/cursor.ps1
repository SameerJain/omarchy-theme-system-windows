# Sourced by scripts\Set-OmarchyTheme.ps1, which provides $T, $Restore, $O, $B and the helpers.
# ---------- Cursor editor (same engine as VS Code) ----------
try {
  $curPath = "$env:APPDATA\Cursor\User\settings.json"
  if (Test-Path $curPath) {
    Backup-File $curPath
    if ($Restore) {
      if ($O.PSObject.Properties['cursorTheme']) {
        Set-JsoncTheme $curPath $O.cursorTheme
        Write-Host "  Cursor -> $(if ($O.cursorTheme) { $O.cursorTheme } else { 'default theme' })" -ForegroundColor Green
      } else { Write-Host "  Cursor theme was not in this baseline, left as is" -ForegroundColor DarkGray }
    } elseif (Theme-ExtReady cursor) {
      # Same as VS Code: theme name only, the extension does the rest.
      Set-JsoncTheme $curPath $T.vscode.colorTheme
      Write-Host "  Cursor -> $($T.vscode.colorTheme)" -ForegroundColor Green
    }
  } else { Write-Host "  Cursor settings not found, skipped" -ForegroundColor DarkGray }
} catch { Write-Warning "Cursor failed: $_" }
