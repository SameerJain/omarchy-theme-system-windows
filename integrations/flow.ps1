# Sourced by scripts\Set-OmarchyTheme.ps1, which provides $T, $Restore, $O, $B and the helpers.
# ---------- Flow Launcher ----------
try {
  $flPath = "$env:APPDATA\FlowLauncher\Settings\Settings.json"
  if (Test-Path $flPath) {
    $wantTheme = if ($Restore) { $O.flowLauncherTheme } else { $T.flowLauncher.theme }
    $curTheme = try { (Get-Content $flPath -Raw | ConvertFrom-Json).Theme } catch { $null }
    if ($curTheme -eq $wantTheme) {
      Write-Host "  Flow Launcher -> $wantTheme (already set)" -ForegroundColor DarkGray
    } else {
    Backup-File $flPath
    # a running Flow writes its in-memory settings back over ours, so stop it first (no documents to lose)
    $flProc = Get-Process Flow.Launcher -ErrorAction SilentlyContinue | Select-Object -First 1
    $flExe = $null; if ($flProc) { $flExe = $flProc.Path; $flProc | Stop-Process -Force -PassThru | Wait-Process -Timeout 2 -ErrorAction SilentlyContinue }
    $fl = Get-Content $flPath -Raw | ConvertFrom-Json
    $fl.Theme = $wantTheme
    $fl | ConvertTo-Json -Depth 20 | Set-Content $flPath -Encoding UTF8
    if ($flExe) { Start-Process $flExe }
    Write-Host "  Flow Launcher -> $($fl.Theme)" -ForegroundColor Green
    }
  }
} catch { Write-Warning "Flow Launcher failed: $_" }
