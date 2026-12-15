# Packages the published dist\OmarchyThemeSystem.exe as an MSIX for Store/sideload.
# Unsigned: Windows requires a certificate whose subject matches the manifest
# Publisher to install it, so pass -CertificatePath + -CertificatePassword once a
# code-signing certificate exists. Until then this fails with a clear message and
# the zip remains the supported download.
param([string]$CertificatePath = '', [string]$CertificatePassword = '')
$ErrorActionPreference = 'Stop'
$Root = Split-Path -Parent $PSScriptRoot
$dist = Join-Path $Root 'dist\OmarchyThemeSystem.exe'
if (-not (Test-Path $dist)) { throw "Run 'dotnet publish' first; $dist is missing." }
$version = (Get-Content (Join-Path $Root 'VERSION') -Raw).Trim().TrimStart('v')
$name = "OmarchyThemeSystem.App"
$publisher = 'CN=Omarchy Theme System for Windows'
$stage = Join-Path $env:TEMP "omarchy-msix-$([guid]::NewGuid().ToString('N'))"
New-Item "$stage\Assets" -ItemType Directory -Force | Out-Null
Copy-Item $dist "$stage\OmarchyThemeSystem.exe"
$manifest = @"
<?xml version="1.0" encoding="utf-8"?>
<Package xmlns="http://schemas.microsoft.com/appx/manifest/foundation/windows10" xmlns:desktop="http://schemas.microsoft.com/appx/manifest/desktop/windows10" xmlns:uap="http://schemas.microsoft.com/appx/manifest/uap/windows10" IgnorableNamespaces="desktop uap">
  <Identity Name="$name" Publisher="$publisher" Version="$version.0" ProcessorArchitecture="x64" />
  <Properties><DisplayName>Omarchy Theme System for Windows</DisplayName><PublisherDisplayName>Omarchy Theme System</PublisherDisplayName><Logo>Assets\Square150x150Logo.png</Logo></Properties>
  <Dependencies><TargetDeviceFamily Name="Windows.Desktop" MinVersion="10.0.17763.0" MaxVersionTested="10.0.26100.0" /></Dependencies>
  <Resources><Resource Language="x-generate" /></Resources>
  <Applications><Application Id="App" Executable="OmarchyThemeSystem.exe" EntryPoint="Windows.FullTrustApplication"><uap:VisualElements DisplayName="Omarchy Theme System" Description="Theme picker" BackgroundColor="transparent" Square150x150Logo="Assets\Square150x150Logo.png" Square44x44Logo="Assets\Square44x44Logo.png" /></Application></Applications>
  <Capabilities><rescap:Capability Name="runFullTrust"><rescap:ResCap xmlns:rescap="http://schemas.microsoft.com/appx/manifest/foundation/windows10/restrictedcapabilities" /></rescap:Capability></Capabilities>
</Package>
"@
[IO.File]::WriteAllText("$stage\AppxManifest.xml", $manifest, (New-Object Text.UTF8Encoding $false))
# placeholder logos (real ones belong in Assets\, drawn from app.ico)
foreach ($px in @(44, 150)) { Write-Host "Add Assets\Square${px}x${px}Logo.png before shipping (placeholder skipped)." -ForegroundColor Yellow }
$msix = Join-Path $Root "OmarchyThemeSystem-win-x64.msix"
& makeappx pack /d $stage /p $msix /nv
if ($CertificatePath) {
  if (-not (Test-Path $CertificatePath)) { throw "Certificate not found: $CertificatePath" }
  & signtool sign /fd SHA256 /a /f $CertificatePath /p $CertificatePassword $msix
  if ($LASTEXITCODE -ne 0) { throw "SignTool failed ($LASTEXITCODE)." }
  Write-Host "Signed MSIX -> $msix" -ForegroundColor Green
} else {
  Write-Host "Unsigned MSIX -> $msix (needs a code-signing certificate to install)" -ForegroundColor Yellow
}
