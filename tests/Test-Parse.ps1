# Parses every PowerShell file in the repository with the running shell.
$Root = Split-Path -Parent $PSScriptRoot
$bad = 0
foreach ($f in Get-ChildItem $Root -Recurse -Filter *.ps1) {
  $errors = $null
  [void][Management.Automation.Language.Parser]::ParseFile($f.FullName, [ref]$null, [ref]$errors)
  foreach ($e in $errors) { $bad++; Write-Host "FAIL $($f.Name):$($e.Extent.StartLineNumber) $($e.Message)" -ForegroundColor Red }
}
if ($bad) { exit 1 }
Write-Host "All PowerShell files parse ($($PSVersionTable.PSVersion))." -ForegroundColor Green
