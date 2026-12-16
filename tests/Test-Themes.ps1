# Checks every theme folder: required colors, valid hex, assets, and readable contrast.
$ErrorActionPreference = 'Stop'
$Root = Split-Path -Parent $PSScriptRoot
. (Join-Path $Root 'scripts\Theme.ps1')
. (Join-Path $Root 'scripts\Colors.ps1')
$colors = 'background','backgroundDark','foreground','foregroundBright','accent','cursor',
  'selectionBackground','selectionForeground','black','red','green','yellow','blue','magenta','cyan','white',
  'brightBlack','brightRed','brightGreen','brightYellow','brightBlue','brightMagenta','brightCyan','brightWhite'
$fail = @()
$dirs = Get-ChildItem (Join-Path $Root 'themes') -Directory
foreach ($d in $dirs) {
  if (-not (Test-Path (Join-Path $d.FullName 'colors.toml'))) { $fail += "$($d.Name): no colors.toml"; continue }
  $t = Import-OmarchyTheme $d.FullName
  $bad = @($colors | Where-Object { $t.$_ -notmatch '^#[0-9a-fA-F]{6}$' })
  if ($bad) { $fail += "$($d.Name): missing or invalid $($bad -join ', ')"; continue }
  if (-not $t.vscode.colorTheme) { $fail += "$($d.Name): no editor theme" }
  if ($t.section -notin 'omarchy','non-omarchy') { $fail += "$($d.Name): unknown section '$($t.section)'" }
  $fg = Get-Contrast $t.foreground $t.background
  if ($fg -lt 4.5) { $fail += "$($d.Name): foreground contrast {0:N2} < 4.5" -f $fg }
  $muted = Get-Contrast (Get-Muted $t) $t.background
  if ($muted -lt 3) { $fail += "$($d.Name): muted text contrast {0:N2} < 3" -f $muted }
}
if ($fail) { $fail | ForEach-Object { Write-Host "FAIL $_" -ForegroundColor Red }; exit 1 }
Write-Host "All $($dirs.Count) themes pass." -ForegroundColor Green
