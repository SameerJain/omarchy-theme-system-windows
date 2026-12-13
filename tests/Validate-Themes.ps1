$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$themes = @(Get-ChildItem (Join-Path $root 'themes') -Directory)
if ($themes.Count -eq 0) { throw 'No theme packages found.' }
foreach ($theme in $themes) {
  if (-not (Test-Path (Join-Path $theme.FullName 'colors.toml'))) { throw "$($theme.Name): missing colors.toml" }
}
"Validated $($themes.Count) theme packages."
