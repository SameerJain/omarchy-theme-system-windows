# Checks every theme file: required keys, valid colors, assets, and readable contrast.
$ErrorActionPreference = 'Stop'
$Root = Split-Path -Parent $PSScriptRoot
. (Join-Path $Root 'scripts\Colors.ps1')
$required = 'name','displayName','background','backgroundDark','foreground','foregroundBright','accent','cursor',
  'selectionBackground','selectionForeground','black','red','green','yellow','blue','magenta','cyan','white',
  'brightBlack','brightRed','brightGreen','brightYellow','brightBlue','brightMagenta','brightCyan','brightWhite'
$fail = @()
foreach ($f in Get-ChildItem (Join-Path $Root 'themes\*.json')) {
  $t = Get-Content $f.FullName -Raw | ConvertFrom-Json
  if ($t.name -ne $f.BaseName) { $fail += "$($f.Name): name '$($t.name)' does not match the file name" }
  foreach ($k in $required) {
    if (-not $t.$k) { $fail += "$($f.Name): missing $k" }
    elseif ($k -notin 'name','displayName' -and $t.$k -notmatch '^#[0-9a-fA-F]{6}$') { $fail += "$($f.Name): $k '$($t.$k)' is not #rrggbb" }
  }
  if ($fail -match "^$([regex]::Escape($f.Name)):") { continue }
  foreach ($icon in 'folder','recycle-empty','recycle-full') {
    if (-not (Test-Path (Join-Path $Root "icons\$($t.name)-$icon.ico"))) { $fail += "$($f.Name): icons\$($t.name)-$icon.ico missing" }
  }
  $fg = Get-Contrast $t.foreground $t.background
  if ($fg -lt 4.5) { $fail += "$($f.Name): foreground contrast {0:N2} < 4.5" -f $fg }
  $muted = Get-Contrast (Get-Muted $t) $t.background
  if ($muted -lt 3) { $fail += "$($f.Name): muted text contrast {0:N2} < 3" -f $muted }
}
if ($fail) { $fail | ForEach-Object { Write-Host "FAIL $_" -ForegroundColor Red }; exit 1 }
Write-Host "All $((Get-ChildItem (Join-Path $Root 'themes\*.json')).Count) themes pass." -ForegroundColor Green
