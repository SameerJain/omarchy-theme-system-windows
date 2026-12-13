# Sourced by scripts\Set-OmarchyTheme.ps1, which provides $T, $Restore, $O, $B and the helpers.
# ---------- Spotify (through Spicetify, only when you already use it) ----------
# Spotify has no theme setting of its own; Spicetify color schemes are the supported way to recolor it.
try {
  $spice = (Get-Command spicetify -ErrorAction SilentlyContinue).Source
  if (-not $spice) { Write-Host "  Spicetify not installed, Spotify skipped (https://spicetify.app)" -ForegroundColor DarkGray }
  else {
    $themeDir = Join-Path (& $spice path userdata 2>$null | Select-Object -First 1) 'Themes\Omarchy'
    New-Item $themeDir -ItemType Directory -Force | Out-Null
    $prev = Join-Path $themeDir 'previous.txt'
    $same = $false
    if ($Restore) {
      $was = if (Test-Path $prev) { @(Get-Content $prev) } else { @('', '') }
      & $spice config current_theme $was[0] color_scheme $was[1] 2>&1 | Out-Null
      Remove-Item $prev -ErrorAction SilentlyContinue
    } else {
      # remember what was set before the first Omarchy apply, for -Restore
      if (-not (Test-Path $prev)) { @((& $spice config current_theme 2>$null) -join '', (& $spice config color_scheme 2>$null) -join '') | Set-Content $prev }
      $h = { param($c) ([string]$c).TrimStart('#') }
      $ini = @('[omarchy]', "text = $(& $h $T.foregroundBright)", "subtext = $(& $h $Muted)", "main = $(& $h $T.background)",
        "sidebar = $(& $h $T.backgroundDark)", "player = $(& $h $T.backgroundDark)", "card = $(& $h $T.black)", "shadow = $(& $h $T.backgroundDark)",
        "selected-row = $(& $h $T.foreground)", "button = $(& $h $T.accent)", "button-active = $(& $h $T.accent)", "button-disabled = $(& $h $T.brightBlack)",
        "tab-active = $(& $h $T.selectionBackground)", "notification = $(& $h $T.accent)", "notification-error = $(& $h $T.red)", "misc = $(& $h $T.brightBlack)")
      $iniPath = Join-Path $themeDir 'color.ini'
      $same = (Test-Path $iniPath) -and ([IO.File]::ReadAllText($iniPath).Trim() -eq ($ini -join "`r`n").Trim())
      [IO.File]::WriteAllLines($iniPath, [string[]]$ini, (New-Object Text.UTF8Encoding $false))
      if (-not (Test-Path (Join-Path $themeDir 'user.css'))) { [IO.File]::WriteAllText((Join-Path $themeDir 'user.css'), '') }
      & $spice config current_theme Omarchy color_scheme omarchy 2>&1 | Out-Null
    }
    # spicetify apply rebuilds and restarts Spotify (several seconds), so it runs on its own and the rest of the theme doesn't wait
    if (-not $same) {
      if ($spice -like '*.ps1') { Start-Process powershell -WindowStyle Hidden -ArgumentList '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$spice`"", 'apply' }
      else { Start-Process $spice -ArgumentList 'apply' -WindowStyle Hidden }
    }
    Write-Host "  Spotify (Spicetify) -> $(if ($Restore) { 'previous theme' } else { "$($T.displayName) color scheme" })" -ForegroundColor Green
  }
} catch { Write-Warning "Spotify failed: $_" }
