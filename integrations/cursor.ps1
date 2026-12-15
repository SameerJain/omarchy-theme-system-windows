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
      # same install as VS Code, with the Open VSX fallback (some themes are VS Code-marketplace-only)
      $ext = $T.vscode.extension
      if ($ext -and -not (Test-EditorExt cursor $ext) -and -not $env:OMARCHY_TEST) {
        if (-not (Install-EditorExt cursor $ext)) { Write-Host "  cursor ext '$ext' not auto-installed (run: cursor --install-extension $ext)" -ForegroundColor Yellow }
      }
      if (Theme-ExtReady cursor) {
        Set-JsoncTheme $curPath $T.vscode.colorTheme
        Write-Host "  Cursor -> $($T.vscode.colorTheme)" -ForegroundColor Green
      }
    }
  } else { Write-Host "  Cursor settings not found, skipped" -ForegroundColor DarkGray }
} catch { Write-Warning "Cursor failed: $_" }
