# Loads an Omarchy theme folder: colors.toml (required), backgrounds\, and optional
# light.mode, vscode.json, btop.theme, neovim.lua, chromium.theme, preview.png.
# windows.json holds only what Omarchy themes don't define (curated extras, display name).
# "section" there splits the picker/tray into Omarchy (upstream + bundled community) and
# Non-Omarchy (fan themes vendored or installed by URL); absent means Omarchy.
function Import-OmarchyTheme($dir) {
  $c = @{}
  foreach ($line in [IO.File]::ReadAllLines((Join-Path $dir 'colors.toml'))) {
    if ($line -match '^\s*(\w+)\s*=\s*"(#[0-9a-fA-F]{6})') { $c[$Matches[1]] = $Matches[2].ToLower() }
  }
  $name = Split-Path $dir -Leaf
  $light = Test-Path (Join-Path $dir 'light.mode')
  $bg = $c.background
  $h = $bg.TrimStart('#')
  $dark = '#' + ((0, 2, 4 | ForEach-Object { '{0:x2}' -f [int]([Convert]::ToInt32($h.Substring($_, 2), 16) * 0.75) }) -join '')
  $display = (Get-Culture).TextInfo.ToTitleCase(($name -replace '-', ' '))
  $t = [ordered]@{
    name = $name; displayName = $display; source = "themes\$name"; section = "omarchy"
    background = $bg; backgroundDark = $dark; foreground = $c.foreground; foregroundBright = $c.foreground
    accent = $c.accent; cursor = $c.cursor; selectionForeground = $c.selection_foreground; selectionBackground = $c.selection_background
  }
  $ansi = 'black', 'red', 'green', 'yellow', 'blue', 'magenta', 'cyan', 'white'
  for ($i = 0; $i -lt 8; $i++) {
    $t[$ansi[$i]] = $c["color$i"]
    $t['bright' + $ansi[$i].Substring(0, 1).ToUpper() + $ansi[$i].Substring(1)] = $c["color$($i + 8)"]
  }
  $t.extra = [ordered]@{ border = $c.color8; gutter = $c.color8; orange = $c.color3; purple = $c.color5; teal = $c.color6 }
  if ($c.active_border_color) { $t.extra.activeBorder = $c.active_border_color }
  $t.windows = [ordered]@{ personalizeAppsLight = [int]$light; personalizeSystemLight = [int]$light; colorPrevalence = [int](-not $light) }
  $t.vscode = [ordered]@{}
  $vsFile = Join-Path $dir 'vscode.json'
  if (Test-Path $vsFile) { $vs = Get-Content $vsFile -Raw | ConvertFrom-Json; $t.vscode = [ordered]@{ extension = $vs.extension; colorTheme = $vs.name } }
  $t.windowsTerminal = [ordered]@{ schemeName = "Omarchy $display" }
  $t.flowLauncher = [ordered]@{ theme = $(if ($light) { 'Win11Light' } else { 'Win11Dark' }) }
  $t = [pscustomobject]$t
  $over = Join-Path $dir 'windows.json'
  if (Test-Path $over) { Merge-Object $t (Get-Content $over -Raw | ConvertFrom-Json) }
  if (-not $t.vscode.colorTheme -and -not $t.vscode.extension) {
    $t.vscode = [ordered]@{ extension = 'omarchy-local.palette-themes'; colorTheme = "Omarchy $($t.displayName)" }
  }
  if ($t.windowsTerminal.schemeName -eq "Omarchy $display" -and $t.displayName -ne $display) { $t.windowsTerminal.schemeName = "Omarchy $($t.displayName)" }
  return $t
}
function Merge-Object($into, $from) {
  foreach ($p in $from.PSObject.Properties) {
    $cur = $into.PSObject.Properties[$p.Name]
    if ($cur -and $cur.Value -is [Collections.IDictionary] -and $p.Value -is [pscustomobject]) {
      foreach ($q in $p.Value.PSObject.Properties) { $cur.Value[$q.Name] = $q.Value }
    } else { $into | Add-Member -NotePropertyName $p.Name -NotePropertyValue $p.Value -Force }
  }
}
function Get-OmarchyThemes($root) {
  Get-ChildItem (Join-Path $root 'themes') -Directory | Where-Object { Test-Path (Join-Path $_.FullName 'colors.toml') } |
    Sort-Object Name | ForEach-Object { Import-OmarchyTheme $_.FullName }
}
# Windows Terminal's colour scheme entry for a loaded theme. Shared by the applier and preinstall.
function Get-WindowsTerminalScheme($t) {
  return [pscustomobject][ordered]@{
    name = $t.windowsTerminal.schemeName
    background = $t.background; foreground = $t.foregroundBright; cursorColor = $t.cursor
    selectionBackground = $t.selectionBackground
    black = $t.black; red = $t.red; green = $t.green; yellow = $t.yellow
    blue = $t.blue; purple = $t.magenta; cyan = $t.cyan; white = $t.white
    brightBlack = $t.brightBlack; brightRed = $t.brightRed; brightGreen = $t.brightGreen; brightYellow = $t.brightYellow
    brightBlue = $t.brightBlue; brightPurple = $t.brightMagenta; brightCyan = $t.brightCyan; brightWhite = $t.brightWhite
  }
}
# Store, Preview and unpackaged installs all keep settings.json in different folders.
function Get-WindowsTerminalSettingsPaths {
  return @(
    "$env:LOCALAPPDATA\Packages\Microsoft.WindowsTerminal_8wekyb3d8bbwe\LocalState\settings.json",
    "$env:LOCALAPPDATA\Packages\Microsoft.WindowsTerminalPreview_8wekyb3d8bbwe\LocalState\settings.json",
    "$env:LOCALAPPDATA\Microsoft\Windows Terminal\settings.json",
    "$env:LOCALAPPDATA\Microsoft\Windows Terminal Preview\settings.json"
  )
}
