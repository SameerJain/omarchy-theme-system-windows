# Sourced by scripts\Set-OmarchyTheme.ps1, which provides $T, $Restore, $O, $B and the helpers.
# ---------- Chromium browsers (Chrome, Chromium, Edge, Brave) ----------
# Same as upstream Omarchy: the theme color and "follow the system" dark/light are browser policies,
# and --refresh-platform-policy makes an open browser reload them, so it recolors at once.
# Windows shows "Managed by your organization" while these are set; -Restore removes them.
$themeHex = $null
if (-not $Restore) {
  $upChromium = Join-Path $ThemeDir 'chromium.theme'
  $rgb = if (Test-Path $upChromium) { (Get-Content $upChromium -Raw).Trim() } else { (HexToRgb $T.background) -replace ';', ',' }
  try { $themeHex = '#{0:x2}{1:x2}{2:x2}' -f @($rgb -split ',' | ForEach-Object { [int]$_.Trim() }) } catch { $themeHex = $T.background }
}
$pf86 = ${env:ProgramFiles(x86)}
$found = @(foreach ($br in @(
  @{ App = 'chrome'; Label = 'Chrome'; Key = 'SOFTWARE\Policies\Google\Chrome'; Exe = "$env:ProgramFiles\Google\Chrome\Application\chrome.exe", "$pf86\Google\Chrome\Application\chrome.exe", "$env:LOCALAPPDATA\Google\Chrome\Application\chrome.exe" },
  @{ App = 'chromium'; Label = 'Chromium'; Key = 'SOFTWARE\Policies\Chromium'; Exe = "$env:LOCALAPPDATA\Chromium\Application\chrome.exe", "$env:ProgramFiles\Chromium\Application\chrome.exe" },
  @{ App = 'edge'; Label = 'Edge'; Key = 'SOFTWARE\Policies\Microsoft\Edge'; Exe = "$pf86\Microsoft\Edge\Application\msedge.exe", "$env:ProgramFiles\Microsoft\Edge\Application\msedge.exe" },
  @{ App = 'brave'; Label = 'Brave'; Key = 'SOFTWARE\Policies\BraveSoftware\Brave'; Exe = "$env:ProgramFiles\BraveSoftware\Brave-Browser\Application\brave.exe", "$env:LOCALAPPDATA\BraveSoftware\Brave-Browser\Application\brave.exe" }
)) {
  if (-not (Use-App $br.App)) { continue }
  $br.Exe = $br.Exe | Where-Object { Test-Path $_ } | Select-Object -First 1
  if ($br.Exe -or (Test-Path "HKCU:\$($br.Key)")) { $br }
})

function Set-BrowserPolicy($br) {
  $k = "HKCU:\$($br.Key)"
  if ($Restore) {
    foreach ($n in 'BrowserThemeColor', 'BrowserColorScheme') { if ($null -ne (Get-ItemProperty $k -ErrorAction SilentlyContinue).$n) { Remove-ItemProperty $k -Name $n -ErrorAction Stop } }
  } else {
    if (-not (Test-Path $k)) { New-Item $k -Force -ErrorAction Stop | Out-Null }
    Set-ItemProperty $k -Name 'BrowserThemeColor' -Value $themeHex -Type String -ErrorAction Stop
    Set-ItemProperty $k -Name 'BrowserColorScheme' -Value 'device' -Type String -ErrorAction Stop
  }
}

function Get-BrowserPolicy($br) {
  $k = "HKCU:\$($br.Key)"
  $cur = Get-ItemProperty $k -ErrorAction SilentlyContinue
  return @{ color = $cur.BrowserThemeColor; scheme = $cur.BrowserColorScheme }
}
function BrowserUpToDate($br) {
  $cur = Get-BrowserPolicy $br
  return ($cur.color -eq $themeHex) -and ($cur.scheme -eq 'device')
}
function RestoreUpToDate($br) {
  $cur = Get-BrowserPolicy $br
  return (-not $cur.color) -and (-not $cur.scheme)
}

$needAdmin = @()
$changed = @{}
foreach ($br in $found) {
  if ($Restore) {
    if (RestoreUpToDate $br) { $changed[$br.Label] = $false } else {
      try { Set-BrowserPolicy $br; $changed[$br.Label] = $true } catch {
        if ($_.Exception -is [UnauthorizedAccessException] -or $_.Exception -is [Security.SecurityException]) { $needAdmin += $br }
        else { Write-Warning "$($br.Label) policy failed: $_" }
      }
    }
  } else {
    if (BrowserUpToDate $br) { $changed[$br.Label] = $false } else {
      try { Set-BrowserPolicy $br; $changed[$br.Label] = $true } catch {
        if ($_.Exception -is [UnauthorizedAccessException] -or $_.Exception -is [Security.SecurityException]) { $needAdmin += $br }
        else { Write-Warning "$($br.Label) policy failed: $_" }
      }
    }
  }
}

# HKCU\SOFTWARE\Policies only takes admin writes. Ask once (one UAC prompt) to create the browser keys
# and let this user write them, so later theme switches never prompt again.
if ($needAdmin.Count -and -not $env:OMARCHY_TEST) {
  $me = [Security.Principal.WindowsIdentity]::GetCurrent()
  $cmds = foreach ($br in $needAdmin) {
    $k = "Registry::HKEY_USERS\$($me.User.Value)\$($br.Key)"
    "if (-not (Test-Path '$k')) { New-Item '$k' -Force | Out-Null }; `$a = Get-Acl '$k'; `$a.AddAccessRule((New-Object Security.AccessControl.RegistryAccessRule([Security.Principal.SecurityIdentifier]'$($me.User.Value)', 'FullControl', 'ContainerInherit', 'None', 'Allow'))); Set-Acl '$k' `$a"
  }
  $enc = [Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes(($cmds -join "`n")))
  try { Start-Process powershell -Verb RunAs -Wait -WindowStyle Hidden -ArgumentList '-NoProfile', '-EncodedCommand', $enc -ErrorAction Stop } catch {}
  foreach ($br in $needAdmin) {
    try { Set-BrowserPolicy $br; $changed[$br.Label] = $true } catch { Write-Host "  $($br.Label) skipped: the admin prompt was declined" -ForegroundColor Yellow; $found = @($found | Where-Object { $_ -ne $br }) }
  }
}

foreach ($br in $found) {
  if (-not $changed[$br.Label]) { Write-Host "  $($br.Label) -> already set" -ForegroundColor DarkGray; continue }
  $live = $br.Exe -and (Get-Process ([IO.Path]::GetFileNameWithoutExtension($br.Exe)) -ErrorAction SilentlyContinue | Where-Object { try { $_.Path -eq $br.Exe } catch { $false } })
  # an open browser gets the command line, reloads its policies and exits the new process at once
  if ($live) { Start-Process $br.Exe -ArgumentList '--refresh-platform-policy', '--no-startup-window' }
  $what = if ($Restore) { 'Omarchy color removed' } else { "$themeHex, dark/light follows Windows" }
  Write-Host "  $($br.Label) -> $what$(if ($live) { ' (updated live)' })" -ForegroundColor Green
}
