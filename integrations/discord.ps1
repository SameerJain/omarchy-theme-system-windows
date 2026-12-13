# Sourced by scripts\Set-OmarchyTheme.ps1, which provides $T, $Restore, $O, $B and the helpers.
# ---------- Discord (Vencord ClientTheme + CSS theme, BetterDiscord CSS theme) ----------
# Discord's own Nitro client themes are stored on the account, so no local file can set them.
# Vencord's built-in ClientTheme plugin recreates that feature (one base color tints the whole client),
# so for Vencord-based clients (Discord + Vencord, Vesktop, Equicord) it gets the theme's background,
# plus an enabled CSS theme for accent and text. BetterDiscord gets the CSS theme, enabled in its themes.json.
try {
  $utf8 = New-Object Text.UTF8Encoding $false
  $running = @(Get-Process Discord, DiscordPTB, DiscordCanary, Vesktop, Equibop -ErrorAction SilentlyContinue)
  $vencord = @("$env:APPDATA\Vencord", "$env:APPDATA\vesktop", "$env:APPDATA\Equicord") | Where-Object { Test-Path $_ }
  $bd = "$env:APPDATA\BetterDiscord"
  $hasBd = Test-Path $bd
  $cssName = "omarchy-$Theme.css"
  $css = @('/**', " * @name Omarchy $($T.displayName)", ' * @author Omarchy Theme System for Windows',
    " * @description $($T.displayName) colors from the Omarchy theme picker", ' * @version 1.0.0', ' */',
    ":root, .theme-dark, .theme-light { --omarchy-bg: $($T.background); --omarchy-bg-dark: $($T.backgroundDark); --omarchy-fg: $($T.foregroundBright); --omarchy-muted: $Muted; --omarchy-accent: $($T.accent); --omarchy-selection: $($T.selectionBackground);",
    "  --brand-500: var(--omarchy-accent); --brand-560: var(--omarchy-accent); --brand-experiment: var(--omarchy-accent); --brand-experiment-560: var(--omarchy-accent);",
    "  --text-normal: var(--omarchy-fg); --text-default: var(--omarchy-fg); --text-muted: var(--omarchy-muted); --header-primary: var(--omarchy-fg); --header-secondary: var(--omarchy-muted);",
    "  --interactive-normal: var(--omarchy-fg); --interactive-active: var(--omarchy-accent); --text-link: var(--omarchy-accent); --background-modifier-selected: var(--omarchy-selection);",
    "  --background-base-lowest: var(--omarchy-bg-dark) !important; --background-base-lower: var(--omarchy-bg) !important; --background-base-low: var(--omarchy-bg) !important; }",
    # an active Nitro gradient paints over everything; without these Discord falls back to the base colors above
    ".custom-theme-background { $((('', '-lowest', '-lower', '-low', '-high', '-higher', '-highest', '-chat', '-app-frame') | ForEach-Object { "--background-gradient$_`: initial !important;" }) -join ' ') }") -join "`n"

  foreach ($dir in $vencord) {
    $themes = Join-Path $dir 'themes'; New-Item $themes -ItemType Directory -Force | Out-Null
    Remove-Item (Join-Path $themes 'omarchy-*.css') -Force -ErrorAction SilentlyContinue
    if (-not $Restore) { [IO.File]::WriteAllText((Join-Path (Convert-Path $themes) $cssName), $css, $utf8) }
    $sf = Join-Path $dir 'settings\settings.json'
    # Vencord keeps settings in memory and rewrites this file on any change, so edit it only while closed
    if ($running) { Write-Host "  Discord is open: close it and re-apply to switch the client theme color ($dir)" -ForegroundColor Yellow; continue }
    New-Item (Split-Path $sf) -ItemType Directory -Force | Out-Null
    Backup-File $sf
    $s = if (Test-Path $sf) { Get-Content $sf -Raw | ConvertFrom-Json } else { [pscustomobject]@{} }
    if (-not $s.PSObject.Properties['plugins']) { $s | Add-Member plugins ([pscustomobject]@{}) }
    $themesOn = @($s.enabledThemes | Where-Object { $_ -and $_ -notlike 'omarchy-*.css' })
    if ($Restore) {
      $orig = $null
      if (Test-Path "$sf.bak-omarchy") { $orig = (Get-Content "$sf.bak-omarchy" -Raw | ConvertFrom-Json).plugins.ClientTheme }
      if (-not $orig) { $s.plugins.PSObject.Properties.Remove('ClientTheme') }
      elseif ($s.plugins.PSObject.Properties['ClientTheme']) { $s.plugins.ClientTheme = $orig } else { $s.plugins | Add-Member ClientTheme $orig }
    } else {
      $themesOn += $cssName
      $ct = [pscustomobject]@{ enabled = $true; color = $T.background.TrimStart('#') }
      if ($s.plugins.PSObject.Properties['ClientTheme']) { $s.plugins.ClientTheme = $ct } else { $s.plugins | Add-Member ClientTheme $ct }
    }
    # set in place so restore keeps Vencord's key order
    if ($s.PSObject.Properties['enabledThemes']) { $s.enabledThemes = $themesOn } elseif ($themesOn) { $s | Add-Member enabledThemes $themesOn }
    [IO.File]::WriteAllText((Convert-Path $sf), ($s | ConvertTo-Json -Depth 50), $utf8)
    Write-Host "  Discord ($(Split-Path $dir -Leaf)) -> $(if ($Restore) { 'Omarchy theme and client color removed' } else { "client theme $($T.background) + $cssName enabled" })" -ForegroundColor Green
  }

  if ($hasBd) {
    $themes = Join-Path $bd 'themes'; New-Item $themes -ItemType Directory -Force | Out-Null
    Remove-Item (Join-Path $themes 'omarchy-*.theme.css') -Force -ErrorAction SilentlyContinue
    if (-not $Restore) { [IO.File]::WriteAllText((Join-Path (Convert-Path $themes) "omarchy-$Theme.theme.css"), $css, $utf8) }
    # BetterDiscord enables themes by @name in data\<channel>\themes.json
    foreach ($tj in @(Get-ChildItem (Join-Path $bd 'data') -Directory -ErrorAction SilentlyContinue | ForEach-Object { Join-Path $_.FullName 'themes.json' })) {
      if ($running) { break }
      $on = if (Test-Path $tj) { Get-Content $tj -Raw | ConvertFrom-Json } else { [pscustomobject]@{} }
      foreach ($p in @($on.PSObject.Properties | Where-Object { $_.Name -like 'Omarchy *' })) { $on.PSObject.Properties.Remove($p.Name) }
      if (-not $Restore) { $on | Add-Member "Omarchy $($T.displayName)" $true -Force }
      [IO.File]::WriteAllText($tj, ($on | ConvertTo-Json), $utf8)
    }
    Write-Host "  Discord (BetterDiscord) -> $(if ($Restore) { 'Omarchy theme removed' } else { "Omarchy $($T.displayName) theme enabled" })" -ForegroundColor Green
  }

  if (-not $vencord -and -not $hasBd -and -not $Restore) {
    $stage = Join-Path $Root 'integrations\discord\generated'; New-Item $stage -ItemType Directory -Force | Out-Null
    [IO.File]::WriteAllText((Join-Path (Convert-Path $stage) $cssName), $css, $utf8)
    Write-Host "  Discord: install Vencord (https://vencord.dev/download) or BetterDiscord (https://betterdiscord.app) and re-apply; the theme is staged in $stage" -ForegroundColor Yellow
    # only when Discord was ticked on purpose, so a plain -Apps all run doesn't pop a window
    if ($AppSet -contains 'discord') { Start-Process explorer.exe $stage }
  }
} catch { Write-Warning "Discord failed: $_" }
