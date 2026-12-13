# Updates the app without touching machine-local theme state (factory\, logs\).
# Git clones fast-forward; release installs download the latest release zip.
# Prints one result line for the picker: "uptodate|<version>", "updated|<version>" or "error|<message>".
param([string]$ResultFile = '')

# Continue: under Stop, Windows PowerShell 5.1 turns git's progress on stderr into errors
$ErrorActionPreference = 'Continue'
$Root = Split-Path -Parent $PSScriptRoot
function Done($state, $text) {
  if ($ResultFile) { Set-Content $ResultFile "$state|$text" -Encoding UTF8 } else { Write-Host "$state|$text" }
  exit 0
}
$versionFile = Join-Path $Root 'VERSION'
$current = if (Test-Path $versionFile) { (Get-Content $versionFile -Raw).Trim().TrimStart('v') } else { '' }

try {
  if (Test-Path (Join-Path $Root '.git')) {
    if (-not (Get-Command git -ErrorAction SilentlyContinue)) { Done 'error' "This copy is a Git checkout, but Git isn't installed." }
    $branch = (git -C $Root rev-parse --abbrev-ref HEAD).Trim()
    git -C $Root fetch --quiet origin $branch 2>$null
    if ($LASTEXITCODE -ne 0) { Done 'error' "Couldn't reach GitHub. Check your internet connection and try again." }
    if ((git -C $Root rev-list --count "HEAD..origin/$branch").Trim() -eq '0') { Done 'uptodate' $current }
    git -C $Root merge --ff-only --quiet "origin/$branch" 2>$null
    if ($LASTEXITCODE -ne 0) {
      $edited = @(git -C $Root status --porcelain --untracked-files=no | ForEach-Object { $_.Substring(3) })
      if ($edited) { Done 'error' "An update is ready, but this folder has your own edits ($($edited -join ', ')). Commit or undo them, then update again." }
      Done 'error' "An update is ready, but this folder's branch has gone its own way. Run 'git pull' in $Root to sort it out."
    }
    $new = if (Test-Path $versionFile) { (Get-Content $versionFile -Raw).Trim().TrimStart('v') } else { 'latest' }
    Done 'updated' $new
  }

  [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
  try { $release = Invoke-RestMethod 'https://api.github.com/repos/SameerJain/omarchy-theme-system-windows/releases/latest' -Headers @{ 'User-Agent' = 'OmarchyThemeSystem' } -ErrorAction Stop }
  catch { Done 'error' "Couldn't reach GitHub. Check your internet connection and try again." }
  $latest = $release.tag_name.TrimStart('v')
  if ($current -eq $latest) { Done 'uptodate' $current }
  $asset = $release.assets | Where-Object { $_.name -eq 'OmarchyThemeSystem-win-x64.zip' } | Select-Object -First 1
  if (-not $asset) { Done 'error' "Version $latest is still being built. Try again in a few minutes." }
  $checksum = $release.assets | Where-Object { $_.name -eq 'OmarchyThemeSystem-win-x64.zip.sha256' } | Select-Object -First 1
  $tmp = Join-Path $env:TEMP "omarchy-update-$([guid]::NewGuid())"
  New-Item $tmp -ItemType Directory -ErrorAction Stop | Out-Null
  $zip = Join-Path $tmp 'update.zip'
  Invoke-WebRequest $asset.browser_download_url -OutFile $zip -UseBasicParsing -ErrorAction Stop
  if ($checksum) {
    $checksumFile = Join-Path $tmp 'update.sha256'
    Invoke-WebRequest $checksum.browser_download_url -OutFile $checksumFile -UseBasicParsing -ErrorAction Stop
    $expected = (Get-Content $checksumFile -Raw).Trim().Split()[0].ToLowerInvariant()
    if ($expected -ne (Get-FileHash $zip -Algorithm SHA256).Hash.ToLowerInvariant()) { Done 'error' "The download for $latest was damaged, so nothing was changed. Try again." }
  }
  Expand-Archive $zip $tmp -ErrorAction Stop
  # the running tray app locks its exe: move it aside so the new one can take its place
  $exe = Join-Path $Root 'dist\OmarchyThemeSystem.exe'
  if (Test-Path $exe) { Remove-Item "$exe.old" -Force -ErrorAction SilentlyContinue; Rename-Item $exe "$exe.old" -ErrorAction SilentlyContinue }
  # the zip holds no factory\ or logs\, so restore data and logs stay as they are
  Copy-Item (Join-Path $tmp 'OmarchyThemeSystem\*') $Root -Recurse -Force -ErrorAction Stop
  Set-Content $versionFile $latest -Encoding ASCII
  Remove-Item $tmp -Recurse -Force
  Done 'updated' $latest
} catch { Done 'error' "Update didn't finish: $($_.Exception.Message)" }
