# Sourced by scripts\Set-OmarchyTheme.ps1, which provides $T, $Restore, $O, $B and the helpers.
# ---------- VS Code ----------
try {
  $vsPath = "$env:APPDATA\Code\User\settings.json"
  if (Test-Path $vsPath) {
    Backup-File $vsPath
    if ($Restore) {
      Set-JsoncTheme $vsPath $O.vscodeTheme
      Write-Host "  VS Code -> $(if ($O.vscodeTheme) { $O.vscodeTheme } else { 'default theme' })" -ForegroundColor Green
    } else {
    $ext = $T.vscode.extension
    if ($ext -and -not (Test-EditorExt code $ext) -and -not $env:OMARCHY_TEST) {
      if (-not (Install-EditorExt code $ext)) { Write-Host "  VS Code extension $ext unavailable" -ForegroundColor Yellow }
    }
    if (Theme-ExtReady code) {
      Set-JsoncTheme $vsPath $T.vscode.colorTheme
      Write-Host "  VS Code -> $($T.vscode.colorTheme)" -ForegroundColor Green
    }
    }
  } else { Write-Host "  VS Code settings not found, skipped" -ForegroundColor Yellow }
} catch { Write-Warning "VS Code failed: $_" }
