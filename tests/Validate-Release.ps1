$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$required = 'app','picker','scripts','themes','integrations','icons','README.md','LICENSE'
foreach ($name in $required) {
  if (-not (Test-Path (Join-Path $root $name))) { throw "Release input missing: $name" }
}
$workflow = Get-Content (Join-Path $root '.github\workflows\build-windows.yml') -Raw
foreach ($needle in 'PublishSingleFile=true','OmarchyThemeSystem-win-x64.zip','gh release create','--self-contained true') {
  if ($workflow -notlike "*$needle*") { throw "Release workflow missing: $needle" }
}
'Release inputs and workflow validated.'
