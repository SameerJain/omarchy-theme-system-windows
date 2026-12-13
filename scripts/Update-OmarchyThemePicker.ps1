# Updates a checkout without touching machine-local theme state.
# Git clones fast-forward; release installs download the latest release zip.
param([switch]$Restart)

$ErrorActionPreference = 'Stop'
$Root = Split-Path -Parent $PSScriptRoot
# the picker closes before this runs, so a failure needs its own window to be seen
trap {
  Add-Type -AssemblyName PresentationFramework
  [void][Windows.MessageBox]::Show("Update failed: $_", 'Omarchy Theme System for Windows')
  exit 1
}

if (Test-Path (Join-Path $Root '.git')) {
  git -C $Root pull --ff-only
  if ($LASTEXITCODE -ne 0) { throw "Update stopped. Local changes or a non-fast-forward branch must be resolved manually." }
} else {
  [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
  $release = Invoke-RestMethod 'https://api.github.com/repos/SameerJain/omarchy-theme-system-windows/releases/latest' -Headers @{ 'User-Agent' = 'OmarchyThemeSystem' }
  $versionFile = Join-Path $Root 'VERSION'
  $current = if (Test-Path $versionFile) { (Get-Content $versionFile -Raw).Trim() } else { '' }
  if ($current -ne $release.tag_name) {
    $asset = $release.assets | Where-Object { $_.name -eq 'OmarchyThemeSystem-win-x64.zip' } | Select-Object -First 1
    if (-not $asset) { throw "Release $($release.tag_name) has no Windows zip." }
    $checksum = $release.assets | Where-Object { $_.name -eq 'OmarchyThemeSystem-win-x64.zip.sha256' } | Select-Object -First 1
    $tmp = Join-Path $env:TEMP "omarchy-update-$([guid]::NewGuid())"
    New-Item $tmp -ItemType Directory | Out-Null
    $zip = Join-Path $tmp 'update.zip'
    Invoke-WebRequest $asset.browser_download_url -OutFile $zip -UseBasicParsing
    if ($checksum) {
      $checksumFile = Join-Path $tmp 'update.sha256'
      Invoke-WebRequest $checksum.browser_download_url -OutFile $checksumFile -UseBasicParsing
      $expected = (Get-Content $checksumFile -Raw).Trim().Split()[0].ToLowerInvariant()
      if ($expected -ne (Get-FileHash $zip -Algorithm SHA256).Hash.ToLowerInvariant()) { throw 'Release checksum verification failed.' }
    }
    Expand-Archive $zip $tmp
    # the zip holds no factory\ or logs\, so restore data and logs stay as they are
    Copy-Item (Join-Path $tmp 'OmarchyThemeSystem\*') $Root -Recurse -Force
    Set-Content $versionFile $release.tag_name -Encoding ASCII
    Remove-Item $tmp -Recurse -Force
  }
}
Write-Host "Omarchy Theme System for Windows is up to date." -ForegroundColor Green
if ($Restart) { Start-Process powershell -ArgumentList '-NoProfile','-ExecutionPolicy','Bypass','-File',"$Root\picker\OmarchyPicker.ps1" }
