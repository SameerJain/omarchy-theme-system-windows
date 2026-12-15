# Sourced by scripts\Set-OmarchyTheme.ps1, which provides $T, $Restore, $O, $B and the helpers.
# ---------- Zen Browser + Firefox (userChrome.css) ----------
# Firefox-based chrome is controlled by userChrome.css, not Chromium policy; Zen's sidebar selectors are inert in Firefox.
foreach ($fx in @(@{ App='zen'; Label='Zen Browser'; Dir="$env:APPDATA\zen" }, @{ App='firefox'; Label='Firefox'; Dir="$env:APPDATA\Mozilla\Firefox" }, @{ App='thunderbird'; Label='Thunderbird'; Dir="$env:APPDATA\Thunderbird" })) {
if (-not (Use-App $fx.App)) { continue }
try {
  $zenRoot = $fx.Dir; $label = $fx.Label
  $profilesIni = Join-Path $zenRoot "profiles.ini"
  if (-not (Test-Path $profilesIni)) { Write-Host "  $label not found, skipped" -ForegroundColor DarkGray }
  else {
    $ini = Get-Content $profilesIni; $profiles = @()
    for ($i = 0; $i -lt $ini.Count; $i++) {
      if ($ini[$i] -match '^Path=(.+)$') {
        $p = $Matches[1]
        if ($i -gt 0 -and $ini[$i - 1] -match '^IsRelative=1$') { $p = Join-Path $zenRoot $p }
        elseif (-not [IO.Path]::IsPathRooted($p)) { $p = Join-Path $zenRoot $p }
        if (Test-Path (Join-Path $p 'prefs.js')) { $profiles += $p }
      }
    }
    foreach ($profile in ($profiles | Select-Object -Unique)) {
      $chrome = Join-Path $profile 'chrome'; $cssPath = Join-Path $chrome 'userChrome.css'; $prefsPath = Join-Path $profile 'prefs.js'
      New-Item $chrome -ItemType Directory -Force | Out-Null
      $start = "/* >>> Omarchy Theme Picker Windows: $label >>> */"; $end = "/* <<< Omarchy Theme Picker Windows: $label <<< */"; $markerRx = '(?s)' + [regex]::Escape($start) + '.*?' + [regex]::Escape($end)
      $css = if (Test-Path $cssPath) { [IO.File]::ReadAllText($cssPath) } else { '' }
      $prefRx = '(?m)^user_pref\("toolkit\.legacyUserProfileCustomizations\.stylesheets",\s*[^;]+\);'
      if ($Restore) {
        if ($css -match [regex]::Escape($start)) {
          $css = [regex]::Replace($css, $markerRx + '\r?\n?', '')
          [IO.File]::WriteAllText($cssPath, $css, (New-Object Text.UTF8Encoding $false))
        }
        if (Test-Path "$prefsPath.bak-omarchy") {
          # put the original line back in place, or drop ours if there was none
          $old = [regex]::Match([IO.File]::ReadAllText("$prefsPath.bak-omarchy"), $prefRx).Value
          $ptext = [IO.File]::ReadAllText($prefsPath)
          $ptext = if ($old) { [regex]::Replace($ptext, $prefRx, { param($m) $old }) } else { [regex]::Replace($ptext, $prefRx + '\r?\n?', '') }
          [IO.File]::WriteAllText($prefsPath, $ptext, (New-Object Text.UTF8Encoding $false))
        }
        Write-Host "  $label -> Omarchy chrome removed ($profile)" -ForegroundColor Green
      } else {
        Backup-File $cssPath; Backup-File $prefsPath
        $css = [regex]::Replace($css, $markerRx + '\r?\n?', '')
        if ($css -and $css -notmatch '\n$') { $css += "`r`n" }
        $block = @($start,
          ":root { --omarchy-bg: $($T.background); --omarchy-bg-dark: $($T.backgroundDark); --omarchy-fg: $($T.foregroundBright); --omarchy-accent: $($T.accent); --omarchy-selection: $($T.selectionBackground); }",
          "#navigator-toolbox, #zen-sidebar-top-buttons, #zen-tabs-wrapper, #sidebar-box, #sidebar-header, #sidebar-search-container { background: var(--omarchy-bg-dark) !important; color: var(--omarchy-fg) !important; }",
          "#nav-bar, #PersonalToolbar, #TabsToolbar { background: var(--omarchy-bg) !important; color: var(--omarchy-fg) !important; border-color: var(--omarchy-selection) !important; }",
          ".tabbrowser-tab[selected], .tabbrowser-tab[visuallyselected] { background: var(--omarchy-selection) !important; color: var(--omarchy-fg) !important; }",
          ".tabbrowser-tab[selected] .tab-label, .tabbrowser-tab[visuallyselected] .tab-label, #zen-sidebar-top-buttons toolbarbutton:hover { color: var(--omarchy-accent) !important; }",
          "#urlbar, #searchbar, .urlbar-input-container { background: var(--omarchy-bg-dark) !important; color: var(--omarchy-fg) !important; border-color: var(--omarchy-selection) !important; }",
          "#unifiedToolbar, #spacesToolbar, #folderPane, #threadPane, #messengerBody { background: var(--omarchy-bg-dark) !important; color: var(--omarchy-fg) !important; }",
          "#statuspanel-label { background: var(--omarchy-bg-dark) !important; color: var(--omarchy-fg) !important; border-color: var(--omarchy-accent) !important; }", $end) -join "`r`n"
        $next = $css + $block + "`r`n"
        $cur = if (Test-Path $cssPath) { [IO.File]::ReadAllText($cssPath) } else { '' }
        if ($cur -ne $next) { [IO.File]::WriteAllText($cssPath, $next, (New-Object Text.UTF8Encoding $false)) }
        $ptext = [IO.File]::ReadAllText($prefsPath); $pref = 'user_pref("toolkit.legacyUserProfileCustomizations.stylesheets", true);'
        if ($ptext -match $prefRx) { $ptext = [regex]::Replace($ptext, $prefRx, { param($m) $pref }) }
        else { $ptext += $(if ($ptext -and $ptext -notmatch '\n$') { "`n" }) + $pref + "`n" }
        if ([IO.File]::ReadAllText($prefsPath) -ne $ptext) { [IO.File]::WriteAllText($prefsPath, $ptext, (New-Object Text.UTF8Encoding $false)) }
        Write-Host "  $label -> $($T.displayName) chrome ($profile)" -ForegroundColor Green
      }
    }
    if (-not $Restore) { Write-Host "  ${label}: restart required to load userChrome.css" -ForegroundColor Yellow }
  }
} catch { Write-Warning "$label failed: $_" }
}
