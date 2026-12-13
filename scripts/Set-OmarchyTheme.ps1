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
      officeUiTheme = Get-Reg "HKCU:\SOFTWARE\Microsoft\Office\16.0\Common" 'UI Theme' $null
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

# reading the extensions folder is instant; `code --list-extensions` starts a whole editor process
function Test-EditorExt($cli, $ext) {
  $dir = Join-Path $env:USERPROFILE "$(if ($cli -eq 'cursor') { '.cursor' } else { '.vscode' })\extensions"
  return [bool](Get-ChildItem $dir -Directory -Filter "$ext-*" -ErrorAction SilentlyContinue)
}
# a theme whose extension isn't installed makes the editor fall back to its default, so check first
function Theme-ExtReady($cli) {
  if (-not $T.vscode.colorTheme) { return $false }
  $ext = $T.vscode.extension
  if (-not $ext) { return $true }
  if ((Test-EditorExt $cli $ext) -or $env:OMARCHY_TEST) { return $true }
  if (-not (Get-Command $cli -ErrorAction SilentlyContinue)) { return $true }
  if ((& $cli --list-extensions) -contains $ext) { return $true }
  Write-Host "  $cli theme kept: install $ext for $($T.vscode.colorTheme)" -ForegroundColor Yellow
  return $false
}

# Win32 calls for the wallpaper and the live accent broadcast. Add-Type compiles C# on every run
# (a second or two each in Windows PowerShell 5.1), so build it once into a DLL and load that after.
function Use-Native {
  if ('OmarchyNative' -as [type]) { return }
  $dll = Join-Path $env:LOCALAPPDATA "OmarchyThemeSystem\OmarchyNative-$($PSVersionTable.PSVersion.Major)-1.dll"
  if (Test-Path $dll) { Add-Type -Path $dll; return }
  New-Item (Split-Path $dll) -ItemType Directory -Force | Out-Null
  Add-Type -OutputAssembly $dll -TypeDefinition @"
using System;
using System.Runtime.InteropServices;
public static class OmarchyNative {
  [DllImport("user32.dll", CharSet=CharSet.Auto)]
  public static extern int SystemParametersInfo(int uAction, int uParam, string lpvParam, int fuWinIni);
  [DllImport("user32.dll", SetLastError=true, CharSet=CharSet.Auto)]
  public static extern IntPtr SendMessageTimeout(IntPtr hWnd, uint Msg, UIntPtr wParam, string lParam, uint fuFlags, uint uTimeout, out UIntPtr lpdwResult);
}
"@
  Add-Type -Path $dll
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
    # VS Code style JSONC (comments, trailing commas) is valid there, and PS 5.1's parser rejects it
    try { (Get-Content $Path -Raw -Encoding UTF8) -replace '(?m)^\s*//.*$', '' -replace ',(\s*[}\]])', '$1' | ConvertFrom-Json | Out-Null }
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

# ---------- Integrations: one file per app, run in integrations\apps.json order ----------
$omarchyRan = @{}
$omarchySteps = @((Get-Content (Join-Path $Root 'integrations\apps.json') -Raw | ConvertFrom-Json) | Where-Object { Use-App $_.key } | Where-Object { -not $omarchyRan[$_.file] -and ($omarchyRan[$_.file] = $true) })
$omarchyStep = 0
# restarting apps counts as the last step, so the bar ends when everything has the new theme
$omarchyTotal = $omarchySteps.Count + [int][bool]$RestartApps
foreach ($omarchyApp in $omarchySteps) {
  # the picker reads these lines from the log for its progress bar
  Write-Host "[step $((++$omarchyStep))/$omarchyTotal] $($omarchyApp.label)" -ForegroundColor DarkCyan
  . (Join-Path $Root "integrations\$($omarchyApp.file)")
}

# ---------- 11. Restart apps (only with -RestartApps) ----------
if ($RestartApps) {
  Write-Host "[step $omarchyTotal/$omarchyTotal] Restarting apps" -ForegroundColor DarkCyan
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
