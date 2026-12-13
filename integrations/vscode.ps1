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
    # Omarchy upstream sets only the theme name and installs its extension, which themes the whole workbench.
    $ext = $T.vscode.extension
    # only when missing: the CLI takes seconds even when there is nothing to do
    if ($ext -and -not (Test-EditorExt code $ext) -and -not $env:OMARCHY_TEST) {
      try {
        $codeCmd = (Get-Command code -ErrorAction SilentlyContinue).Source
        # collect first: piping into Select-Object -First stops the installer half way
        if ($codeCmd) { $out = @(& $codeCmd --install-extension $ext 2>&1); Write-Host "  VS Code ext: $($out[-1])" -ForegroundColor DarkGray }
        else { Write-Host "  VS Code ext '$ext' not auto-installed (run: code --install-extension $ext)" -ForegroundColor Yellow }
      } catch { Write-Host "  VS Code ext install skipped: $_" -ForegroundColor Yellow }
    }
    if (Theme-ExtReady code) {
      Set-JsoncTheme $vsPath $T.vscode.colorTheme
      Write-Host "  VS Code -> $($T.vscode.colorTheme)" -ForegroundColor Green
    }
    }
  } else { Write-Host "  VS Code settings not found, skipped" -ForegroundColor Yellow }
} catch { Write-Warning "VS Code failed: $_" }
