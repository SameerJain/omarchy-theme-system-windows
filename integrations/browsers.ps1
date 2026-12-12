# Sourced by scripts\Set-OmarchyTheme.ps1, which provides $T, $Restore, $O, $B and the helpers.
# ---------- Chromium browsers (toolbar tint + dark/light follows theme) ----------
# Omarchy upstream tints the whole browser via the BrowserThemeColor policy,
# read from the theme's chromium.theme ("R,G,B") or generated from background.
# Windows shows "Managed by your organization" while this policy is set;
# -Restore removes it. The Preferences dark/light flip below still skips
# while running, because Chromium overwrites Preferences on exit.
$themeHex = $null
if (-not $Restore) {
  $upChromium = Join-Path $ThemeDir 'chromium.theme'
  if (Test-Path $upChromium) { $rgb = (Get-Content $upChromium -Raw).Trim() }
  else { $rgb = (HexToRgb $T.background) -replace ';', ',' }
  $parts = ($rgb -split ',')
  try { $themeHex = ('#{0:X2}{1:X2}{2:X2}' -f [int]$parts[0].Trim(), [int]$parts[1].Trim(), [int]$parts[2].Trim()) }
  catch { $themeHex = $T.background }
}
$needAdmin = @()
foreach ($br in @(
  @{ App='chrome'; Proc='chrome'; Pref="$env:LOCALAPPDATA\Google\Chrome\User Data\Default\Preferences"; Key='HKCU:\SOFTWARE\Policies\Google\Chrome'; Label='Chrome' },
  @{ App='edge'; Proc='msedge'; Pref="$env:LOCALAPPDATA\Microsoft\Edge\User Data\Default\Preferences"; Key='HKCU:\SOFTWARE\Policies\Microsoft\Edge'; Label='Edge' },
  @{ App='brave'; Proc='brave'; Pref="$env:LOCALAPPDATA\BraveSoftware\Brave-Browser\User Data\Default\Preferences"; Key='HKCU:\SOFTWARE\Policies\BraveSoftware\Brave'; Label='Brave' }
)) {
  if (-not (Use-App $br.App)) { continue }
  try {
    # toolbar tint policy: safe to write while running, takes effect on next launch.
    # HKCU\SOFTWARE\Policies is admin-owned, so a non-elevated run cannot write it.
    if ($Restore) {
      if ((Get-ItemProperty $br.Key -ErrorAction SilentlyContinue).BrowserThemeColor) {
        Remove-ItemProperty $br.Key -Name 'BrowserThemeColor' -ErrorAction Stop
        Write-Host "  $($br.Label) toolbar tint removed" -ForegroundColor Green
      }
    } else {
      if ((Get-ItemProperty $br.Key -ErrorAction SilentlyContinue).BrowserThemeColor -eq $themeHex) { Write-Host "  $($br.Label) toolbar tint already $themeHex" -ForegroundColor Green }
      else {
        if (-not (Test-Path $br.Key)) { New-Item $br.Key -Force -ErrorAction Stop | Out-Null }
        Set-ItemProperty $br.Key -Name 'BrowserThemeColor' -Value $themeHex -Type String -ErrorAction Stop
        if ((Get-ItemProperty $br.Key -ErrorAction SilentlyContinue).BrowserThemeColor -eq $themeHex) {
          Write-Host "  $($br.Label) toolbar tint -> $themeHex" -ForegroundColor Green
        } else { throw "tint verify readback failed" }
      }
    }
  } catch {
    if ($_.Exception -is [System.UnauthorizedAccessException] -or $_.Exception -is [System.Security.SecurityException]) { $needAdmin += $br }
    else { Write-Warning "$($br.Label) toolbar policy failed: $_" }
  }
  try {
    if (-not (Test-Path $br.Pref)) { Write-Host "  $($br.Label) profile not found, skipped" -ForegroundColor DarkGray; continue }
    if (Get-Process -Name $br.Proc -ErrorAction SilentlyContinue) {
      Write-Host "  $($br.Label) is running - close it and re-apply for browser theme (skipped safely)" -ForegroundColor Yellow
      continue
    }
    $mode2 = if ($T.windows.personalizeAppsLight -eq 1) { 1 } else { 2 }
    if ($Restore) {
      if (-not (Test-Path "$($br.Pref).bak-omarchy")) { Write-Host "  $($br.Label) was never changed, nothing to restore" -ForegroundColor DarkGray; continue }
      # 0 = follow Windows, Chromium's default when the key is missing.
      # NOTE: only color_scheme2 survives a browser launch; Chrome prunes color_scheme, so we don't write it.
      $orig = (Get-Content "$($br.Pref).bak-omarchy" -Raw -Encoding UTF8 | ConvertFrom-Json).browser.theme
      $mode2 = if ($null -ne $orig.color_scheme2) { $orig.color_scheme2 } else { 0 }
    }
    Backup-File $br.Pref
    $pj = Get-Content $br.Pref -Raw -Encoding UTF8 | ConvertFrom-Json
    if (-not $pj.browser) { $pj | Add-Member -NotePropertyName browser -NotePropertyValue (New-Object PSObject) }
    if ($pj.browser.theme) {
      $pj.browser.theme.PSObject.Properties.Remove('color_scheme')
      $pj.browser.theme | Add-Member -NotePropertyName color_scheme2 -NotePropertyValue $mode2 -Force
    } else {
      $pj.browser | Add-Member -NotePropertyName theme -NotePropertyValue @{ color_scheme2 = $mode2; follows_system_colors = $false }
    }
    [IO.File]::WriteAllText($br.Pref, ($pj | ConvertTo-Json -Depth 100 -Compress), (New-Object Text.UTF8Encoding $false))
    Write-Host "  $($br.Label) -> $(@('follow Windows','light','dark')[$mode2]) (toolbar tint is separate, see above)" -ForegroundColor Green
  } catch { Write-Warning "$($br.Label) failed: $_" }
}

# HKCU\SOFTWARE\Policies only takes admin writes, so ask Windows once (one UAC prompt) for both browsers
if ($needAdmin.Count) {
  $cmds = foreach ($br in $needAdmin) {
    if ($Restore) { "Remove-ItemProperty '$($br.Key)' -Name BrowserThemeColor -ErrorAction SilentlyContinue" }
    else { "if (-not (Test-Path '$($br.Key)')) { New-Item '$($br.Key)' -Force | Out-Null }; Set-ItemProperty '$($br.Key)' -Name BrowserThemeColor -Value '$themeHex' -Type String" }
  }
  $enc = [Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes(($cmds -join "`n")))
  try { Start-Process powershell -Verb RunAs -Wait -WindowStyle Hidden -ArgumentList '-NoProfile', '-EncodedCommand', $enc -ErrorAction Stop } catch {}
  foreach ($br in $needAdmin) {
    $now = (Get-ItemProperty $br.Key -ErrorAction SilentlyContinue).BrowserThemeColor
    if ($Restore -and -not $now) { Write-Host "  $($br.Label) toolbar tint removed" -ForegroundColor Green }
    elseif (-not $Restore -and $now -eq $themeHex) { Write-Host "  $($br.Label) toolbar tint -> $themeHex (reopen it to see)" -ForegroundColor Green }
    else { Write-Host "  $($br.Label) toolbar tint skipped (the admin prompt was declined)" -ForegroundColor Yellow }
  }
}
