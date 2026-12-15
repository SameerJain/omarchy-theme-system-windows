# Sourced by scripts\Set-OmarchyTheme.ps1, which provides $T, $Restore, $O, $B and the helpers.
# ---------- Windows dark mode + accent ----------
try {
  $dwm = "HKCU:\SOFTWARE\Microsoft\Windows\DWM"
  $per = "HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Themes\Personalize"
  $acc = "HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\Accent"
  Ensure-Key $dwm; Ensure-Key $per; Ensure-Key $acc
  # 8-entry AccentPalette (R,G,B,0x00 each). idx3 = accent, idx4 = taskbar shade.
  function Get-Rgb($hex) { $h = ([string]$hex).TrimStart('#'); return @([Convert]::ToInt32($h.Substring(0,2),16), [Convert]::ToInt32($h.Substring(2,2),16), [Convert]::ToInt32($h.Substring(4,2),16)) }
  function Mix-Rgb($a, $b, $wa) { return @(0,1,2 | ForEach-Object { [int][Math]::Round($a[$_] * $wa + $b[$_] * (1 - $wa)) }) }
  function Rgb-Dword($rgb) { return [Convert]::ToUInt32(("FF" + ("{0:X2}{1:X2}{2:X2}" -f $rgb[2], $rgb[1], $rgb[0])), 16) }
  function Set-ImmersiveBroadcast {
    try {
      Use-Native
      $r = [UIntPtr]::Zero
      [OmarchyNative]::SendMessageTimeout([IntPtr]0xffff, 0x1A, [UIntPtr]::Zero, "ImmersiveColorSet", 2, 1000, [ref]$r) | Out-Null
    } catch {}
  }
  if ($Restore) {
    # put back every value that was captured before the first apply, including ones
    # we never write ourselves (e.g. EnableTransparency); byte arrays need -Type Binary
    foreach ($pair in @(@($B.dwmValues, 'HKCU:\SOFTWARE\Microsoft\Windows\DWM'), @($B.personalizeValues, 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Themes\Personalize'), @($B.accentValues, 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\Accent'))) {
      if (-not $pair[0]) { continue }
      foreach ($p in $pair[0].PSObject.Properties) {
        try {
          if ($p.Value -is [Array] -and $p.Name -eq 'AccentPalette') { Set-ItemProperty $pair[1] -Name $p.Name -Value ([byte[]]$p.Value) -Type Binary }
          else { Set-ItemProperty $pair[1] -Name $p.Name -Value $p.Value }
        } catch {}
      }
    }
    Set-ItemProperty $dwm -Name "AccentColor" -Value ([Convert]::ToUInt32($O.defaultAccentDword.Substring(2), 16)) -Type DWord
    Set-ItemProperty $dwm -Name "ColorizationColor" -Value ([Convert]::ToUInt32($B.colorizationColor.Substring(2), 16)) -Type DWord
    Set-ItemProperty $dwm -Name "ColorPrevalence" -Value 0 -Type DWord  # not captured; 0 is the Windows default
    Set-ItemProperty $per -Name "AppsUseLightTheme" -Value $O.appsUseLightTheme -Type DWord
    Set-ItemProperty $per -Name "SystemUsesLightTheme" -Value $O.systemUsesLightTheme -Type DWord
    Set-ItemProperty $per -Name "ColorPrevalence" -Value $O.personalizeColorPrevalence -Type DWord
    # default Windows 11 palette (blue): AccentColorMenu 0xFFD47800, StartColorMenu 0xFFC06700
    $defPal = [byte[]]("99 eb ff 00 4c c2 ff 00 00 91 f8 00 00 78 d4 00 00 67 c0 00 00 3e 92 00 00 1a 68 00 f7 63 0c 00" -split ' ' | ForEach-Object { [Convert]::ToByte($_, 16) })
    Set-ItemProperty $acc -Name "AccentPalette" -Value $defPal -Type Binary
    Set-ItemProperty $acc -Name "AccentColorMenu" -Value ([Convert]::ToUInt32("FFD47800", 16)) -Type DWord
    Set-ItemProperty $acc -Name "StartColorMenu" -Value ([Convert]::ToUInt32("FFC06700", 16)) -Type DWord
    Set-ImmersiveBroadcast
    Write-Host "  Windows accent -> default blue, accent on taskbar again" -ForegroundColor Green
  } else {
  $accentDword = HexToAccentDword $T.accent
  $light = $T.windows.personalizeAppsLight
  if ($null -eq $light) { $light = 0 }
  $sysLight = $T.windows.personalizeSystemLight
  if ($null -eq $sysLight) { $sysLight = 0 }
  $taskPrev = if ([int]$sysLight -eq 0) { 1 } else { 0 }
  $curAccent = Get-Reg $dwm 'AccentColor' 0
  $curApps = Get-Reg $per 'AppsUseLightTheme' -1
  $curSys = Get-Reg $per 'SystemUsesLightTheme' -1
  $curPrev = Get-Reg $per 'ColorPrevalence' -1
  if (($curAccent -eq $accentDword) -and ($curApps -eq [int]$light) -and ($curSys -eq [int]$sysLight) -and ($curPrev -eq $taskPrev)) {
    Write-Host "  Windows accent -> $($T.accent) (already set)" -ForegroundColor DarkGray
  } else {
  Set-ItemProperty -Path "HKCU:\SOFTWARE\Microsoft\Windows\DWM" -Name "AccentColor" -Value $accentDword -Type DWord
  Set-ItemProperty -Path "HKCU:\SOFTWARE\Microsoft\Windows\DWM" -Name "ColorPrevalence" -Value 1 -Type DWord
  Set-ItemProperty -Path "HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Themes\Personalize" -Name "AppsUseLightTheme" -Value ([int]$light) -Type DWord
  Set-ItemProperty -Path "HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Themes\Personalize" -Name "SystemUsesLightTheme" -Value ([int]$sysLight) -Type DWord
  # Taskbar shows accent only in dark mode (Windows blocks it in light mode), so follow systemLight.
  Set-ItemProperty -Path "HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Themes\Personalize" -Name "ColorPrevalence" -Value $taskPrev -Type DWord
  # AccentPalette: idx0-2 accent tints, idx3 accent, idx4 taskbar shade (75% bg + 25% accent), idx5-6 darker, idx7 bg.
  $aRgb = Get-Rgb $T.accent; $bgRgb = Get-Rgb $T.background; $wht = @(255,255,255); $blk = @(0,0,0)
  $palRgb = @((Mix-Rgb $aRgb $wht 0.2), (Mix-Rgb $aRgb $wht 0.4), (Mix-Rgb $aRgb $wht 0.7), $aRgb, (Mix-Rgb $aRgb $bgRgb 0.25), (Mix-Rgb $aRgb $blk 0.6), (Mix-Rgb $aRgb $blk 0.35), $bgRgb)
  $palBytes = New-Object byte[] 32
  for ($i = 0; $i -lt 8; $i++) { $palBytes[$i*4] = $palRgb[$i][0]; $palBytes[$i*4+1] = $palRgb[$i][1]; $palBytes[$i*4+2] = $palRgb[$i][2]; $palBytes[$i*4+3] = 0 }
  Set-ItemProperty $acc -Name "AccentPalette" -Value ([byte[]]$palBytes) -Type Binary
  Set-ItemProperty $acc -Name "AccentColorMenu" -Value (Rgb-Dword $aRgb) -Type DWord
  Set-ItemProperty $acc -Name "StartColorMenu" -Value (Rgb-Dword $palRgb[4]) -Type DWord
  Set-ImmersiveBroadcast
  Write-Host "  Windows accent -> $($T.accent) | dark mode (appsLight=$light) taskbar shade applied live" -ForegroundColor Green
  }
  }
} catch { Write-Warning "Windows accent failed: $_" }

# ---------- Wallpaper ----------
try {
  # Omarchy's own art lives in themes\<theme>\backgrounds\; themes without any keep the current wallpaper.
  # -Wallpaper <path> forces one image; -Wallpaper keep skips the wallpaper step entirely.
  if ($Wallpaper -eq "keep") { Write-Host "  Wallpaper kept as-is (-Wallpaper keep)" -ForegroundColor DarkGray }
  else {
  if ($Wallpaper -ne "" -and (Test-Path $Wallpaper)) { $wall = $Wallpaper; $allWalls = @($Wallpaper) }
  else { $allWalls = @(Get-ChildItem (Join-Path $ThemeDir 'backgrounds') -File -ErrorAction SilentlyContinue | Sort-Object Name | ForEach-Object { $_.FullName }); $wall = $allWalls | Select-Object -First 1 }
  # 6 = Fit: show the whole image without cropping/zooming it to fill the screen
  $style = "6"
  if ($Restore) { $wall = $B.wallpaper; $style = $O.wallpaperStyle; $allWalls = @() }
  if ($wall -and (Test-Path $wall)) {
    $desk = "HKCU:\Control Panel\Desktop"
    $curWall = Get-Reg $desk 'Wallpaper' ''
    $curStyle = [string](Get-Reg $desk 'WallpaperStyle' '')
    $curTile = [string](Get-Reg $desk 'TileWallpaper' '')
    # multi-monitor: spread the theme's backgrounds across displays when there are several
    if ((-not $Restore) -and $allWalls.Count -gt 1 -and $Wallpaper -eq '') {
      Use-Native
      $mons = [OmarchyNative]::MonitorCount()
      if ($mons -gt 1 -and [OmarchyNative]::SetWallpaperPerMonitor([string[]]$allWalls, $true)) {
        Set-ItemProperty -Path $desk -Name "Wallpaper" -Value $wall
        Set-ItemProperty -Path $desk -Name "WallpaperStyle" -Value $style
        Set-ItemProperty -Path $desk -Name "TileWallpaper" -Value "0"
        Write-Host "  Wallpaper -> $($allWalls.Count) backgrounds spread over $mons displays (fit)" -ForegroundColor Green
        return
      }
    }
    if (-not $Restore -and ($curWall -eq $wall) -and ($curStyle -eq $style) -and ($curTile -eq '0')) {
      Write-Host "  Wallpaper -> already $wall" -ForegroundColor DarkGray
    } else {
    Use-Native
    Set-ItemProperty -Path $desk -Name "Wallpaper" -Value $wall
    Set-ItemProperty -Path $desk -Name "WallpaperStyle" -Value $style
    Set-ItemProperty -Path $desk -Name "TileWallpaper" -Value "0"
    [OmarchyNative]::SystemParametersInfo(20, 0, $wall, 3) | Out-Null
    Write-Host "  Wallpaper -> $wall" -ForegroundColor Green
    }
  } elseif ($Restore) { Write-Host "  Original wallpaper missing: $wall, skipped" -ForegroundColor Yellow }
  else { Write-Host "  No Omarchy wallpaper for $Theme, current one kept" -ForegroundColor DarkGray }
  }
} catch { Write-Warning "Wallpaper failed: $_" }
