# Simulate a ZIP install without vendor files. Never reload a real window manager.
$ErrorActionPreference = 'Stop'
$repo = Split-Path -Parent $PSScriptRoot
. "$repo\scripts\Theme.ps1"
$Root = Join-Path $env:TEMP "omarchy-desktop-$([guid]::NewGuid())"
$original = $env:USERPROFILE
$testMode = $env:OMARCHY_TEST
try {
  $env:OMARCHY_TEST = '1'
  $env:USERPROFILE = $Root
  $bar = "$Root\.glzr\zebar\omarchy"
  $config = "$Root\.glzr\glazewm\config.yaml"
  New-Item -ItemType Directory -Path $bar,(Split-Path $config) -Force | Out-Null
  # every color variable the shipped bar uses, so a palette key missing for any theme shows up here
  $originalCss = ':root { --bg: #1a1b26; --bg2: #16161e; --fg: #a9b1d6; --fg-hi: #c0caf5; --line: #292e42; --dim: #565f89; --accent: #7aa2f7; --green: #9ece6a; --warn: #e0af68; --crit: #f7768e; --hover: rgb(122 162 247 / 18%); }'
  foreach ($f in 'styles.css','popup.css') { [IO.File]::WriteAllText("$bar\$f", $originalCss) }
  $yaml = @'
  focused_window:
    border:
      color: '#112233'
  other_windows:
    border:
      color: "#445566"
  untouched:
    color: '#123456'
'@
  [IO.File]::WriteAllText($config, $yaml)
  $Restore = $false
  $themes = @(Get-OmarchyThemes $repo)
  foreach ($T in $themes) {
    . "$repo\integrations\omarchywm.ps1"
    foreach ($f in 'styles.css','popup.css') {
      $actual = [IO.File]::ReadAllText("$bar\$f")
      $want = @{ bg=$T.background; bg2=$T.backgroundDark; fg=$T.foreground; 'fg-hi'=$T.foregroundBright; line=$T.extra.border; dim=$T.brightBlack; accent=$T.accent; green=$T.green; warn=$T.yellow; crit=$T.red }
      foreach ($k in $want.Keys) { if (-not $want[$k] -or $actual -notlike "*--${k}: $($want[$k]);*") { throw "$($T.name) missed --$k in $f" } }
    }
    $active = if ($T.extra.activeBorder) { $T.extra.activeBorder } else { $T.accent }
    $want = $yaml.Replace('#112233', $active).Replace('#445566', $T.extra.gutter)
    if ([IO.File]::ReadAllText($config) -cne $want) { throw "$($T.name) GlazeWM borders or unrelated config changed incorrectly" }
  }
  $Restore = $true
  . "$repo\integrations\omarchywm.ps1"
  if ([IO.File]::ReadAllText($config) -cne $yaml -or [IO.File]::ReadAllText("$bar\styles.css") -cne $originalCss) { throw 'Desktop restore failed' }
  Write-Host "Zebar, popups and GlazeWM passed for $($themes.Count) themes and restore."

  # Exercise restore with in-memory registry writes and no Windows broadcast.
  function Ensure-Key($k) {}
  function Use-Native { throw 'No native calls in the sandbox' }
  $writes = @{}
  function Set-ItemProperty($Path, $Name, $Value, $Type) { $writes["$Path\$Name"] = $Value }
  $Wallpaper = 'keep'
  $O = [pscustomobject]@{ defaultAccentDword='0xFF111111'; appsUseLightTheme=1; systemUsesLightTheme=0; personalizeColorPrevalence=0 }
  $B = '{"dwmValues":{"ColorPrevalence":1},"personalizeValues":{"EnableTransparency":0},"accentValues":{"AccentPalette":[1,2,3,4],"StartColorMenu":17},"colorizationColor":"0xFF112233"}' | ConvertFrom-Json
  . "$repo\integrations\windows.ps1"
  if ($writes["$dwm\ColorPrevalence"] -ne 1 -or $writes["$per\EnableTransparency"] -ne 0 -or
      $writes["$acc\StartColorMenu"] -ne 17 -or ($writes["$acc\AccentPalette"] -join ',') -ne '1,2,3,4') { throw 'Windows restore overwrote captured values' }
  # old baselines have no value maps: defaults must still land instead of aborting the restore
  $B = [pscustomobject]@{ colorizationColor = '0xFF112233' }
  $writes = @{}
  . "$repo\integrations\windows.ps1"
  if ($writes["$dwm\AccentColor"] -ne [Convert]::ToUInt32('FF111111', 16) -or $null -eq $writes["$per\AppsUseLightTheme"]) { throw 'Windows restore broke on a baseline without value maps' }
} finally {
  $env:USERPROFILE = $original
  $env:OMARCHY_TEST = $testMode
  Remove-Item -LiteralPath $Root -Recurse -Force
}
