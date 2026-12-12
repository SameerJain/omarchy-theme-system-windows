# Omarchy for Windows - theme applier
# Usage: powershell -ExecutionPolicy Bypass -File Set-OmarchyTheme.ps1 -Theme tokyo-night
#        pwsh -NoProfile -File Set-OmarchyTheme.ps1 -Theme nord
#        Set-OmarchyTheme.ps1 -Restore [-Apps vscode,icons]   puts back what was there before Omarchy
param(
  [string]$Theme = "tokyo-night",
  [switch]$RestartApps,
  [string]$Apps = "all",
  [switch]$Restore,
  [string]$Wallpaper = ""
)

$ErrorActionPreference = "Continue"
# PS 5.1 reads files without a byte-order mark as ANSI, which garbles anything past plain English
$PSDefaultParameterValues['Get-Content:Encoding'] = 'UTF8'
$Root = Split-Path -Parent $PSScriptRoot
if (-not $Root -or $Root -eq "") { throw "Could not resolve the Omarchy project folder from the applier path." }
. (Join-Path $PSScriptRoot 'Theme.ps1')
. (Join-Path $PSScriptRoot 'Colors.ps1')
# each theme is an Omarchy theme folder: themes\<name>\colors.toml, backgrounds\, optional per-app files
$ThemeDir = Join-Path $Root "themes\$Theme"
if (-not (Test-Path (Join-Path $ThemeDir 'colors.toml'))) {
  Write-Error "Theme not found: $ThemeDir. Available: $((Get-OmarchyThemes $Root | ForEach-Object { $_.name }) -join ', ')"
  exit 1
}
$T = Import-OmarchyTheme $ThemeDir
$Muted = Get-Muted $T
# names ignore case here, so a section writing $root would move the project folder for every section after it
Set-Variable Root, T, Muted, ThemeDir -Option ReadOnly
# spaces too: -Apps a,b typed inside PowerShell arrives as "a b"
$AppSet = @($Apps -split '[,\s]+' | ForEach-Object { $_.Trim().ToLower() } | Where-Object { $_ -ne '' })
function Use-App($n) { return ($AppSet -contains 'all') -or ($AppSet -contains $n) }
# OMARCHY_BASELINE lets the tests use a throwaway baseline instead of this machine's
$baselinePath = if ($env:OMARCHY_BASELINE) { $env:OMARCHY_BASELINE } else { Join-Path $Root "factory\baseline.json" }
# VS Code and Cursor settings are JSONC: edit only the theme line so comments and layout survive.
function Get-JsoncTheme($path) {
  if ((Test-Path $path) -and ([IO.File]::ReadAllText((Convert-Path $path)) -match '"workbench\.colorTheme"\s*:\s*"([^"]*)"')) { return $Matches[1] }
  return $null
}
function Set-JsoncTheme($path, $name) {
  $path = Convert-Path $path
  $raw = [IO.File]::ReadAllText($path)
  $rx = '"workbench\.colorTheme"\s*:\s*"[^"]*"'
  if ($null -eq $name) { $raw = $raw -replace ('(?m)^[ \t]*' + $rx + '[ \t]*,?[ \t]*\r?\n'), '' }
  elseif ($raw -match $rx) { $raw = ([regex]$rx).Replace($raw, { param($m) '"workbench.colorTheme": "' + $name + '"' }, 1) }
  else {
    $nl = if ($raw -match "`r`n") { "`r`n" } else { "`n" }
    $raw = ([regex]'\{').Replace($raw, { param($m) "{$nl  `"workbench.colorTheme`": `"$name`"," }, 1)
  }
  [IO.File]::WriteAllText($path, $raw, (New-Object Text.UTF8Encoding $false))
}
# Fills an Omarchy upstream template ({{ background }}, {{ color0 }}..{{ color15 }}, ...) from the theme palette.
function Render-Template($name) {
  $tpl = [IO.File]::ReadAllText((Join-Path $Root "templates\$name"))
  $map = @{ background = $T.background; foreground = $T.foreground; accent = $T.accent; cursor = $T.cursor
    selection_background = $T.selectionBackground; selection_foreground = $T.selectionForeground }
  $ansi = 'black','red','green','yellow','blue','magenta','cyan','white'
  for ($i = 0; $i -lt 8; $i++) { $map["color$i"] = $T.($ansi[$i]); $map["color$($i + 8)"] = $T.('bright' + $ansi[$i].Substring(0,1).ToUpper() + $ansi[$i].Substring(1)) }
  return [regex]::Replace($tpl, '\{\{\s*(\w+)\s*\}\}', { param($m) $v = $map[$m.Groups[1].Value]; if ($v) { $v } else { $m.Value } })
}
# the first apply on a machine records what -Restore puts back, before anything is changed
function Get-Reg($k, $n, $d) { try { $v = (Get-ItemProperty $k -Name $n -ErrorAction Stop).$n; if ($null -ne $v) { return $v } } catch {}; return $d }
function Save-Baseline {
  $dwm = "HKCU:\SOFTWARE\Microsoft\Windows\DWM"; $per = "HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Themes\Personalize"
  $clsid = "HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\CLSID"
  $bin = "$clsid\{645FF040-5081-101B-9F08-00AA002F954E}\DefaultIcon"
  $vsTheme = Get-JsoncTheme "$env:APPDATA\Code\User\settings.json"
  $cuTheme = Get-JsoncTheme "$env:APPDATA\Cursor\User\settings.json"
  $flTheme = 'Win11Light'
  try { $flTheme = (Get-Content "$env:APPDATA\FlowLauncher\Settings\Settings.json" -Raw -ErrorAction Stop | ConvertFrom-Json).Theme } catch {}
  $ptTheme = 'system'
  try { $v = (Get-Content "$env:LOCALAPPDATA\Microsoft\PowerToys\settings.json" -Raw -ErrorAction Stop | ConvertFrom-Json).theme; if ($v) { $ptTheme = $v } } catch {}
  $tables = [ordered]@{}
  for ($i = 0; $i -lt 16; $i++) { $n = "ColorTable{0:D2}" -f $i; $v = Get-Reg "HKCU:\Console" $n $null; if ($null -ne $v) { $tables[$n] = $v } }
  $base = [ordered]@{
    observedOriginals = [ordered]@{
      vscodeTheme = $vsTheme
      cursorTheme = $cuTheme
      defaultAccentDword = "0x{0:X8}" -f (Get-Reg $dwm 'AccentColor' (0xFFD47800))
      appsUseLightTheme = Get-Reg $per 'AppsUseLightTheme' 1
      systemUsesLightTheme = Get-Reg $per 'SystemUsesLightTheme' 0
      personalizeColorPrevalence = Get-Reg $per 'ColorPrevalence' 0
      wallpaperStyle = Get-Reg "HKCU:\Control Panel\Desktop" 'WallpaperStyle' '10'
      flowLauncherTheme = $flTheme
      powertoysTheme = $ptTheme
    }
    colorizationColor = "0x{0:X8}" -f (Get-Reg $dwm 'ColorizationColor' (0xC40078D4))
    wallpaper = Get-Reg "HKCU:\Control Panel\Desktop" 'Wallpaper' ''
    console = [ordered]@{ colorTables = $tables; ScreenColors = Get-Reg "HKCU:\Console" 'ScreenColors' 7; PopupColors = Get-Reg "HKCU:\Console" 'PopupColors' 245 }
    icons = [ordered]@{
      thisPC = Get-Reg "$clsid\{20D04FE0-3AEA-1069-A2D8-08002B30309D}\DefaultIcon" '(default)' '%SystemRoot%\System32\imageres.dll,-109'
      recycleEmpty = Get-Reg $bin 'empty' '%SystemRoot%\System32\imageres.dll,-55'
      recycleFull = Get-Reg $bin 'full' '%SystemRoot%\System32\imageres.dll,-54'
    }
    shellIconsPresent = Test-Path "HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\Shell Icons"
  }
  New-Item (Split-Path $baselinePath) -ItemType Directory -Force | Out-Null
  $base | ConvertTo-Json -Depth 5 | Set-Content $baselinePath -Encoding UTF8
  Write-Host "  Restore baseline saved -> $baselinePath" -ForegroundColor DarkGray
}
if (-not $Restore -and -not (Test-Path $baselinePath)) { try { Save-Baseline } catch { Write-Warning "Could not save a restore baseline: $_" } }
if ($Restore) {
  if (-not (Test-Path $baselinePath)) {
    Write-Error "No local restore baseline was found at $baselinePath. It is saved on this machine's first apply, so there is nothing recorded to restore yet."
    exit 1
  }
  $B = Get-Content $baselinePath -Raw | ConvertFrom-Json
  $O = $B.observedOriginals
  Write-Host "Restoring pre-Omarchy originals ... (apps: $Apps)" -ForegroundColor Cyan
} else { Write-Host "Applying Omarchy theme: $($T.displayName) ... (apps: $Apps)" -ForegroundColor Cyan }

$LogDir = Join-Path $Root "logs"
if (-not (Test-Path $LogDir)) { New-Item $LogDir -ItemType Directory -Force | Out-Null }
$LogName = if ($Restore) { "restore" } else { "apply-$Theme" }
try { Start-Transcript -Path (Join-Path $LogDir ("$LogName-" + (Get-Date -Format 'yyyyMMdd-HHmmss') + ".log")) -Append | Out-Null } catch {}

# a theme whose extension isn't installed makes the editor fall back to its default, so check first
function Theme-ExtReady($cli) {
  if (-not $T.vscode.colorTheme) { return $false }
  $ext = $T.vscode.extension
  if (-not $ext) { return $true }
  if (-not (Get-Command $cli -ErrorAction SilentlyContinue)) { return $true }
  if ((& $cli --list-extensions) -contains $ext) { return $true }
  Write-Host "  $cli theme kept: install $ext for $($T.vscode.colorTheme)" -ForegroundColor Yellow
  return $false
}

# New-Item -Force on a registry key that exists wipes all its values, so only create missing keys.
function Ensure-Key($k) { if (-not (Test-Path $k)) { New-Item $k -Force | Out-Null } }

function Backup-File($Path) {
  if (-not (Test-Path $Path)) { return }
  $bak = "$Path.bak-omarchy"
  # the first backup holds the pre-Omarchy original; later copies would only pile up themed states
  if (Test-Path $bak) { return }
  # a file we created holds no original, and backing it up would make restore put our version back
  if ((Get-Content $Path -TotalCount 1 -ErrorAction SilentlyContinue) -match 'created by Omarchy for Windows') { return }
  try { if ((Get-Item $Path).Length -eq 0) { Write-Host "  skip backup (empty file): $Path" -ForegroundColor Yellow; return } } catch {}
  if ($Path -like "*.json") {
    try { Get-Content $Path -Raw -Encoding UTF8 | ConvertFrom-Json | Out-Null }
    catch { Write-Host "  skip backup (invalid JSON): $Path" -ForegroundColor Yellow; return }
  }
  Copy-Item $Path $bak -Force
  Write-Host "  backup: $bak" -ForegroundColor DarkGray
}

function HexToAccentDword($hex) {
  $h = $hex.TrimStart('#')
  $r = $h.Substring(0,2); $g = $h.Substring(2,2); $b = $h.Substring(4,2)
  # Registry AccentColor = 0xFF + BB + GG + RR
  $dwordHex = "FF" + $b + $g + $r
  return [Convert]::ToUInt32($dwordHex, 16)
}

function HexToRgb($hex) {
  $h = ([string]$hex).TrimStart('#')
  if ($h.Length -ne 6) { return "255;255;255" }
  return "$([Convert]::ToInt32($h.Substring(0,2),16));$([Convert]::ToInt32($h.Substring(2,2),16));$([Convert]::ToInt32($h.Substring(4,2),16))"
}

function Get-BaselineProp($obj, $name) {
  $p = $obj.PSObject.Properties[$name]
  if ($p) { return $p.Value } else { return $null }
}

# ---------- 1. Windows Terminal ----------
if (Use-App 'terminal') {
try {
  $wtPath = "$env:LOCALAPPDATA\Packages\Microsoft.WindowsTerminal_8wekyb3d8bbwe\LocalState\settings.json"
  if (Test-Path $wtPath) {
    Backup-File $wtPath
    $wt = Get-Content $wtPath -Raw | ConvertFrom-Json
    $schemeName = $T.windowsTerminal.schemeName
    $scheme = @{
      name = $schemeName
      background = $T.background
      foreground = $T.foregroundBright
      cursorColor = $T.cursor
      selectionBackground = $T.selectionBackground
      black = $T.black; red = $T.red; green = $T.green; yellow = $T.yellow
      blue = $T.blue; purple = $T.magenta; cyan = $T.cyan; white = $T.white
      brightBlack = $T.brightBlack; brightRed = $T.brightRed; brightGreen = $T.brightGreen; brightYellow = $T.brightYellow
      brightBlue = $T.brightBlue; brightPurple = $T.brightMagenta; brightCyan = $T.brightCyan; brightWhite = $T.brightWhite
    }
    if (-not $wt.schemes) { $wt | Add-Member -NotePropertyName schemes -NotePropertyValue @() }
    # remove old Omarchy schemes, keep others
    $wt.schemes = @($wt.schemes | Where-Object { $_.name -notlike "Omarchy *" })
    if ($Restore) {
      # the original defaults had no colorScheme; later font changes stay
      if ($wt.profiles.defaults.colorScheme -like "Omarchy *") { $wt.profiles.defaults.PSObject.Properties.Remove('colorScheme') }
      $schemeName = "original"
    } else {
      $wt.schemes += $scheme
      # set as default for all profiles
      if (-not $wt.profiles.defaults) { $wt.profiles | Add-Member -NotePropertyName defaults -NotePropertyValue @{} }
      if ($wt.profiles.defaults -is [string]) { $wt.profiles.defaults = @{} }
      $wt.profiles.defaults | Add-Member -NotePropertyName colorScheme -NotePropertyValue $schemeName -Force
    }
    $wt | ConvertTo-Json -Depth 20 | Set-Content $wtPath -Encoding UTF8
    Write-Host "  Windows Terminal -> $schemeName" -ForegroundColor Green
  } else { Write-Host "  Windows Terminal settings not found, skipped" -ForegroundColor Yellow }
} catch { Write-Warning "Windows Terminal failed: $_" }
}

# ---------- 2. VS Code ----------
if (Use-App 'vscode') {
try {
  $vsPath = "$env:APPDATA\Code\User\settings.json"
  if (Test-Path $vsPath) {
    Backup-File $vsPath
    if ($Restore) {
      Set-JsoncTheme $vsPath $O.vscodeTheme
      Write-Host "  VS Code -> $(if ($O.vscodeTheme) { $O.vscodeTheme } else { 'default theme' })" -ForegroundColor Green
    } else {
    # Omarchy upstream sets only the theme name and installs its extension, which themes the whole workbench.
    $ext = $T.vscode.extension
    if ($ext) {
      try {
        $codeCmd = (Get-Command code -ErrorAction SilentlyContinue).Source
        # collect first: piping into Select-Object -First stops the installer half way
        if ($codeCmd) { $out = @(& $codeCmd --install-extension $ext 2>&1); Write-Host "  VS Code ext: $($out[-1])" -ForegroundColor DarkGray }
        else { Write-Host "  VS Code ext '$ext' not auto-installed (run: code --install-extension $ext)" -ForegroundColor Yellow }
      } catch { Write-Host "  VS Code ext install skipped: $_" -ForegroundColor Yellow }
    }
    if (Theme-ExtReady code) {
      Set-JsoncTheme $vsPath $T.vscode.colorTheme
      Write-Host "  VS Code -> $($T.vscode.colorTheme)" -ForegroundColor Green
    }
    }
  } else { Write-Host "  VS Code settings not found, skipped" -ForegroundColor Yellow }
} catch { Write-Warning "VS Code failed: $_" }
}

# ---------- 3. Windows dark mode + accent ----------
if (Use-App 'windows') {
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
      Add-Type -TypeDefinition @"
using System;
using System.Runtime.InteropServices;
public class OmarchyImmersive {
  [DllImport("user32.dll", SetLastError=true, CharSet=CharSet.Auto)]
  public static extern IntPtr SendMessageTimeout(HandleRef hWnd, uint Msg, UIntPtr wParam, string lParam, uint fuFlags, uint uTimeout, out UIntPtr lpdwResult);
}
"@ -ErrorAction SilentlyContinue
      $r = [UIntPtr]::Zero
      [OmarchyImmersive]::SendMessageTimeout((New-Object Runtime.InteropServices.HandleRef $null, ([IntPtr]0xffff)), 0x1A, [UIntPtr]::Zero, "ImmersiveColorSet", 2, 5000, [ref]$r) | Out-Null
    } catch {}
  }
  if ($Restore) {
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
  Set-ItemProperty -Path "HKCU:\SOFTWARE\Microsoft\Windows\DWM" -Name "AccentColor" -Value $accentDword -Type DWord
  Set-ItemProperty -Path "HKCU:\SOFTWARE\Microsoft\Windows\DWM" -Name "ColorPrevalence" -Value 1 -Type DWord
  $light = $T.windows.personalizeAppsLight
  if ($null -eq $light) { $light = 0 }
  $sysLight = $T.windows.personalizeSystemLight
  if ($null -eq $sysLight) { $sysLight = 0 }
  Set-ItemProperty -Path "HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Themes\Personalize" -Name "AppsUseLightTheme" -Value ([int]$light) -Type DWord
  Set-ItemProperty -Path "HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Themes\Personalize" -Name "SystemUsesLightTheme" -Value ([int]$sysLight) -Type DWord
  # Taskbar shows accent only in dark mode (Windows blocks it in light mode), so follow systemLight.
  $taskPrev = if ([int]$sysLight -eq 0) { 1 } else { 0 }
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
} catch { Write-Warning "Windows accent failed: $_" }
}

# ---------- 4. Wallpaper ----------
if (Use-App 'windows') {
try {
  # Omarchy's own art lives in themes\<theme>\backgrounds\; themes without any keep the current wallpaper.
  # -Wallpaper <path> forces one image; -Wallpaper keep skips the wallpaper step entirely.
  if ($Wallpaper -eq "keep") { Write-Host "  Wallpaper kept as-is (-Wallpaper keep)" -ForegroundColor DarkGray }
  else {
  if ($Wallpaper -ne "" -and (Test-Path $Wallpaper)) { $wall = $Wallpaper }
  else { $wall = Get-ChildItem (Join-Path $ThemeDir 'backgrounds') -File -ErrorAction SilentlyContinue | Sort-Object Name | Select-Object -First 1 -ExpandProperty FullName }
  $style = "10"
  if ($Restore) { $wall = $B.wallpaper; $style = $O.wallpaperStyle }
  if ($wall -and (Test-Path $wall)) {
    Add-Type @"
using System.Runtime.InteropServices;
public class Wall {
  [DllImport("user32.dll", CharSet=CharSet.Auto)]
  public static extern int SystemParametersInfo(int uAction, int uParam, string lpvParam, int fuWinIni);
}
"@
    Set-ItemProperty -Path "HKCU:\Control Panel\Desktop" -Name "Wallpaper" -Value $wall
    Set-ItemProperty -Path "HKCU:\Control Panel\Desktop" -Name "WallpaperStyle" -Value $style
    Set-ItemProperty -Path "HKCU:\Control Panel\Desktop" -Name "TileWallpaper" -Value "0"
    [Wall]::SystemParametersInfo(20, 0, $wall, 3) | Out-Null
    Write-Host "  Wallpaper -> $wall" -ForegroundColor Green
  } elseif ($Restore) { Write-Host "  Original wallpaper missing: $wall, skipped" -ForegroundColor Yellow }
  else { Write-Host "  No Omarchy wallpaper for $Theme, current one kept" -ForegroundColor DarkGray }
  }
} catch { Write-Warning "Wallpaper failed: $_" }
}

# ---------- 5. Flow Launcher ----------
if (Use-App 'flow') {
try {
  $flPath = "$env:APPDATA\FlowLauncher\Settings\Settings.json"
  if (Test-Path $flPath) {
    Backup-File $flPath
    # a running Flow writes its in-memory settings back over ours, so stop it first (no documents to lose)
    $flProc = Get-Process Flow.Launcher -ErrorAction SilentlyContinue | Select-Object -First 1
    $flExe = $null; if ($flProc) { $flExe = $flProc.Path; $flProc | Stop-Process -Force; Start-Sleep -Milliseconds 800 }
    $fl = Get-Content $flPath -Raw | ConvertFrom-Json
    $fl.Theme = if ($Restore) { $O.flowLauncherTheme } else { $T.flowLauncher.theme }
    $fl | ConvertTo-Json -Depth 20 | Set-Content $flPath -Encoding UTF8
    if ($flExe) { Start-Process $flExe }
    Write-Host "  Flow Launcher -> $($fl.Theme)" -ForegroundColor Green
  }
} catch { Write-Warning "Flow Launcher failed: $_" }
}

# ---------- 6. YASB / GlazeWM (if installed, update colors; else configs already staged) ----------
if ((Use-App 'yasb') -and -not $Restore) {
try {
  $yasbStyles = "$env:USERPROFILE\.config\yasb\styles.css", "$env:LOCALAPPDATA\yasb\styles.css"
  $yasbHit = $false
  foreach ($p in $yasbStyles) {
    if (Test-Path $p) {
      Backup-File $p
      $css = Get-Content $p -Raw
      # naive but safe: prepend Omarchy variables comment; full restyle lives in staged config
      $header = "/* Omarchy $($T.displayName): bg $($T.background) fg $($T.foreground) accent $($T.accent) - applied $(Get-Date -Format s) */`n"
      if ($css -notlike "*Omarchy $($T.displayName)*") { ($header + $css) | Set-Content $p -Encoding UTF8 }
      $yasbHit = $true
    }
  }
  if ($yasbHit) { Write-Host "  YASB styles tagged (full restyle: see omarchy-windows\yasb\)" -ForegroundColor Green }
  else { Write-Host "  YASB not installed - ready config staged in omarchy-windows\yasb\" -ForegroundColor DarkGray }
} catch { Write-Warning "YASB hook failed: $_" }
}

# ---------- 7. Cursor editor (same engine as VS Code) ----------
if (Use-App 'cursor') {
try {
  $curPath = "$env:APPDATA\Cursor\User\settings.json"
  if (Test-Path $curPath) {
    Backup-File $curPath
    if ($Restore) {
      if ($O.PSObject.Properties['cursorTheme']) {
        Set-JsoncTheme $curPath $O.cursorTheme
        Write-Host "  Cursor -> $(if ($O.cursorTheme) { $O.cursorTheme } else { 'default theme' })" -ForegroundColor Green
      } else { Write-Host "  Cursor theme was not in this baseline, left as is" -ForegroundColor DarkGray }
    } elseif (Theme-ExtReady cursor) {
      # Same as VS Code: theme name only, the extension does the rest.
      Set-JsoncTheme $curPath $T.vscode.colorTheme
      Write-Host "  Cursor -> $($T.vscode.colorTheme)" -ForegroundColor Green
    }
  } else { Write-Host "  Cursor settings not found, skipped" -ForegroundColor DarkGray }
} catch { Write-Warning "Cursor failed: $_" }
}

# ---------- 8. PowerToys (lock dark to match Omarchy dark themes) ----------
if (Use-App 'powertoys') {
try {
  $ptPath = "$env:LOCALAPPDATA\Microsoft\PowerToys\settings.json"
  if (-not (Test-Path $ptPath)) { Write-Host "  PowerToys settings not found, skipped" -ForegroundColor DarkGray }
  else {
    $ptRaw = Get-Content $ptPath -Raw -Encoding UTF8
    if ([string]::IsNullOrWhiteSpace($ptRaw)) {
      Write-Host "  PowerToys settings empty (PowerToys will regenerate it on next launch), skipped" -ForegroundColor Yellow
    } else {
      $pt = $ptRaw | ConvertFrom-Json
      $want = "dark"
      if ($T.windows.personalizeAppsLight -eq 1) { $want = "light" }
      if ($Restore) { $want = $O.powertoysTheme }
      $cur = $null; try { $cur = $pt.theme } catch {}
      if ($cur -ne $want) {
        Backup-File $ptPath
        $pt | Add-Member -NotePropertyName theme -NotePropertyValue $want -Force
        $out = $pt | ConvertTo-Json -Depth 20
        [IO.File]::WriteAllText($ptPath, $out, (New-Object Text.UTF8Encoding $false))
        Write-Host "  PowerToys theme -> $want" -ForegroundColor Green
      } else { Write-Host "  PowerToys theme already $want" -ForegroundColor DarkGray }
    }
  }
} catch { Write-Warning "PowerToys failed: $_" }
}

# ---------- 9. PowerShell profiles (PSReadLine Tokyo Night block, idempotent) ----------
if (Use-App 'shell') {
try {
  $block = @"
# >>> Omarchy $($T.displayName) >>>
try {
  Set-PSReadLineOption -Colors @{ Command = '$($T.blue)'; Parameter = '$($T.cyan)'; String = '$($T.green)'; Operator = '$($T.magenta)'; Variable = '$($T.brightCyan)'; Member = '$($T.foregroundBright)'; Type = '$($T.yellow)'; Number = '$($T.brightYellow)'; Comment = '$Muted'; ContinuationPrompt = '$Muted'; Emphasis = '$($T.accent)'; Error = '$($T.red)'; Selection = '$($T.selectionBackground)' } -ErrorAction SilentlyContinue
  # Starship's init sets STARSHIP_SHELL; its prompt wins over this one
  if (-not `$env:STARSHIP_SHELL) {
    # truecolor escapes: Write-Host -ForegroundColor only takes the 16 console color names
    function global:prompt {
      `$e = [char]27
      "`$e[38;2;$(HexToRgb $T.green)m$([char]0x276F)`$e[38;2;$(HexToRgb $T.accent)m`$(Split-Path -Leaf (Get-Location))`$e[0m "
    }
  }
} catch {}
# <<< Omarchy $($T.displayName) <<<
"@
  $profiles = @(
    "$([Environment]::GetFolderPath('MyDocuments'))\PowerShell\Microsoft.PowerShell_profile.ps1",
    "$([Environment]::GetFolderPath('MyDocuments'))\PowerShell\Microsoft.VSCode_profile.ps1",
    "$([Environment]::GetFolderPath('MyDocuments'))\WindowsPowerShell\Microsoft.PowerShell_profile.ps1"
  )
  foreach ($prof in $profiles) {
    try {
      $dir = Split-Path $prof -Parent
      if (-not (Test-Path $dir)) { New-Item $dir -ItemType Directory -Force | Out-Null }
      if (Test-Path $prof) {
        $content = [string](Get-Content $prof -Raw)
        # remove any previous Omarchy block
        $content = $content -replace '(?s)# >>> Omarchy.*?# <<< Omarchy.*?<<<\r?\n?', ''
        Backup-File $prof
      } elseif ($Restore) { continue } else { $content = "" }
      $out = $content.TrimEnd() + "`r`n"
      if (-not $Restore) { $out += $block + "`r`n" }
      $out | Set-Content $prof -Encoding UTF8
      Write-Host "  PowerShell profile $(if ($Restore) { 'cleaned' } else { 'themed' }) -> $(Split-Path (Split-Path $prof -Parent) -Leaf)/$(Split-Path $prof -Leaf)" -ForegroundColor Green
    } catch { Write-Warning "Profile $prof failed: $_" }
  }
} catch { Write-Warning "PowerShell profiles failed: $_" }
}

# ---------- 10. Obsidian (per-theme snippet switch) ----------
if (Use-App 'obsidian') {
try {
  # Obsidian keeps appearance.json in memory and writes it back on exit, so close it first.
  # Close gently so it saves the note being typed; force only if it hangs.
  $obProcs = @(Get-Process Obsidian -ErrorAction SilentlyContinue)
  $obExe = $null
  if ($obProcs.Count -gt 0) {
    try { $obExe = $obProcs[0].Path } catch {}
    foreach ($p in $obProcs) { try { $p.CloseMainWindow() | Out-Null } catch {} }
    for ($i = 0; $i -lt 20 -and (Get-Process Obsidian -ErrorAction SilentlyContinue); $i++) { Start-Sleep -Milliseconds 500 }
    Get-Process Obsidian -ErrorAction SilentlyContinue | Stop-Process -Force
  }
  $vaults = @()
  try {
    $oj = Get-Content "$env:APPDATA\obsidian\obsidian.json" -Raw | ConvertFrom-Json
    foreach ($v in $oj.vaults.PSObject.Properties) { $vaults += $v.Value.path }
  } catch {}
  $vaults = $vaults | Select-Object -Unique
  foreach ($vault in $vaults) {
    $app = Join-Path $vault ".obsidian\appearance.json"
    $snip = Join-Path $vault ".obsidian\snippets\omarchy-$Theme.css"
    if (Test-Path (Split-Path $app -Parent)) {
      if (-not $Restore) {
        New-Item (Split-Path $snip) -ItemType Directory -Force | Out-Null
        [IO.File]::WriteAllText((Join-Path (Convert-Path (Split-Path $snip)) "omarchy-$Theme.css"), (Render-Template 'obsidian.css.tpl'), (New-Object Text.UTF8Encoding $false))
      }
      if (Test-Path $app) {
        Backup-File $app
        $aRaw = Get-Content $app -Raw
        $a = $aRaw | ConvertFrom-Json
        $sn = @($a.enabledCssSnippets | Where-Object { $_ -and $_ -notlike "omarchy-*" })
        if ($Restore) {
          # the original appearance.json had no baseTheme; snippet files stay, just switched off
          $a.PSObject.Properties.Remove('baseTheme')
          $sn = @($sn | Where-Object { $_ })
          if ($sn.Count -eq 0) { $a.PSObject.Properties.Remove('enabledCssSnippets') }
        } else {
          $sn += "omarchy-$Theme"
          if ($T.windows.personalizeAppsLight -eq 1) { $bt = "light" } else { $bt = "dark" }
          $a | Add-Member -NotePropertyName baseTheme -NotePropertyValue $bt -Force
        }
        if (-not ($Restore -and ($sn.Count -eq 0))) {
          $a | Add-Member -NotePropertyName enabledCssSnippets -NotePropertyValue $sn -Force
        }
        [IO.File]::WriteAllText($app, ($a | ConvertTo-Json -Depth 20), (New-Object Text.UTF8Encoding $false))
        $verify = ([IO.File]::ReadAllText($app) | ConvertFrom-Json).enabledCssSnippets -join ','
        # modern Obsidian keeps the light/dark mode in app.json, not appearance.json
        $aj = Join-Path (Split-Path $app -Parent) "app.json"
        if (Test-Path $aj) {
          Backup-File $aj
          $jo = Get-Content $aj -Raw | ConvertFrom-Json
          if ($Restore) { $btBack = Get-BaselineProp $O 'obsidianAppBaseTheme'; if (-not $btBack) { $btBack = 'dark' } }
          else { if ($T.windows.personalizeAppsLight -eq 1) { $btBack = 'light' } else { $btBack = 'dark' } }
          $jo | Add-Member -NotePropertyName baseTheme -NotePropertyValue $btBack -Force
          [IO.File]::WriteAllText($aj, ($jo | ConvertTo-Json -Depth 20), (New-Object Text.UTF8Encoding $false))
        }
        Write-Host "  Obsidian vault -> $(if ($Restore) { 'Omarchy snippet off' } else { "omarchy-$Theme [$verify]" }) ($vault)" -ForegroundColor Green
      }
    }
  }
  if ($obExe) { Start-Process $obExe }
} catch { Write-Warning "Obsidian failed: $_" }
}

# ---------- 12. Chromium browsers (toolbar tint + dark/light follows theme) ----------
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
  @{ App='edge'; Proc='msedge'; Pref="$env:LOCALAPPDATA\Microsoft\Edge\User Data\Default\Preferences"; Key='HKCU:\SOFTWARE\Policies\Microsoft\Edge'; Label='Edge' }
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

# ---------- 13. Zen Browser + Firefox (userChrome.css) ----------
# Firefox-based chrome is controlled by userChrome.css, not Chromium policy; Zen's sidebar selectors are inert in Firefox.
foreach ($fx in @(@{ App='zen'; Label='Zen Browser'; Dir="$env:APPDATA\zen" }, @{ App='firefox'; Label='Firefox'; Dir="$env:APPDATA\Mozilla\Firefox" })) {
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
          "#statuspanel-label { background: var(--omarchy-bg-dark) !important; color: var(--omarchy-fg) !important; border-color: var(--omarchy-accent) !important; }", $end) -join "`r`n"
        [IO.File]::WriteAllText($cssPath, ($css + $block + "`r`n"), (New-Object Text.UTF8Encoding $false))
        $ptext = [IO.File]::ReadAllText($prefsPath); $pref = 'user_pref("toolkit.legacyUserProfileCustomizations.stylesheets", true);'
        if ($ptext -match $prefRx) { $ptext = [regex]::Replace($ptext, $prefRx, { param($m) $pref }) }
        else { $ptext += $(if ($ptext -and $ptext -notmatch '\n$') { "`n" }) + $pref + "`n" }
        [IO.File]::WriteAllText($prefsPath, $ptext, (New-Object Text.UTF8Encoding $false))
        Write-Host "  $label -> $($T.displayName) chrome ($profile)" -ForegroundColor Green
      }
    }
    if (-not $Restore) { Write-Host "  ${label}: restart required to load userChrome.css" -ForegroundColor Yellow }
  }
} catch { Write-Warning "$label failed: $_" }
}

# ---------- 13b. Alacritty + WezTerm (palette files) ----------
$ansi = @($T.black, $T.red, $T.green, $T.yellow, $T.blue, $T.magenta, $T.cyan, $T.white)
$brights = @($T.brightBlack, $T.brightRed, $T.brightGreen, $T.brightYellow, $T.brightBlue, $T.brightMagenta, $T.brightCyan, $T.brightWhite)
$utf8 = New-Object Text.UTF8Encoding $false
if (Use-App 'alacritty') {
try {
  $alaDir = "$env:APPDATA\alacritty"; $alaCfg = Join-Path $alaDir 'alacritty.toml'; $alaTheme = Join-Path $alaDir 'omarchy.toml'
  $importLine = 'import = ["omarchy.toml"] # Omarchy'
  if (-not (Test-Path $alaDir)) { Write-Host "  Alacritty not found, skipped" -ForegroundColor DarkGray }
  elseif ($Restore) {
    if (Test-Path $alaCfg) { [IO.File]::WriteAllText($alaCfg, ([IO.File]::ReadAllText($alaCfg) -replace '(?m)^import = \["omarchy\.toml"\] # Omarchy\r?\n?', ''), $utf8) }
    Remove-Item $alaTheme -Force -ErrorAction SilentlyContinue
    Write-Host "  Alacritty -> Omarchy colors removed" -ForegroundColor Green
  } else {
    $names = 'black','red','green','yellow','blue','magenta','cyan','white'
    $toml = @("# created by Omarchy for Windows: $($T.displayName)",
      '[colors.primary]', "background = `"$($T.background)`"", "foreground = `"$($T.foreground)`"",
      '[colors.cursor]', "text = `"$($T.background)`"", "cursor = `"$($T.cursor)`"",
      '[colors.selection]', "text = `"$($T.selectionForeground)`"", "background = `"$($T.selectionBackground)`"", '[colors.normal]')
    for ($i = 0; $i -lt 8; $i++) { $toml += "$($names[$i]) = `"$($ansi[$i])`"" }
    $toml += '[colors.bright]'
    for ($i = 0; $i -lt 8; $i++) { $toml += "$($names[$i]) = `"$($brights[$i])`"" }
    [IO.File]::WriteAllLines($alaTheme, [string[]]$toml, $utf8)
    $cfg = if (Test-Path $alaCfg) { [IO.File]::ReadAllText($alaCfg) } else { '' }
    if ($cfg -match 'omarchy\.toml') { }
    elseif ($cfg -match '(?m)^\s*import\s*=') { Write-Host "  Alacritty: add `"omarchy.toml`" to your existing import list" -ForegroundColor Yellow }
    else { Backup-File $alaCfg; [IO.File]::WriteAllText($alaCfg, ($importLine + "`r`n" + $cfg), $utf8) }
    Write-Host "  Alacritty -> $($T.displayName) ($alaTheme)" -ForegroundColor Green
  }
} catch { Write-Warning "Alacritty failed: $_" }
}
if (Use-App 'wezterm') {
try {
  $wezDir = "$env:USERPROFILE\.config\wezterm"; $wezScheme = Join-Path $wezDir 'colors\Omarchy.toml'
  if (-not ((Test-Path $wezDir) -or (Test-Path "$env:USERPROFILE\.wezterm.lua"))) { Write-Host "  WezTerm not found, skipped" -ForegroundColor DarkGray }
  elseif ($Restore) {
    Write-Host "  WezTerm: set color_scheme in your wezterm.lua back to your own (Omarchy scheme file left in place)" -ForegroundColor Yellow
  } else {
    New-Item (Split-Path $wezScheme) -ItemType Directory -Force | Out-Null
    $toml = @("# created by Omarchy for Windows: $($T.displayName)", '[colors]',
      "foreground = `"$($T.foreground)`"", "background = `"$($T.background)`"",
      "cursor_bg = `"$($T.cursor)`"", "cursor_border = `"$($T.cursor)`"", "cursor_fg = `"$($T.background)`"",
      "selection_bg = `"$($T.selectionBackground)`"", "selection_fg = `"$($T.selectionForeground)`"",
      ('ansi = [' + (($ansi | ForEach-Object { "`"$_`"" }) -join ', ') + ']'),
      ('brights = [' + (($brights | ForEach-Object { "`"$_`"" }) -join ', ') + ']'),
      '[metadata]', 'name = "Omarchy"')
    [IO.File]::WriteAllLines($wezScheme, [string[]]$toml, $utf8)
    Write-Host "  WezTerm -> $($T.displayName) scheme 'Omarchy' (set config.color_scheme = 'Omarchy' once; it reloads on change)" -ForegroundColor Green
  }
} catch { Write-Warning "WezTerm failed: $_" }
}

# ---------- 14. Starship prompt palette ----------
if (Use-App 'discord') {
try {
  $discordDirs = @("$env:APPDATA\Vencord\themes", "$env:APPDATA\BetterDiscord\themes") | Where-Object { Test-Path $_ }
  $staged = -not $discordDirs
  if ($staged) { $discordDirs = @(Join-Path $Root 'integrations\discord\generated'); New-Item $discordDirs[0] -ItemType Directory -Force | Out-Null }
  foreach ($dir in $discordDirs) {
    $cssPath = Join-Path $dir "omarchy-$Theme.css"
    if ($Restore) { Remove-Item (Join-Path $dir 'omarchy-*.css') -Force -ErrorAction SilentlyContinue; continue }
    $css = @("/* Omarchy Theme System for Windows: $($T.displayName) */",
      ":root { --omarchy-bg: $($T.background); --omarchy-bg-dark: $($T.backgroundDark); --omarchy-fg: $($T.foregroundBright); --omarchy-muted: $($T.brightBlack); --omarchy-accent: $($T.accent); --omarchy-selection: $($T.selectionBackground); --background-primary: var(--omarchy-bg); --background-secondary: var(--omarchy-bg-dark); --background-tertiary: var(--omarchy-bg-dark); --background-floating: var(--omarchy-bg-dark); --background-modifier-hover: var(--omarchy-selection); --background-modifier-selected: var(--omarchy-selection); --brand-experiment: var(--omarchy-accent); --brand-experiment-560: var(--omarchy-accent); --text-normal: var(--omarchy-fg); --text-muted: var(--omarchy-muted); --interactive-normal: var(--omarchy-fg); --interactive-active: var(--omarchy-accent); --header-primary: var(--omarchy-fg); --header-secondary: var(--omarchy-muted); }")
    [IO.File]::WriteAllLines($cssPath, [string[]]$css)
    Write-Host "  Discord theme plugin -> $cssPath" -ForegroundColor Green
  }
  if ($staged -and -not $Restore) {
    Write-Host "  Discord: install Vencord (https://vencord.dev/download) or BetterDiscord (https://betterdiscord.app), re-apply, then enable omarchy-$Theme in Settings > Themes" -ForegroundColor Yellow
    # only when Discord was ticked on purpose, so a plain -Apps all run doesn't pop a window
    if ($AppSet -contains 'discord') { Start-Process explorer.exe $discordDirs[0] }
  } elseif (-not $Restore) { Write-Host "  Discord: enable omarchy-$Theme in Settings > Themes" -ForegroundColor Yellow }
} catch { Write-Warning "Discord theme plugin failed: $_" }
}

# ---------- 15. Starship prompt palette ----------
if (Use-App 'starship') {
try {
  $sp = "$env:USERPROFILE\.config\starship.toml"
  if (-not (Test-Path $sp)) { Write-Host "  Starship config not found, skipped" -ForegroundColor DarkGray }
  elseif ((Get-Content $sp -Raw) -match '(?m)^\[palettes\.(?!omarchy)|^palette\s*=\s*"(?!omarchy")') {
    Write-Host "  Starship has a custom palette, left alone" -ForegroundColor Yellow
  } else {
    Backup-File $sp
    $st = Get-Content $sp -Raw -Encoding UTF8
    $st = $st -replace '(?m)^palette\s*=\s*"omarchy"\r?\n?', ''
    # our block: the marker line, then only palette lines (older versions also had palette = inside it)
    $st = $st -replace '(?m)^# >>> Omarchy [^\r\n]*palette <<<\r?\n(?:(?:\[palettes\.omarchy\]|\w+ = "#[0-9A-Fa-f]{6}")\r?\n?)*', ''
    if ($Restore) {
      ($st.TrimEnd() + "`r`n") | Set-Content $sp -Encoding UTF8
      Write-Host "  Starship palette removed" -ForegroundColor Green
    } else {
      $pal = @("# >>> Omarchy $($T.displayName) palette <<<", '[palettes.omarchy]',
        "cyan = `"$($T.brightCyan)`"", "blue = `"$($T.accent)`"", "magenta = `"$($T.brightMagenta)`"",
        "green = `"$($T.green)`"", "yellow = `"$($T.yellow)`"", "red = `"$($T.red)`"")
      # palette must sit above every [table], or TOML files it under the last one and starship ignores it
      ('palette = "omarchy"' + "`r`n" + $st.TrimEnd() + "`r`n" + ($pal -join "`r`n") + "`r`n") | Set-Content $sp -Encoding UTF8
      Write-Host "  Starship palette -> omarchy ($($T.displayName))" -ForegroundColor Green
    }
  }
} catch { Write-Warning "Starship failed: $_" }
}

# ---------- 14. Console palette (classic cmd / PS 5.1 window colors) ----------
if (Use-App 'console') {
try {
  if ($Restore) {
    foreach ($p in $B.console.colorTables.PSObject.Properties) { Set-ItemProperty -Path "HKCU:\Console" -Name $p.Name -Value $p.Value -Type DWord }
    Set-ItemProperty -Path "HKCU:\Console" -Name "ScreenColors" -Value $B.console.ScreenColors -Type DWord
    Set-ItemProperty -Path "HKCU:\Console" -Name "PopupColors" -Value $B.console.PopupColors -Type DWord
    Write-Host "  Console palette -> original" -ForegroundColor Green
  } else {
  # Registry DWORD colors are 0x00BBGGRR. Console text is slot 7 on slot 0 (ScreenColors 7), and every
  # theme's "white" is a dim grey, so slots 0 and 7 take the real background and foreground.
  $tbl = @($T.background,$T.red,$T.green,$T.yellow,$T.blue,$T.magenta,$T.cyan,$T.foreground,$T.brightBlack,$T.brightRed,$T.brightGreen,$T.brightYellow,$T.brightBlue,$T.brightMagenta,$T.brightCyan,$T.brightWhite)
  for ($i = 0; $i -lt 16; $i++) {
    if (-not $tbl[$i]) { continue }
    $h = ([string]$tbl[$i]).TrimStart('#')
    if ($h.Length -ne 6) { continue }
    $dw = [Convert]::ToUInt32("00" + $h.Substring(4,2) + $h.Substring(2,2) + $h.Substring(0,2), 16)
    Set-ItemProperty -Path "HKCU:\Console" -Name ("ColorTable{0:D2}" -f $i) -Value $dw -Type DWord
  }
  Write-Host "  Console palette -> $($T.displayName) (applies to new console windows)" -ForegroundColor Green
  }
} catch { Write-Warning "Console palette failed: $_" }
}

# ---------- 15. Desktop + folder icons ----------
if (Use-App 'icons') {
try {
  $iconDir = Join-Path $Root "icons"
  $si = "HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\Shell Icons"
  $thispc = "HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\CLSID\{20D04FE0-3AEA-1069-A2D8-08002B30309D}\DefaultIcon"
  # the desktop Recycle Bin reads these values, not Shell Icons
  $bin = "HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\CLSID\{645FF040-5081-101B-9F08-00AA002F954E}\DefaultIcon"
  $fi = Join-Path $iconDir "$Theme-folder.ico"
  $re = Join-Path $iconDir "$Theme-recycle-empty.ico"
  $rf = Join-Path $iconDir "$Theme-recycle-full.ico"
  if ($Restore) { $pcIcon = $B.icons.thisPC; $re = $B.icons.recycleEmpty; $rf = $B.icons.recycleFull }
  else { $pcIcon = "$fi,0"; $re = "$re,0"; $rf = "$rf,0" }
  if (-not $Restore -and -not (Test-Path $fi)) { Write-Host "  icons missing for $Theme, skipped" -ForegroundColor Yellow }
  else {
    if ($Restore) {
      Remove-ItemProperty -Path $si -Name "3" -ErrorAction SilentlyContinue
      if (-not $B.shellIconsPresent -and -not (Get-Item $si -ErrorAction SilentlyContinue).ValueCount) { Remove-Item $si -ErrorAction SilentlyContinue }
    } else {
      Ensure-Key $si
      Set-ItemProperty -Path $si -Name "3" -Value $fi
    }
    Ensure-Key $thispc; Ensure-Key $bin
    Set-ItemProperty -Path $thispc -Name "(default)" -Value $pcIcon
    $cur = Get-ItemProperty $bin
    # (default) mirrors whichever state the bin is in right now
    $isFull = $cur.full -and $cur.'(default)' -eq $cur.full
    Set-ItemProperty -Path $bin -Name "empty" -Value $re
    Set-ItemProperty -Path $bin -Name "full" -Value $rf
    Set-ItemProperty -Path $bin -Name "(default)" -Value $(if ($isFull) { $rf } else { $re })
    try { Start-Process "ie4uinit.exe" -ArgumentList "-show" -Wait -ErrorAction Stop } catch {}
    Write-Host "  Icons -> $(if ($Restore) { 'original' } else { $T.displayName }) (folders, Recycle Bin, This PC)" -ForegroundColor Green
  }
} catch { Write-Warning "Icons failed: $_" }
}

# ---------- 16. CLI extras (lazygit theme; btop staged) ----------
if (Use-App 'extras') {
try {
  $lg = "$env:APPDATA\lazygit\config.yml"
  $marker = "# created by Omarchy for Windows"
  if ($Restore) {
    if ((Test-Path $lg) -and (Get-Content $lg -TotalCount 1) -eq $marker) { Remove-Item $lg; Write-Host "  lazygit theme removed" -ForegroundColor Green }
    else { Write-Host "  lazygit config isn't ours, left alone" -ForegroundColor DarkGray }
  } elseif (-not (Get-Command lazygit -ErrorAction SilentlyContinue)) {
    Write-Host "  lazygit not installed, skipped (btop themes live in themes\<name>\btop.theme)" -ForegroundColor DarkGray
  } elseif ((Test-Path $lg) -and (Get-Content $lg -TotalCount 1) -ne $marker) {
    Write-Host "  lazygit has your own config, left alone" -ForegroundColor DarkGray
  } else {
    New-Item "$env:APPDATA\lazygit" -ItemType Directory -Force | Out-Null
    $yml = @"
$marker
gui:
  theme:
    activeBorderColor:
      - "$($T.accent)"
      - bold
    inactiveBorderColor:
      - "$($T.brightBlack)"
    searchingActiveBorderColor:
      - "$($T.accent)"
      - bold
    optionsTextColor:
      - "$($T.accent)"
    selectedLineBgColor:
      - "$($T.selectionBackground)"
    defaultFgColor:
      - "$($T.foregroundBright)"
    unstagedChangesColor:
      - "$($T.red)"
"@
    # no BOM, so the first line reads back as the marker
    [IO.File]::WriteAllText($lg, $yml, (New-Object Text.UTF8Encoding $false))
    Write-Host "  lazygit theme -> $($T.displayName)" -ForegroundColor Green
  }
} catch { Write-Warning "Extras failed: $_" }
}

# ---------- 17. OpenCode TUI (cli.json theme.name + mode; built-ins per opencode.ai/docs/themes) ----------
if (Use-App 'opencode') {
try {
  $ocMap = @{
    'tokyo-night'='tokyonight'; 'catppuccin'='catppuccin'; 'catppuccin-latte'='catppuccin';
    'everforest'='everforest'; 'flexoki-light'='flexoki'; 'gruvbox'='gruvbox'; 'kanagawa'='kanagawa';
    'nord'='nord'; 'rose-pine'='rosepine'; 'white'='github'; 'lupine'='github';
    'anduril-bluechip'='cobalt2'; 'ethereal'='palenight'; 'hackerman'='matrix'; 'jade-horse'='osaka-jade';
    'last-horizon'='zenburn'; 'lumon'='nightowl'; 'matte-black'='orng'; 'miasma'='one-dark';
    'retro-82'='synthwave84'; 'ristretto'='dracula'; 'solitude'='carbonfox'; 'starship'='cursor';
    'vantablack'='vercel'
  }
  $cli = "$env:USERPROFILE\.config\opencode\cli.json"
  if ($Restore) {
    # only the theme key goes back, anything added since stays
    if (Test-Path $cli) {
      $orig = if (Test-Path "$cli.bak-omarchy") { (Get-Content "$cli.bak-omarchy" -Raw | ConvertFrom-Json).theme }
      $cj = Get-Content $cli -Raw | ConvertFrom-Json
      $cj.PSObject.Properties.Remove('theme')
      if ($orig) { $cj | Add-Member -NotePropertyName theme -NotePropertyValue $orig }
      [IO.File]::WriteAllText($cli, ($cj | ConvertTo-Json -Depth 20))
      Write-Host "  OpenCode theme -> original (other cli.json settings kept)" -ForegroundColor Green
    } else { Write-Host "  OpenCode cli.json absent, nothing to restore" -ForegroundColor DarkGray }
  } else {
    $name = $ocMap[$T.name]; if (-not $name) { $name = 'opencode' }
    $mode = if ($T.windows.personalizeAppsLight -eq 1) { 'light' } else { 'dark' }
    if (Test-Path $cli) { Backup-File $cli; $cj = Get-Content $cli -Raw | ConvertFrom-Json }
    else { $cj = New-Object PSObject; New-Item (Split-Path $cli -Parent) -ItemType Directory -Force | Out-Null }
    $cj | Add-Member -NotePropertyName theme -NotePropertyValue @{ name = $name; mode = $mode } -Force
    [IO.File]::WriteAllText($cli, ($cj | ConvertTo-Json -Depth 20))
    Write-Host "  OpenCode -> $name ($mode)" -ForegroundColor Green
  }
} catch { Write-Warning "OpenCode failed: $_" }
}

# ---------- 18. btop (staged omarchy-<theme>.theme + color_theme) ----------
if (Use-App 'btop') {
try {
  # btop4win reads btop.conf and themes\ from its own folder, not ~/.config/btop
  $btExe = (Get-Command btop -ErrorAction SilentlyContinue).Source
  if ($btExe) { $tgt = (Get-Item $btExe).Target; if ($tgt) { $btExe = @($tgt)[0] } }
  $btConf = if ($btExe) { Join-Path (Split-Path $btExe -Parent) "btop.conf" } else { $null }
  if (-not $btConf -or -not (Test-Path $btConf)) { Write-Host "  btop config not found (run btop once to create it), skipped" -ForegroundColor DarkGray }
  else {
    $btThemes = Join-Path (Split-Path $btConf -Parent) "themes"
    $cl = [IO.File]::ReadAllText($btConf)
    if ($Restore) {
      $orig = 'color_theme = "Default"'
      if (Test-Path "$btConf.bak-omarchy") { $hit = Select-String -Path "$btConf.bak-omarchy" -Pattern '^color_theme\s*=' | Select-Object -First 1; if ($hit) { $orig = $hit.Line } }
      Remove-Item (Join-Path $btThemes "omarchy-*.theme") -Force -ErrorAction SilentlyContinue
      $line = $orig
    } else {
      # the theme's own btop.theme, else Omarchy's template filled from the palette
      $staged = Join-Path $ThemeDir 'btop.theme'
      $btText = if (Test-Path $staged) { [IO.File]::ReadAllText($staged) } else { Render-Template 'btop.theme.tpl' }
      Backup-File $btConf
      New-Item $btThemes -ItemType Directory -Force | Out-Null
      [IO.File]::WriteAllText((Join-Path (Convert-Path $btThemes) "omarchy-$Theme.theme"), $btText, (New-Object Text.UTF8Encoding $false))
      $line = "color_theme = `"omarchy-$Theme`""
    }
    if ($line) {
      # only the theme line changes; btop owns the rest of the file
      [IO.File]::WriteAllText($btConf, ($cl -replace '(?m)^color_theme\s*=.*$', $line), (New-Object Text.UTF8Encoding $false))
      Write-Host "  btop -> $line" -ForegroundColor Green
    }
  }
} catch { Write-Warning "btop failed: $_" }
}

# ---------- 19. CLI tools (bat + delta + fzf + eza + mintty, all follow the palette) ----------
if (Use-App 'cli') {
try {
  # bat/delta share bat's syntax-theme registry (verified via bat --list-themes / delta --list-syntax-themes)
  $batMap = @{
    'tokyo-night'='TwoDark'; 'catppuccin'='Catppuccin Mocha'; 'catppuccin-latte'='Catppuccin Latte';
    'everforest'='Solarized (dark)'; 'flexoki-light'='OneHalfLight'; 'gruvbox'='gruvbox-dark';
    'hackerman'='DarkNeon'; 'jade-horse'='OneHalfDark'; 'kanagawa'='Monokai Extended';
    'last-horizon'='1337'; 'lumon'='Coldark-Dark'; 'matte-black'='Monokai Extended Bright';
    'miasma'='zenburn'; 'nord'='Nord'; 'retro-82'='Sublime Snazzy'; 'ristretto'='gruvbox-dark';
    'rose-pine'='GitHub'; 'anduril-bluechip'='Visual Studio Dark+'; 'ethereal'='Dracula';
    'solitude'='ansi'; 'starship'='1337'; 'vantablack'='base16'; 'white'='GitHub'; 'lupine'='OneHalfLight'
  }
  $syn = $batMap[$T.name]; if (-not $syn) { $syn = 'TwoDark' }
  $cliMark = "# created by Omarchy for Windows"
  $batConf = "$env:APPDATA\bat\config"
  if ($Restore) {
    if (Test-Path $batConf) {
      if ((Get-Content $batConf -TotalCount 1) -eq $cliMark) { Remove-Item $batConf -Force }
      else {
        # only the --theme line goes back, your other bat settings stay
        $keep = @(Get-Content $batConf | Where-Object { $_ -notmatch '^--theme=' })
        if (Test-Path "$batConf.bak-omarchy") { $keep += @(Get-Content "$batConf.bak-omarchy" | Where-Object { $_ -match '^--theme=' }) }
        [IO.File]::WriteAllLines($batConf, [string[]]$keep)
      }
    }
    # only the delta theme goes back; copying the old file over would lose git settings made since
    $gc = "$env:USERPROFILE\.gitconfig"
    $origSyn = $null; if (Test-Path "$gc.bak-omarchy") { $origSyn = & git config --file "$gc.bak-omarchy" --get delta.syntax-theme }
    if ($origSyn) { & git config --global delta.syntax-theme $origSyn } else { & git config --global --unset delta.syntax-theme }
    # baseline env values are empty, so removing the variable restores the original
    foreach ($v in @('FZF_DEFAULT_OPTS','EZA_COLORS')) { [Environment]::SetEnvironmentVariable($v, $null, 'User') }
    $mrc = "$env:USERPROFILE\.minttyrc"
    if ((Test-Path $mrc) -and ((Get-Content $mrc -TotalCount 1) -eq $cliMark)) { Remove-Item $mrc -Force }
    Write-Host "  CLI tools -> originals (bat/delta/fzf/eza/mintty)" -ForegroundColor Green
  } else {
    # bat pager theme
    # bat takes a byte-order mark for a file name, so WriteAllLines (which adds none) and not Set-Content
    if (Test-Path $batConf) {
      Backup-File $batConf
      $keep = @(Get-Content $batConf | Where-Object { $_ -notmatch '^--theme=' })
    } else {
      New-Item (Split-Path $batConf -Parent) -ItemType Directory -Force | Out-Null
      $keep = @($cliMark)
    }
    [IO.File]::WriteAllLines($batConf, [string[]]($keep + "--theme=`"$syn`""))
    Write-Host "  bat -> $syn" -ForegroundColor Green
    # delta diff theme: git edits its own config, so nothing else in it can be disturbed
    $gc = "$env:USERPROFILE\.gitconfig"
    if (Test-Path $gc) {
      Backup-File $gc
      & git config --global delta.syntax-theme $syn
      Write-Host "  delta -> $syn" -ForegroundColor Green
    }
    # fzf finder colors (user env, picked up by new shells)
    $fzf = "--color=fg:#$($T.foreground.TrimStart('#')),bg:#$($T.background.TrimStart('#')),hl:#$($T.accent.TrimStart('#')),fg+:#$($T.foregroundBright.TrimStart('#')),bg+:#$($T.selectionBackground.TrimStart('#')),hl+:#$($T.accent.TrimStart('#')),info:#$($T.yellow.TrimStart('#')),prompt:#$($T.green.TrimStart('#')),pointer:#$($T.cyan.TrimStart('#')),marker:#$($T.magenta.TrimStart('#')),spinner:#$($T.cyan.TrimStart('#')),header:#$($Muted.TrimStart('#'))"
    [Environment]::SetEnvironmentVariable('FZF_DEFAULT_OPTS', $fzf, 'User')
    Write-Host "  fzf -> palette ($($T.displayName))" -ForegroundColor Green
    # eza file colors (LS_COLORS style user env)
    $eza = "di=1;38;2;$(HexToRgb $T.accent):fi=38;2;$(HexToRgb $T.foreground):ex=38;2;$(HexToRgb $T.green):ln=38;2;$(HexToRgb $T.cyan):or=38;2;$(HexToRgb $T.red):pi=38;2;$(HexToRgb $T.yellow):so=38;2;$(HexToRgb $T.magenta):*.zip=38;2;$(HexToRgb $T.yellow):*.7z=38;2;$(HexToRgb $T.yellow):*.png=38;2;$(HexToRgb $T.magenta):*.jpg=38;2;$(HexToRgb $T.magenta)"
    [Environment]::SetEnvironmentVariable('EZA_COLORS', $eza, 'User')
    Write-Host "  eza -> palette ($($T.displayName))" -ForegroundColor Green
    # mintty (Git Bash) palette file
    $mrc = "$env:USERPROFILE\.minttyrc"
    if (-not (Test-Path $mrc) -or (Get-Content $mrc -TotalCount 1) -eq $cliMark) {
      $mt = @($cliMark,
        "ForegroundColour=$((HexToRgb $T.foreground) -replace ';',',')",
        "BackgroundColour=$((HexToRgb $T.background) -replace ';',',')",
        "CursorColour=$((HexToRgb $T.cursor) -replace ';',',')",
        "Black=$((HexToRgb $T.black) -replace ';',',')",
        "BoldBlack=$((HexToRgb $T.brightBlack) -replace ';',',')",
        "Red=$((HexToRgb $T.red) -replace ';',',')",
        "BoldRed=$((HexToRgb $T.brightRed) -replace ';',',')",
        "Green=$((HexToRgb $T.green) -replace ';',',')",
        "BoldGreen=$((HexToRgb $T.brightGreen) -replace ';',',')",
        "Yellow=$((HexToRgb $T.yellow) -replace ';',',')",
        "BoldYellow=$((HexToRgb $T.brightYellow) -replace ';',',')",
        "Blue=$((HexToRgb $T.blue) -replace ';',',')",
        "BoldBlue=$((HexToRgb $T.brightBlue) -replace ';',',')",
        "Magenta=$((HexToRgb $T.magenta) -replace ';',',')",
        "BoldMagenta=$((HexToRgb $T.brightMagenta) -replace ';',',')",
        "Cyan=$((HexToRgb $T.cyan) -replace ';',',')",
        "BoldCyan=$((HexToRgb $T.brightCyan) -replace ';',',')",
        "White=$((HexToRgb $T.white) -replace ';',',')",
        "BoldWhite=$((HexToRgb $T.brightWhite) -replace ';',',')")
      [IO.File]::WriteAllLines($mrc, [string[]]$mt)
      Write-Host "  mintty -> palette ($($T.displayName))" -ForegroundColor Green
    } else { Write-Host "  mintty has your own .minttyrc, left alone" -ForegroundColor DarkGray }
  }
} catch { Write-Warning "CLI tools failed: $_" }
}

# ---------- 20. Neovim (switches the installed tokyonight.nvim style) ----------
if (Use-App 'nvim') {
try {
  # Same as Omarchy: the theme's neovim.lua is a LazyVim plugin spec dropped into lua\plugins.
  $nvPlugins = "$env:LOCALAPPDATA\nvim\lua\plugins"; $nvFile = Join-Path $nvPlugins 'omarchy-theme.lua'
  $nvSrc = Join-Path $ThemeDir 'neovim.lua'
  if (-not (Test-Path $nvPlugins)) { Write-Host "  Neovim: no LazyVim lua\plugins folder, skipped" -ForegroundColor DarkGray }
  elseif ($Restore -or -not (Test-Path $nvSrc)) {
    Remove-Item $nvFile -Force -ErrorAction SilentlyContinue
    Write-Host "  Neovim -> $(if ($Restore) { 'Omarchy theme spec removed' } else { "no upstream Neovim theme for $Theme, your own colorscheme is used" })" -ForegroundColor Green
  } else {
    Copy-Item $nvSrc $nvFile -Force
    Write-Host "  Neovim -> $($T.displayName) (LazyVim installs the plugin on next start)" -ForegroundColor Green
  }
} catch { Write-Warning "Neovim failed: $_" }
}

# ---------- 21. JetBrains IDEs (editor scheme light/dark flip; chrome needs a theme plugin) ----------
if (Use-App 'jetbrains') {
try {
  $light = $T.windows.personalizeAppsLight -eq 1
  foreach ($d in Get-ChildItem "$env:APPDATA\JetBrains" -Directory -ErrorAction SilentlyContinue) {
    $cs = Join-Path $d.FullName "options\colors.scheme.xml"
    if (-not (Test-Path $cs)) { continue }
    if ($Restore) {
      $wantBack = Get-BaselineProp (Get-BaselineProp $O 'jetbrainsSchemes') $d.Name
      if ($wantBack) {
        Backup-File $cs
        $x = [IO.File]::ReadAllText($cs)
        $x = $x -replace 'global_color_scheme name="[^"]+"', ('global_color_scheme name="' + $wantBack + '"')
        [IO.File]::WriteAllText($cs, $x, (New-Object Text.UTF8Encoding $false))
      }
    } else {
      Backup-File $cs
      $x = [IO.File]::ReadAllText($cs)
      $cur = ([regex]::Match($x,'global_color_scheme name="([^"]+)"')).Groups[1].Value
      # back from a light theme: your own scheme from the backup, not the stock dark one
      $own = if (Test-Path "$cs.bak-omarchy") { ([regex]::Match([IO.File]::ReadAllText("$cs.bak-omarchy"),'global_color_scheme name="([^"]+)"')).Groups[1].Value }
      if ($light) { $want = 'Default' } elseif ($cur -ne 'Default') { $want = $null } elseif ($own -and $own -ne 'Default') { $want = $own } else { $want = 'Darcula' }
      if ($want -and ($cur -ne $want)) {
        $x = $x -replace 'global_color_scheme name="[^"]+"', ('global_color_scheme name="' + $want + '"')
        [IO.File]::WriteAllText($cs, $x, (New-Object Text.UTF8Encoding $false))
        Write-Host "  JetBrains $($d.Name) scheme -> $want" -ForegroundColor Green
      } else { Write-Host "  JetBrains $($d.Name) scheme already $($cur), kept" -ForegroundColor DarkGray }
    }
  }
  if ($Restore) { Write-Host "  JetBrains schemes -> originals" -ForegroundColor Green }
  else { Write-Host "  JetBrains IDE chrome untouched (install a Tokyo Night plugin for full match)" -ForegroundColor DarkGray }
} catch { Write-Warning "JetBrains failed: $_" }
}

# ---------- 22. Rainmeter (Omarchy skin, rewritten per theme) ----------
if (Use-App 'rainmeter') {
try {
  $rmExe = "C:\Program Files\Rainmeter\Rainmeter.exe"
  if (-not (Test-Path $rmExe)) { try { $rmExe = (Get-Command Rainmeter.exe -ErrorAction Stop).Source } catch { $rmExe = $null } }
  $skinDir = "$env:USERPROFILE\Documents\Rainmeter\Skins\Omarchy"
  if ($Restore) {
    if (Get-Process Rainmeter -ErrorAction SilentlyContinue) { & $rmExe "!DeactivateConfig" "Omarchy" }
    Write-Host "  Rainmeter Omarchy skin -> deactivated" -ForegroundColor Green
  } elseif (-not $rmExe) {
    Write-Host "  Rainmeter not found, skipped (skin stays staged in omarchy-windows\rainmeter\)" -ForegroundColor DarkGray
  } else {
    New-Item $skinDir -ItemType Directory -Force | Out-Null
    # Rainmeter colors have no #
    @("; created by Omarchy for Windows - $($T.displayName): clock + date + accent bar",
      "[Rainmeter]", "Update=1000", "AccurateText=1",
      "[Variables]", "Accent=$($T.accent.TrimStart('#'))", "Fg=$($T.foreground.TrimStart('#'))", "FgBright=$($T.foregroundBright.TrimStart('#'))",
      "[MeasureTime]", "Measure=Time", "Format=%H:%M",
      "[MeasureDate]", "Measure=Time", "Format=%A, %d %B",
      "[Bar]", "Meter=Shape", "Shape=Rectangle 0,0,200,4,2 | Fill Color #Accent# | StrokeWidth 0",
      "[Clock]", "Meter=String", "MeasureName=MeasureTime", "X=0", "Y=8", "FontFace=JetBrainsMono Nerd Font",
      "FontColor=#FgBright#", "FontSize=42", "FontWeight=600", "AntiAlias=1", "Text=%1",
      "[Date]", "Meter=String", "MeasureName=MeasureDate", "X=0", "Y=0R", "FontFace=JetBrainsMono Nerd Font",
      "FontColor=#Fg#", "FontSize=13", "AntiAlias=1", "Text=%1") -join "`r`n" |
      Set-Content (Join-Path $skinDir "Omarchy.ini") -Encoding Unicode
    # commands only reach a running Rainmeter
    if (-not (Get-Process Rainmeter -ErrorAction SilentlyContinue)) { Start-Process $rmExe; Start-Sleep -Seconds 3 }
    # Rainmeter only sees a new skin folder after a refresh, so refresh first, then switch it on
    & $rmExe "!RefreshApp"
    Start-Sleep -Seconds 2
    & $rmExe "!ActivateConfig" "Omarchy" "Omarchy.ini"
    & $rmExe "!Refresh" "Omarchy"
    Write-Host "  Rainmeter -> Omarchy skin ($($T.displayName))" -ForegroundColor Green
  }
} catch { Write-Warning "Rainmeter failed: $_" }
}

# ---------- 23. Tiling WM + top bar (partham20/omarchy-windows: Zebar bar + GlazeWM borders) ----------
# vendor\omarchy-wm keeps the reviewed Tokyo Night originals; each apply recolors fresh copies,
# so switching themes never stacks up. Restore puts the setup's own Tokyo Night look back.
if (Use-App 'omarchywm') {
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
    foreach ($f in 'styles.css', 'popup.css') {
      $css = [IO.File]::ReadAllText((Join-Path $vend $f))
      if ($rx) { $css = [regex]::Replace($css, $rx, { param($m) $v = $map[$m.Value.ToLower()]; if ($v) { $v } else { $m.Value } }, 'IgnoreCase') }
      [IO.File]::WriteAllText((Join-Path $zpack $f), $css, (New-Object Text.UTF8Encoding $false))
    }
    # after a git pull in vendor\omarchy-wm the Tokyo Night values may change and nothing would match
    if (-not $Restore -and (Get-Content (Join-Path $zpack 'styles.css') -Raw) -notmatch "--accent:\s*$([regex]::Escape($T.accent))") { Write-Warning "Bar colors didn't change: vendor\omarchy-wm\zebar\omarchy\styles.css no longer uses the Tokyo Night values this maps" }
    # borders: only the two color lines change, so your own GlazeWM edits stay
    if (Test-Path $gwm) {
      $y = [IO.File]::ReadAllText($gwm)
      $y = ([regex]"(?s)(focused_window:.*?color:\s*')#[0-9A-Fa-f]{6}").Replace($y, '${1}' + $focus, 1)
      $y = ([regex]"(?s)(other_windows:.*?color:\s*')#[0-9A-Fa-f]{6}").Replace($y, '${1}' + $other, 1)
      [IO.File]::WriteAllText($gwm, $y, (New-Object Text.UTF8Encoding $false))
      $cli = "$env:ProgramFiles\glzr.io\GlazeWM\cli\glazewm.exe"
      if ((Get-Process glazewm -ErrorAction SilentlyContinue) -and (Test-Path $cli)) {
        & $cli command wm-reload-config | Out-Null
        # Zebar reads the CSS when a widget opens, so restart it. GlazeWM starts it, as at sign-in:
        # started from here it would belong to this console and log into it
        Get-Process zebar -ErrorAction SilentlyContinue | Stop-Process -Force; Start-Sleep -Milliseconds 800
        & $cli command shell-exec zebar | Out-Null
      }
    }
    Write-Host "  Tiling WM bar + borders -> $(if ($Restore) { 'Tokyo Night (its own look)' } else { $T.displayName }) (focus $focus)" -ForegroundColor Green
  }
}

# ---------- 11. Restart apps (only with -RestartApps) ----------
if ($RestartApps) {
  function Restart-App($procName) {
    try {
      $procs = Get-Process -Name $procName -ErrorAction SilentlyContinue
      if (-not $procs) { Write-Host "  $procName not running, nothing to restart" -ForegroundColor DarkGray; return }
      $exe = $null
      try { $exe = ($procs | Select-Object -First 1).Path } catch {}
      foreach ($p in $procs) { try { $p.CloseMainWindow() | Out-Null } catch {} }
      Start-Sleep -Seconds 3
      $still = Get-Process -Name $procName -ErrorAction SilentlyContinue
      if ($still) {
        foreach ($p in $still) { try { Stop-Process -Id $p.Id -Force } catch {} }
        Start-Sleep -Seconds 2
      }
      if ($exe -and (Test-Path $exe)) { Start-Process -FilePath $exe }
      else { Write-Host "  $procName closed (reopen it manually)" -ForegroundColor Yellow }
      Write-Host "  restarted $procName" -ForegroundColor Green
    } catch { Write-Warning "Restart $procName failed: $_" }
  }
  # Safe: no unsaved work. Editors use graceful close first (VS Code hot-exit
  # and Obsidian auto-save protect open files), force-close only if hung.
  Restart-App "Flow.Launcher"
  Restart-App "Obsidian"
  Restart-App "Code"
  Restart-App "Cursor"
  Restart-App "zen"
  Write-Host "  Windows Terminal picks up the new scheme live (open a new tab)." -ForegroundColor DarkGray
}

Write-Host ""
Write-Host "Done: $(if ($Restore) { 'originals restored' } else { $T.displayName }). Open a new Terminal tab; VS Code/Cursor update live." -ForegroundColor Cyan
Write-Host "Tip: run picker: powershell -ExecutionPolicy Bypass -File `"$Root\picker\OmarchyPicker.ps1`"" -ForegroundColor DarkGray
try { Stop-Transcript | Out-Null } catch {}
