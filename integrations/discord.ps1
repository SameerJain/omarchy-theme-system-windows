# Sourced by scripts\Set-OmarchyTheme.ps1, which provides $T, $Restore, $O, $B and the helpers.
# ---------- Discord (Vencord ClientTheme + CSS theme, BetterDiscord CSS theme) ----------
# Discord's own Nitro client themes are stored on the account, so no local file can set them.
# Vencord's ClientTheme plugin recreates that feature: it tints the whole client from --theme-h/s/l,
# so the theme file sets those and the plugin only has to be switched on once.
# The theme file keeps one name, and Vencord and BetterDiscord reload it when it changes,
# so after the first apply a theme switch shows up in an open Discord at once.
try {
  $utf8 = New-Object Text.UTF8Encoding $false
  $vencord = @("$env:APPDATA\Vencord", "$env:APPDATA\vesktop", "$env:APPDATA\Equicord") | Where-Object { Test-Path $_ }
  $bd = "$env:APPDATA\BetterDiscord"
  $hasBd = Test-Path $bd
  $phoenix = Test-Path "$env:LOCALAPPDATA\Discord-PhoenixData"
  if ($phoenix) {
    Write-Host '  Discord Phoenix -> follows Windows light/dark with Appearance > Same as Device Theme. Custom colors stay in Discord.'
    if (-not $vencord -and -not $hasBd) { return }
  }
  # same HSL math as ClientTheme's hexToHSL
  $rgb = @(0, 2, 4 | ForEach-Object { [Convert]::ToInt32($T.background.Substring(1 + $_, 2), 16) / 255 })
  $max = ($rgb | Measure-Object -Maximum).Maximum; $min = ($rgb | Measure-Object -Minimum).Minimum; $delta = $max - $min
  $lig = ($max + $min) / 2; $hue = 0; $sat = 0
  if ($delta) {
    $sat = $delta / (1 - [Math]::Abs(2 * $lig - 1))
    $hue = 60 * $(if ($max -eq $rgb[0]) { (($rgb[1] - $rgb[2]) / $delta) % 6 } elseif ($max -eq $rgb[1]) { ($rgb[2] - $rgb[0]) / $delta + 2 } else { ($rgb[0] - $rgb[1]) / $delta + 4 })
    if ($hue -lt 0) { $hue += 360 }
  }
  $inv = [Globalization.CultureInfo]::InvariantCulture
  $css = @('/**', ' * @name Omarchy', ' * @author Omarchy Theme System for Windows',
    " * @description $($T.displayName) colors from the Omarchy theme picker", ' * @version 1.0.0', ' */',
    [string]::Format($inv, ":root {{ --theme-h: {0:0.##} !important; --theme-s: {1:0.##}% !important; --theme-l: {2:0.##}% !important; }}", $hue, ($sat * 100), ($lig * 100)),
    ":root, .theme-dark, .theme-light { --omarchy-bg: $($T.background); --omarchy-bg-dark: $($T.backgroundDark); --omarchy-fg: $($T.foregroundBright); --omarchy-muted: $Muted; --omarchy-accent: $($T.accent); --omarchy-selection: $($T.selectionBackground);",
    "  --brand-500: var(--omarchy-accent); --brand-560: var(--omarchy-accent); --brand-experiment: var(--omarchy-accent); --brand-experiment-560: var(--omarchy-accent);",
    "  --text-normal: var(--omarchy-fg); --text-default: var(--omarchy-fg); --text-muted: var(--omarchy-muted); --header-primary: var(--omarchy-fg); --header-secondary: var(--omarchy-muted);",
    "  --interactive-normal: var(--omarchy-fg); --interactive-active: var(--omarchy-accent); --text-link: var(--omarchy-accent);",
    "  --omarchy-hover: color-mix(in oklab, var(--omarchy-accent) 14%, transparent); --omarchy-active: color-mix(in oklab, var(--omarchy-accent) 24%, transparent); --omarchy-highlight: color-mix(in oklab, var(--omarchy-accent) 20%, transparent); --omarchy-mention: color-mix(in oklab, var(--omarchy-accent) 30%, transparent);",
    "  --background-modifier-selected: var(--omarchy-active) !important; --background-modifier-hover: var(--omarchy-hover) !important; --background-modifier-active: var(--omarchy-active) !important;",
    "  --mention-background: var(--omarchy-mention) !important; --mention-foreground: var(--omarchy-fg) !important;",
    "  --message-highlight-background-default: var(--omarchy-highlight) !important; --message-highlight-background-hover: var(--omarchy-active) !important;",
    "  --message-mentioned-background-default: var(--omarchy-highlight) !important; --message-mentioned-background-hover: var(--omarchy-active) !important;",
    "  --keyword-highlight-background: var(--omarchy-mention) !important;",
    "  --interactive-background-hover: var(--omarchy-hover) !important; --interactive-background-selected: var(--omarchy-active) !important; --interactive-background-active: var(--omarchy-active) !important;",
    "  --interactive-text-default: var(--omarchy-fg) !important; --interactive-text-hover: var(--omarchy-fg) !important; --interactive-text-active: var(--omarchy-accent) !important; --interactive-icon-default: var(--omarchy-fg) !important; --interactive-icon-hover: var(--omarchy-fg) !important; --interactive-icon-active: var(--omarchy-accent) !important;",
    "  --background-base-lowest: var(--omarchy-bg-dark) !important; --background-base-lower: var(--omarchy-bg) !important; --background-base-low: var(--omarchy-bg) !important; }",
    ".theme-dark ::selection, .theme-light ::selection { background: var(--omarchy-accent) !important; color: var(--omarchy-bg) !important; }",
    # an active Nitro gradient paints over everything; without these Discord falls back to the base colors above
    ".custom-theme-background { $((('', '-lowest', '-lower', '-low', '-high', '-higher', '-highest', '-chat', '-app-frame') | ForEach-Object { "--background-gradient$_`: initial !important;" }) -join ' ') }") -join "`n"

  # Discord keeps its settings in memory and writes them back on exit, so a settings change needs it closed.
  # That only happens on the first apply (or a restore); Discord is reopened right after.
  $script:discordReopen = $null
  function Close-Discord {
    if ($null -ne $script:discordReopen -or $env:OMARCHY_TEST) { return }
    $procs = @(Get-Process Discord, DiscordPTB, DiscordCanary, Vesktop, Equibop -ErrorAction SilentlyContinue |
      Where-Object { $_.Path -and $_.Path -notlike '*\phoenix-*\*' })
    $script:discordReopen = @($procs | ForEach-Object { try { $_.Path } catch {} } | Where-Object { $_ } | Select-Object -Unique)
    if ($procs) {
      Write-Host "  Closing Discord once to switch on the Omarchy theme" -ForegroundColor DarkGray
      $procs | Stop-Process -Force -ErrorAction SilentlyContinue
      $procs | Wait-Process -Timeout 5 -ErrorAction SilentlyContinue
    }
  }
  function Save-Json($path, $obj, $before) {
    if (($obj | ConvertTo-Json -Depth 50 -Compress) -eq $before) { return $false }
    Close-Discord
    [IO.File]::WriteAllText($path, ($obj | ConvertTo-Json -Depth 50), $utf8)
    return $true
  }

  foreach ($dir in $vencord) {
    $themes = Join-Path $dir 'themes'; New-Item $themes -ItemType Directory -Force | Out-Null
    # older versions wrote one file per theme
    Remove-Item (Join-Path $themes 'omarchy-*.css') -Force -ErrorAction SilentlyContinue
    $file = Join-Path (Convert-Path $themes) 'omarchy.css'
    if ($Restore) { Remove-Item $file -Force -ErrorAction SilentlyContinue } else { [IO.File]::WriteAllText($file, $css, $utf8) }
    $sf = Join-Path $dir 'settings\settings.json'
    New-Item (Split-Path $sf) -ItemType Directory -Force | Out-Null
    Backup-File $sf
    $s = if (Test-Path $sf) { Get-Content $sf -Raw | ConvertFrom-Json } else { [pscustomobject]@{} }
    $before = $s | ConvertTo-Json -Depth 50 -Compress
    if (-not $s.PSObject.Properties['plugins']) { $s | Add-Member plugins ([pscustomobject]@{}) }
    $themesOn = @($s.enabledThemes | Where-Object { $_ -and $_ -notlike 'omarchy*.css' })
    if ($Restore) {
      $orig = $null
      if (Test-Path "$sf.bak-omarchy") { $orig = (Get-Content "$sf.bak-omarchy" -Raw | ConvertFrom-Json).plugins.ClientTheme }
      if (-not $orig) { $s.plugins.PSObject.Properties.Remove('ClientTheme') }
      elseif ($s.plugins.PSObject.Properties['ClientTheme']) { $s.plugins.ClientTheme = $orig } else { $s.plugins | Add-Member ClientTheme $orig }
    } else {
      $themesOn += 'omarchy.css'
      # the color here is only a first-run fallback: the omarchy.css --theme-h/s/l win live,
      # so don't touch it on later switches or every theme change would restart Discord
      $ct = $s.plugins.ClientTheme
      if (-not $ct) { $s.plugins | Add-Member ClientTheme ([pscustomobject]@{ enabled = $true; color = $T.background.TrimStart('#') }) }
      elseif ($ct.PSObject.Properties['enabled']) { if (-not $ct.enabled) { $ct.enabled = $true } }
      else { $ct | Add-Member enabled $true }
    }
    # set in place so restore keeps Vencord's key order
    if ($s.PSObject.Properties['enabledThemes']) { $s.enabledThemes = $themesOn } elseif ($themesOn) { $s | Add-Member enabledThemes $themesOn }
    $changed = Save-Json (Convert-Path $sf) $s $before
    $what = if ($Restore) { 'Omarchy theme removed' } elseif ($changed) { 'Omarchy theme switched on' } else { "$($T.displayName) (updates live)" }
    Write-Host "  Discord ($(Split-Path $dir -Leaf)) -> $what" -ForegroundColor Green
  }

  if ($hasBd) {
    $themes = Join-Path $bd 'themes'; New-Item $themes -ItemType Directory -Force | Out-Null
    Remove-Item (Join-Path $themes 'omarchy-*.theme.css') -Force -ErrorAction SilentlyContinue
    $file = Join-Path (Convert-Path $themes) 'omarchy.theme.css'
    if ($Restore) { Remove-Item $file -Force -ErrorAction SilentlyContinue } else { [IO.File]::WriteAllText($file, $css, $utf8) }
    # BetterDiscord enables themes by @name in data\<channel>\themes.json
    foreach ($tj in @(Get-ChildItem (Join-Path $bd 'data') -Directory -ErrorAction SilentlyContinue | ForEach-Object { Join-Path $_.FullName 'themes.json' })) {
      $on = if (Test-Path $tj) { Get-Content $tj -Raw | ConvertFrom-Json } else { [pscustomobject]@{} }
      $before = $on | ConvertTo-Json -Depth 50 -Compress
      foreach ($p in @($on.PSObject.Properties | Where-Object { $_.Name -like 'Omarchy*' })) { $on.PSObject.Properties.Remove($p.Name) }
      if (-not $Restore) { $on | Add-Member 'Omarchy' $true -Force }
      [void](Save-Json $tj $on $before)
    }
    Write-Host "  Discord (BetterDiscord) -> $(if ($Restore) { 'Omarchy theme removed' } else { "$($T.displayName) (updates live)" })" -ForegroundColor Green
  }

  foreach ($exe in @($script:discordReopen)) { if ($exe) { Start-Process $exe } }

  if (-not $vencord -and -not $hasBd -and -not $Restore) {
    $stage = Join-Path $Root 'integrations\discord\generated'; New-Item $stage -ItemType Directory -Force | Out-Null
    [IO.File]::WriteAllText((Join-Path (Convert-Path $stage) 'omarchy.css'), $css, $utf8)
    Write-Host "  Discord: install Vencord (https://vencord.dev/download) or BetterDiscord (https://betterdiscord.app) and re-apply; the theme is staged in $stage" -ForegroundColor Yellow
    # only when Discord was ticked on purpose, so a plain -Apps all run doesn't pop a window
    if ($AppSet -contains 'discord' -and -not $env:OMARCHY_TEST) { Start-Process explorer.exe $stage }
  }
} catch { Write-Warning "Discord failed: $_" }
