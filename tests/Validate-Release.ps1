$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$required = 'native/src','native/Cargo.lock','app/app.ico','templates','themes','integrations','icons','README.md','LICENSE'
foreach ($name in $required) {
  if (-not (Test-Path (Join-Path $root $name))) { throw "Release input missing: $name" }
}
$workflow = Get-Content (Join-Path $root '.github\workflows\build-windows.yml') -Raw
foreach ($needle in 'cargo +stable build','OmarchyThemeSystem-win-x64.zip','gh release create','--locked --release') {
  if ($workflow -notlike "*$needle*") { throw "Release workflow missing: $needle" }
}
'Release inputs and workflow validated.'
