# Sourced by scripts\Set-OmarchyTheme.ps1, which provides $T, $Restore, $O, $B and the helpers.
# ---------- Tiling WM + top bar (partham20/omarchy-windows: Zebar bar + GlazeWM borders) ----------
# vendor\omarchy-wm keeps the reviewed Tokyo Night originals; each apply recolors fresh copies,
# so switching themes never stacks up. Restore puts the setup's own Tokyo Night look back.
  $vend = Join-Path $Root "vendor\omarchy-wm\zebar\omarchy"
  $zpack = "$env:USERPROFILE\.glzr\zebar\omarchy"
  $gwm = "$env:USERPROFILE\.glzr\glazewm\config.yaml"
  if (-not (Test-Path $zpack) -or -not (Test-Path $vend)) { Write-Host "  tiling WM bar not installed (vendor\omarchy-wm\install.ps1), skipped" -ForegroundColor DarkGray }
  else {
    $focus = '#7aa2f7'; $other = '#414868'; $map = @{}
    if (-not $Restore) {
      $focus = if ($T.extra.activeBorder) { $T.extra.activeBorder } else { $T.accent }
      $other = if ($T.extra.gutter) { $T.extra.gutter } else { $T.brightBlack }
      $line = if ($T.extra.border) { $T.extra.border } else { $T.black }
      # the bar's Tokyo Night values -> this theme's
      $map = @{ '#1a1b26' = $T.background; '#16161e' = $T.backgroundDark; '#292e42' = $line; '#a9b1d6' = $T.foreground
        '#c0caf5' = $T.foregroundBright; '#565f89' = $T.brightBlack; '#7aa2f7' = $T.accent; '#9ece6a' = $T.green
        '#e0af68' = $T.yellow; '#f7768e' = $T.red; '#3b4261' = $T.black; '#bb9af7' = $T.brightMagenta
        'rgb(122 162 247' = ('rgb(' + ((HexToRgb $T.accent) -replace ';', ' ')) }
    }
    # one pass, so a theme color that happens to equal another key is never swapped twice
    $rx = (@($map.Keys) | ForEach-Object { [regex]::Escape($_) }) -join '|'
    $cssChanged = $false
    foreach ($f in 'styles.css', 'popup.css') {
      $css = [IO.File]::ReadAllText((Join-Path $vend $f))
      if ($rx) { $css = [regex]::Replace($css, $rx, { param($m) $v = $map[$m.Value.ToLower()]; if ($v) { $v } else { $m.Value } }, 'IgnoreCase') }
      $dest = Join-Path $zpack $f
      $cur = if (Test-Path $dest) { [IO.File]::ReadAllText($dest) } else { '' }
      if ($cur -ne $css) { [IO.File]::WriteAllText($dest, $css, (New-Object Text.UTF8Encoding $false)); $cssChanged = $true }
    }
    # after a git pull in vendor\omarchy-wm the Tokyo Night values may change and nothing would match
    if (-not $Restore -and (Get-Content (Join-Path $zpack 'styles.css') -Raw) -notmatch "--accent:\s*$([regex]::Escape($T.accent))") { Write-Warning "Bar colors didn't change: vendor\omarchy-wm\zebar\omarchy\styles.css no longer uses the Tokyo Night values this maps" }
    # borders: only the two color lines change, so your own GlazeWM edits stay
    $gwmChanged = $false
    if (Test-Path $gwm) {
      $y = [IO.File]::ReadAllText($gwm)
      $origY = $y
      $y = ([regex]"(?s)(focused_window:.*?color:\s*')#[0-9A-Fa-f]{6}").Replace($y, '${1}' + $focus, 1)
      $y = ([regex]"(?s)(other_windows:.*?color:\s*')#[0-9A-Fa-f]{6}").Replace($y, '${1}' + $other, 1)
      if ($y -ne $origY) { [IO.File]::WriteAllText($gwm, $y, (New-Object Text.UTF8Encoding $false)); $gwmChanged = $true }
      $cli = "$env:ProgramFiles\glzr.io\GlazeWM\cli\glazewm.exe"
      if (($cssChanged -or $gwmChanged) -and (Get-Process glazewm -ErrorAction SilentlyContinue) -and (Test-Path $cli)) {
        & $cli command wm-reload-config | Out-Null
        # Zebar reads the CSS when a widget opens, so restart it. GlazeWM starts it, as at sign-in:
        # started from here it would belong to this console and log into it
        Get-Process zebar -ErrorAction SilentlyContinue | Stop-Process -Force -PassThru | Wait-Process -Timeout 2 -ErrorAction SilentlyContinue
        & $cli command shell-exec zebar | Out-Null
      }
    }
    if ($cssChanged -or $gwmChanged) {
      Write-Host "  Tiling WM bar + borders -> $(if ($Restore) { 'Tokyo Night (its own look)' } else { $T.displayName }) (focus $focus)" -ForegroundColor Green
    } else {
      Write-Host "  Tiling WM bar + borders -> already $(if ($Restore) { 'Tokyo Night' } else { $T.displayName })" -ForegroundColor DarkGray
    }
  }
