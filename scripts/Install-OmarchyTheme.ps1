# Installs a community Omarchy theme from its GitHub URL, like omarchy-theme-install on Linux.
# Usage: Install-OmarchyTheme.ps1 -Url https://github.com/someone/omarchy-forest-theme
param([Parameter(Mandatory)][string]$Url)

$ErrorActionPreference = 'Stop'
$Root = Split-Path -Parent $PSScriptRoot
if ($Url -notmatch '^https://github\.com/([^/]+)/([^/#?]+?)(\.git)?/?$') { throw "Expected a GitHub repository URL, like https://github.com/owner/omarchy-name-theme" }
$owner = $Matches[1]; $repo = $Matches[2]
# same naming as Omarchy: omarchy-forest-theme -> forest
$name = ($repo -replace '^omarchy-', '' -replace '-theme$', '' -replace '\.theme$', '').ToLower()
$tmp = Join-Path ([IO.Path]::GetTempPath()) "omarchy-theme-$([guid]::NewGuid().ToString('N'))"
New-Item $tmp -ItemType Directory | Out-Null
try {
  [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
  $zip = Join-Path $tmp 'theme.zip'
  # PS 5.1's Invoke-WebRequest intermittently EOFs on GitHub's codeload redirects; curl ships with Windows 11
  if (Get-Command curl.exe -ErrorAction SilentlyContinue) {
    & curl.exe -fsSL -o $zip "https://github.com/$owner/$repo/archive/HEAD.zip"
    if ($LASTEXITCODE -ne 0) { throw "Download failed for https://github.com/$owner/$repo" }
  } else {
    Invoke-WebRequest "https://github.com/$owner/$repo/archive/HEAD.zip" -OutFile $zip -UseBasicParsing
  }
  Expand-Archive $zip (Join-Path $tmp 'x')
  $colors = Get-ChildItem (Join-Path $tmp 'x') -Recurse -Filter colors.toml | Sort-Object { $_.FullName.Length } | Select-Object -First 1
  if (-not $colors) { throw "No colors.toml in that repository, so it isn't an Omarchy theme." }
  $dest = Join-Path $Root "themes\$name"
  if (Test-Path $dest) { Remove-Item $dest -Recurse -Force }
  Copy-Item $colors.Directory.FullName $dest -Recurse
  # URL-installed themes land in the Non-Omarchy section, credited to their repo
  $winFile = Join-Path $dest 'windows.json'
  $win = if (Test-Path $winFile) { Get-Content $winFile -Raw | ConvertFrom-Json } else { [pscustomobject]@{} }
  $win | Add-Member -NotePropertyName section -NotePropertyValue 'non-omarchy' -Force
  $win | Add-Member -NotePropertyName source -NotePropertyValue $Url -Force
  $win | ConvertTo-Json | Set-Content $winFile -Encoding UTF8
  . (Join-Path $PSScriptRoot 'Theme.ps1')
  $t = Import-OmarchyTheme $dest
  Write-Host "Installed $($t.displayName) -> $dest" -ForegroundColor Green
} finally { Remove-Item $tmp -Recurse -Force -ErrorAction SilentlyContinue }
