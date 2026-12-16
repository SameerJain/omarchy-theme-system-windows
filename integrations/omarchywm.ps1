# Keep the installed layout. The release ZIP has no vendor checkout.
$zpack = "$env:USERPROFILE\.glzr\zebar\omarchy"
$gwm = "$env:USERPROFILE\.glzr\glazewm\config.yaml"
$original = "$env:USERPROFILE\.glzr\omarchy-originals"
if (-not (Test-Path $zpack) -and -not (Test-Path $gwm)) {
  Write-Host '  Zebar and GlazeWM not installed, skipped' -ForegroundColor DarkGray
  return
}
if (-not $Restore) {
  New-Item $original -ItemType Directory -Force | Out-Null
  $focus = if ($T.extra.activeBorder) { $T.extra.activeBorder } else { $T.accent }
  $other = if ($T.extra.gutter) { $T.extra.gutter } else { $T.brightBlack }
  $colors = @{
    bg=$T.background; bg2=$T.backgroundDark; fg=$T.foreground; 'fg-hi'=$T.foregroundBright
    line=$T.extra.border; dim=$T.brightBlack; accent=$T.accent; green=$T.green; warn=$T.yellow; crit=$T.red
  }
  $rgb = (0,2,4 | ForEach-Object { [Convert]::ToInt32($T.accent.Substring(1 + $_,2),16) }) -join ' '
}
$cssChanged = $gwmChanged = $false
foreach ($f in 'styles.css','popup.css') {
  $dest = Join-Path $zpack $f
  $saved = Join-Path $original $f
  if (-not (Test-Path $dest)) { continue }
  if (-not (Test-Path $saved)) {
    # shortcut: restore before any apply with this version has no originals to replay, so colors stay; upgrade by seeding omarchy-originals from the vendor files if that ever matters
    if ($Restore) { continue }
    Copy-Item -LiteralPath $dest -Destination $saved -ErrorAction Stop
  }
  $css = [IO.File]::ReadAllText($dest)
  $source = if ($Restore) { [IO.File]::ReadAllText($saved) } else { $null }
  # Match the installed bar's variables, even if it started on another palette.
  $next = [regex]::Replace($css, '(--([\w-]+):\s*)#[\da-fA-F]{6}', {
    param($m)
    $key = $m.Groups[2].Value
    $hex = if ($Restore) { [regex]::Match($source, "--$key\:\s*(#[\da-fA-F]{6})").Groups[1].Value } else { $colors[$key] }
    if ($hex) { $m.Groups[1].Value + $hex } else { $m.Value }
  })
  $tint = if ($Restore) { [regex]::Match($source, '--hover:\s*rgb\(([\d ]+) /').Groups[1].Value } else { $rgb }
  if ($tint) { $next = $next -replace 'rgb\(\d+ \d+ \d+ /', "rgb($tint /" }
  foreach ($pair in @(@('.ws.displayed:not(.focused)', $T.foregroundBright), @('.cal td.out', $T.black), @('.cal td.we', $T.brightMagenta))) {
    $pattern = '(' + [regex]::Escape($pair[0]) + '\s*\{\s*color:\s*)(#[\da-fA-F]{6})'
    $hex = if ($Restore) { [regex]::Match($source,$pattern).Groups[2].Value } else { $pair[1] }
    if ($hex) { $next = $next -replace $pattern, ('${1}' + $hex) }
  }
  if ($next -cne $css) { [IO.File]::WriteAllText($dest, $next); $cssChanged = $true }
}
if (Test-Path $gwm) {
  $saved = Join-Path $original 'config.yaml'
  if (-not $Restore -and -not (Test-Path $saved)) { Copy-Item -LiteralPath $gwm -Destination $saved -ErrorAction Stop }
  $y = $next = [IO.File]::ReadAllText($gwm)
  foreach ($group in 'focused_window','other_windows') {
    $pattern = '(?m)(^([ \t]*)' + $group + ':[ \t]*\r?\n(?:\2[ \t]+.*\n)*?\2[ \t]+border:\s*\r?\n(?:\2[ \t]+.*\n)*?\2[ \t]+color:\s*[''"]?)(#[\da-fA-F]{6})'
    $hex = if ($Restore) {
      if (Test-Path $saved) { [regex]::Match([IO.File]::ReadAllText($saved),$pattern).Groups[3].Value }
    } elseif ($group -eq 'focused_window') { $focus } else { $other }
    if ($hex) { $next = $next -replace $pattern, ('${1}' + $hex) }
  }
  if ($next -cne $y) { [IO.File]::WriteAllText($gwm, $next); $gwmChanged = $true }
}
$cli = "$env:ProgramFiles\glzr.io\GlazeWM\cli\glazewm.exe"
if (-not $env:OMARCHY_TEST -and (Test-Path $cli) -and (Get-Process glazewm -ErrorAction SilentlyContinue)) {
  if ($gwmChanged) { & $cli command wm-reload-config | Out-Null }
  if ($cssChanged) {
    Get-Process zebar -ErrorAction SilentlyContinue | Stop-Process -Force -PassThru | Wait-Process -Timeout 3 -ErrorAction SilentlyContinue
    & $cli command shell-exec zebar | Out-Null
  }
}
Write-Host "  Zebar + GlazeWM -> $(if ($Restore) { 'original colors' } else { $T.displayName })" -ForegroundColor Green
