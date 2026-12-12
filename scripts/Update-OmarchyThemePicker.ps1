# Updates a checkout without touching machine-local theme state.
param([switch]$Restart)

$ErrorActionPreference = 'Stop'
$Root = Split-Path -Parent $PSScriptRoot
if (-not (Test-Path (Join-Path $Root '.git'))) {
  Write-Error "This copy was not installed from Git. Re-clone the public repository to update it."
  exit 1
}

git -C $Root pull --ff-only
if ($LASTEXITCODE -ne 0) { throw "Update stopped. Local changes or a non-fast-forward branch must be resolved manually." }
Write-Host "Omarchy Theme Picker Windows is up to date." -ForegroundColor Green
if ($Restart) { Start-Process powershell -ArgumentList '-NoProfile','-ExecutionPolicy','Bypass','-File',"$Root\picker\OmarchyPicker.ps1" }
