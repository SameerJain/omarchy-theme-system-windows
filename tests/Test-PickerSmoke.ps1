# Opens the WPF picker in -SmokeTest mode and checks it exits cleanly.
# Bounded child process like Test-ApplyRestore, so a hung window fails instead of hanging CI.
$ErrorActionPreference = 'Stop'
$Root = Split-Path -Parent $PSScriptRoot
$result = Join-Path $env:TEMP 'omarchy-picker-smoke.txt'
Remove-Item $result -Force -ErrorAction SilentlyContinue
$p = Start-Process (Get-Process -Id $PID).Path -PassThru -NoNewWindow `
  -ArgumentList (@('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$(Join-Path $Root 'picker\OmarchyPicker.ps1')`"", '-SmokeTest'))
$done = $p.WaitForExit(60000)
if (-not $done) { Stop-Process -Id $p.Id -Force -ErrorAction SilentlyContinue; throw 'Picker smoke test hung for over a minute.' }
if (-not (Test-Path $result)) { throw 'Picker smoke test did not report success.' }
Remove-Item $result -Force -ErrorAction SilentlyContinue
Write-Host 'Picker smoke test passed.' -ForegroundColor Green
