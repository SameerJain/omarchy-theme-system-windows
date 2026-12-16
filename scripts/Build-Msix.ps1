# Build a full-trust desktop package. Signing requires a publisher certificate.
param([string]$CertificatePath = '', [string]$CertificatePassword = '')
$ErrorActionPreference = 'Stop'
$Root = Split-Path -Parent $PSScriptRoot
$dist = Join-Path $Root 'dist\OmarchyThemeSystem.exe'
if (-not (Test-Path $dist)) { throw "Run 'dotnet publish' first; $dist is missing." }
$version = (Get-Content (Join-Path $Root 'VERSION') -Raw).Trim().TrimStart('v')
$publisher = 'CN=Omarchy Theme System for Windows'
if ($CertificatePath) {
  $cert = [Security.Cryptography.X509Certificates.X509Certificate2]::new((Resolve-Path $CertificatePath).Path, $CertificatePassword, 'EphemeralKeySet')
  $publisher = [Security.SecurityElement]::Escape($cert.Subject)
  $cert.Dispose()
}
$stage = Join-Path $env:TEMP "omarchy-msix-$([guid]::NewGuid())"
$msix = Join-Path $Root "dist\OmarchyThemeSystem-win-x64.msix"
try {
  New-Item "$stage\Assets" -ItemType Directory | Out-Null
  Copy-Item $dist "$stage\OmarchyThemeSystem.exe"
  foreach ($item in 'VERSION','LICENSE','scripts','picker','integrations','themes','templates','icons') {
    Copy-Item "$Root\$item" $stage -Recurse -Exclude '*.bak-omarchy','generated'
  }
  Add-Type -AssemblyName System.Drawing
  foreach ($px in 44,150) {
    $icon = [Drawing.Icon]::new("$Root\app\app.ico", $px, $px)
    $bitmap = [Drawing.Bitmap]::new($icon.ToBitmap(), $px, $px)
    $bitmap.Save("$stage\Assets\Square${px}x${px}Logo.png", [Drawing.Imaging.ImageFormat]::Png)
    $bitmap.Dispose()
    $icon.Dispose()
  }
  $manifest = @"
<?xml version="1.0" encoding="utf-8"?>
<Package xmlns="http://schemas.microsoft.com/appx/manifest/foundation/windows10" xmlns:uap="http://schemas.microsoft.com/appx/manifest/uap/windows10" xmlns:rescap="http://schemas.microsoft.com/appx/manifest/foundation/windows10/restrictedcapabilities" IgnorableNamespaces="uap rescap">
  <Identity Name="OmarchyThemeSystem.App" Publisher="$publisher" Version="$version.0" ProcessorArchitecture="x64" />
  <Properties><DisplayName>Omarchy Theme System for Windows</DisplayName><PublisherDisplayName>Omarchy Theme System</PublisherDisplayName><Logo>Assets\Square150x150Logo.png</Logo></Properties>
  <Dependencies><TargetDeviceFamily Name="Windows.Desktop" MinVersion="10.0.17763.0" MaxVersionTested="10.0.26100.0" /></Dependencies>
  <Resources><Resource Language="en-us" /></Resources>
  <Applications><Application Id="App" Executable="OmarchyThemeSystem.exe" EntryPoint="Windows.FullTrustApplication"><uap:VisualElements DisplayName="Omarchy Theme System" Description="Theme picker" BackgroundColor="transparent" Square150x150Logo="Assets\Square150x150Logo.png" Square44x44Logo="Assets\Square44x44Logo.png" /></Application></Applications>
  <Capabilities><rescap:Capability Name="runFullTrust" /></Capabilities>
</Package>
"@
  [IO.File]::WriteAllText("$stage\AppxManifest.xml", $manifest)
  & makeappx pack /d $stage /p $msix /o
  if ($LASTEXITCODE -ne 0) { throw "MakeAppx failed ($LASTEXITCODE)." }
  if ($CertificatePath) {
    & signtool sign /fd SHA256 /a /f $CertificatePath /p $CertificatePassword $msix
    if ($LASTEXITCODE -ne 0) { throw "SignTool failed ($LASTEXITCODE)." }
    Write-Host "Signed MSIX -> $msix" -ForegroundColor Green
  } else {
    Write-Host "Unsigned MSIX -> $msix (needs a code-signing certificate to install)" -ForegroundColor Yellow
  }
} finally {
  if ((Split-Path $stage -Parent) -eq $env:TEMP -and (Test-Path -LiteralPath $stage)) { Remove-Item -LiteralPath $stage -Recurse -Force }
}
