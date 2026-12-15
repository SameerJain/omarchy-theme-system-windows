# Omarchy for Windows - theme applier
# Usage: powershell -ExecutionPolicy Bypass -File Set-OmarchyTheme.ps1 -Theme tokyo-night
#        pwsh -NoProfile -File Set-OmarchyTheme.ps1 -Theme nord
#        Set-OmarchyTheme.ps1 -Restore [-Apps vscode,icons]   puts back what was there before Omarchy
param(
  [string]$Theme = "tokyo-night",
  [switch]$RestartApps,
  [string]$Apps = "all",
  [switch]$Restore,
  [switch]$Preinstall,
  [string]$Wallpaper = ""
)

$ErrorActionPreference = "Continue"
# PS 5.1 reads files without a byte-order mark as ANSI, which garbles anything past plain English
$PSDefaultParameterValues['Get-Content:Encoding'] = 'UTF8'
$Root = Split-Path -Parent $PSScriptRoot
if (-not $Root -or $Root -eq "") { throw "Could not resolve the Omarchy project folder from the applier path." }
. (Join-Path $PSScriptRoot 'Theme.ps1')
. (Join-Path $PSScriptRoot 'Colors.ps1')
. (Join-Path $PSScriptRoot 'OpenCodeThemes.ps1')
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
  $next = $raw
  if ($null -eq $name) { $next = $next -replace ('(?m)^[ \t]*' + $rx + '[ \t]*,?[ \t]*\r?\n'), '' }
  elseif ($next -match $rx) { $next = ([regex]$rx).Replace($next, { param($m) '"workbench.colorTheme": "' + $name + '"' }, 1) }
  else {
    $nl = if ($next -match "`r`n") { "`r`n" } else { "`n" }
    $next = ([regex]'\{').Replace($next, { param($m) "{$nl  `"workbench.colorTheme`": `"$name`"," }, 1)
  }
  if ($next -eq $raw) { return $false }
  [IO.File]::WriteAllText($path, $next, (New-Object Text.UTF8Encoding $false))
  return $true
}
# Fills an Omarchy upstream template ({{ background }}, {{ color0 }}..{{ color15 }}, {{ mix a b 35% }}, ...).
function Render-Template($name, $theme = $T, $muted = $null) {
  if (-not $muted) { $muted = Get-Muted $theme }
  $tpl = [IO.File]::ReadAllText((Join-Path $Root "templates\$name"))
  $map = @{ background = $theme.background; foreground = $theme.foreground; foregroundBright = $theme.foregroundBright
    accent = $theme.accent; cursor = $theme.cursor; muted = $muted
    selection_background = $theme.selectionBackground; selection_foreground = $theme.selectionForeground
    theme_type = $(if ($theme.windows.personalizeAppsLight -eq 1) { 'light' } else { 'dark' }) }
  $ansi = 'black','red','green','yellow','blue','magenta','cyan','white'
  for ($i = 0; $i -lt 8; $i++) {
    $nameAnsi = $ansi[$i]; $brightName = 'bright' + $nameAnsi.Substring(0,1).ToUpper() + $nameAnsi.Substring(1)
    $map[$nameAnsi] = $theme.$nameAnsi; $map[$brightName] = $theme.$brightName
    $map["color$i"] = $theme.$nameAnsi; $map["color$($i + 8)"] = $theme.$brightName
    $map[$brightName.ToLower()] = $theme.$brightName
    $map[($nameAnsi + '_foreground')] = $theme.$nameAnsi
  }
  $tpl = [regex]::Replace($tpl, '\{\{\s*mix\s+(\w+)\s+(\w+)\s+([0-9.]+)%?\s*\}\}', {
    param($m)
    $a = $map[$m.Groups[1].Value]; if (-not $a) { $a = $m.Groups[1].Value }
    $b = $map[$m.Groups[2].Value]; if (-not $b) { $b = $m.Groups[2].Value }
    Mix-Hex $a $b ([double]$m.Groups[3].Value)
  })
  return [regex]::Replace($tpl, '\{\{\s*(\w+)\s*\}\}', { param($m) $v = $map[$m.Groups[1].Value]; if ($v) { $v } else { $m.Value } })
}
# the first apply on a machine records what -Restore puts back, before anything is changed
function Get-Reg($k, $n, $d) { try { $v = (Get-ItemProperty $k -Name $n -ErrorAction Stop).$n; if ($null -ne $v) { return $v } } catch {}; return $d }
function Get-RegValueMap($k) {
  # every value under a key, so restore can put back values the applier never touches
  # (early applies wiped other DWM/Personalize values like EnableTransparency).
  # Only scalars and number arrays are captured: registry values are one of those,
  # and anything nested makes ConvertTo-Json warn (which the tests treat as failure).
  $m = [ordered]@{}
  try {
    $props = (Get-ItemProperty $k -ErrorAction Stop).PSObject.Properties | Where-Object { $_.MemberType -eq 'NoteProperty' }
    foreach ($p in $props) {
      $v = $p.Value
      switch ($v.GetType().Name) {
        'String' { $m[$p.Name] = $v }
        'Int32' { $m[$p.Name] = $v }
        'Int64' { $m[$p.Name] = $v }
        'UInt32' { $m[$p.Name] = $v }
        'Boolean' { $m[$p.Name] = $v }
        'Byte[]' { $m[$p.Name] = [byte[]]$v }
        default { $m[$p.Name] = [string]$v }
      }
    }
  } catch {}
  return $m
}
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
  $jbSchemes = [ordered]@{}
  try {
    foreach ($d in Get-ChildItem "$env:APPDATA\JetBrains" -Directory -ErrorAction Stop) {
      $cs = Join-Path $d.FullName "options\colors.scheme.xml"
      if (Test-Path $cs) {
        $hit = [regex]::Match([IO.File]::ReadAllText($cs), 'global_color_scheme name="([^"]+)"')
        if ($hit.Success) { $jbSchemes[$d.Name] = $hit.Groups[1].Value }
      }
    }
  } catch {}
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
      jetbrainsSchemes = $jbSchemes
    }
    colorizationColor = "0x{0:X8}" -f (Get-Reg $dwm 'ColorizationColor' (0xC40078D4))
    dwmValues = (Get-RegValueMap $dwm)
    personalizeValues = (Get-RegValueMap $per)
    accentValues = (Get-RegValueMap "HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\Accent")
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
  $base | ConvertTo-Json -Depth 10 | Set-Content $baselinePath -Encoding UTF8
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

# Some themes are on the VS Code marketplace but not Cursor's Open VSX registry, so
# `cursor --install-extension` reports "not found". Same engine: copy the installed
# VS Code extension folder into Cursor's extensions folder instead.
function Copy-ExtFromVsCode($ext) {
  # Cursor alone (vs Code) also keeps an extensions.json registry, so registering
  # the copied folder there is what makes `cursor --list-extensions` see it.
  try {
    $src = Get-ChildItem (Join-Path $env:USERPROFILE '.vscode\extensions') -Directory -Filter "$ext-*" -ErrorAction SilentlyContinue | Select-Object -First 1
    if (-not $src) { return $false }
    $dstDir = Join-Path $env:USERPROFILE '.cursor\extensions'
    New-Item $dstDir -ItemType Directory -Force | Out-Null
    Copy-Item $src.FullName (Join-Path $dstDir $src.Name) -Recurse -Force
    $ver = $src.Name.Substring($ext.Length + 1)
    $reg = Join-Path $dstDir 'extensions.json'
    $have = @()
    if (Test-Path $reg) { try { $have = @(Get-Content $reg -Raw -Encoding UTF8 | ConvertFrom-Json) } catch { $have = @() } }
    if (-not ($have | Where-Object { $_.identifier.id -eq $ext })) {
      $have += [pscustomobject][ordered]@{
        identifier = [pscustomobject]@{ id = $ext }
        version = $ver
        location = [pscustomobject][ordered]@{ '$mid' = 1; path = "/c:/Users/$env:USERNAME/.cursor/extensions/$($src.Name)"; scheme = 'file' }
        relativeLocation = $src.Name
        metadata = [pscustomobject][ordered]@{ installedTimestamp = [int64]([DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds()); pinned = $true; source = 'vsix' }
      }
      [IO.File]::WriteAllText($reg, ($have | ConvertTo-Json -Depth 50), (New-Object Text.UTF8Encoding $false))
    }
    return $true
  } catch { return $false }
}
function Install-EditorExt($cli, $ext) {
  $cmd = (Get-Command $cli -ErrorAction SilentlyContinue).Source
  if (-not $cmd) { return $false }
  try {
    $out = @(& $cmd --install-extension $ext 2>&1)
    if (Test-EditorExt $cli $ext -or ([bool](& $cmd --list-extensions 2>$null | Where-Object { $_ -eq $ext }))) { return $true }
    if ($cli -eq 'cursor' -and (Copy-ExtFromVsCode $ext)) { return $true }
  } catch {}
  return $false
}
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
  $dll = Join-Path $env:LOCALAPPDATA "OmarchyThemeSystem\OmarchyNative-$($PSVersionTable.PSVersion.Major)-2.dll"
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
  [DllImport("user32.dll")]
  public static extern int GetSystemMetrics(int nIndex);

  // Per-display wallpaper: the classic SystemParametersInfo call uses one image
  // on every display, so themes with several backgrounds can't spread them out.
  // IDesktopWallpaper (shell COM) can, and sets Fit independently per display.
  // Interface order is the documented vtable order; Position: 0 center, 1 tile,
  // 2 stretch, 3 fit, 4 fill, 5 span.
  [ComImport, Guid("B47B6FC7-2C03-4F8D-8E3D-788E1C10917A"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
  private interface IDesktopWallpaper {
    [PreserveSig] int SetWallpaper([MarshalAs(UnmanagedType.LPWStr)] string monitorId, [MarshalAs(UnmanagedType.LPWStr)] string file);
    [PreserveSig] int GetWallpaper([MarshalAs(UnmanagedType.LPWStr)] string monitorId, [MarshalAs(UnmanagedType.LPWStr)] out string path);
    [PreserveSig] int GetMonitorDevicePathAt(uint monitorIndex, out IntPtr path);
    [PreserveSig] int GetMonitorDevicePathCount(out uint count);
    void GetMonitorRECT(uint monitorIndex, out RECT rect);
    [PreserveSig] int GetPosition(out int position);
    [PreserveSig] int SetPosition(int position);
    [PreserveSig] int SetBackgroundColor(uint color);
    [PreserveSig] int GetBackgroundColor(out uint color);
    [PreserveSig] int SetSlideshow(IntPtr slideshow);
    [PreserveSig] int GetSlideshow(out IntPtr slideshow);
    [PreserveSig] int SetSlideshowOptions(int options);
    [PreserveSig] int GetSlideshowOptions(out int options);
    [PreserveSig] int GetStatus(out uint status);
    [PreserveSig] int AdvanceSlideshow([MarshalAs(UnmanagedType.LPWStr)] string monitorId, int direction);
    [PreserveSig] int Enable(bool enabled);
  }
  [StructLayout(LayoutKind.Sequential)]
  private struct RECT { public int Left, Top, Right, Bottom; }

  [ComImport, Guid("F728A3A2-68F3-4A7A-B194-A09CBD5FBCCB")]
  private class DesktopWallpaperClass { }

  public static bool SetWallpaperPerMonitor(string[] images, bool fit) {
    try {
      var wp = (IDesktopWallpaper)Activator.CreateInstance(typeof(DesktopWallpaperClass));
      uint count = 0;
      if (wp.GetMonitorDevicePathCount(out count) != 0 || count == 0) return false;
      for (uint i = 0; i < count; i++) {
        IntPtr path;
        if (wp.GetMonitorDevicePathAt(i, out path) != 0) continue;
        try {
          string id = Marshal.PtrToStringUni(path);
          wp.SetWallpaper(id, images[i % images.Length]);
          wp.SetPosition(fit ? 3 : 4);
        } finally { Marshal.FreeCoTaskMem(path); }
      }
      return true;
    } catch { return false; }
  }
  public static int MonitorCount() { return GetSystemMetrics(80); } // SM_CMONITORS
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
  if ($null -eq $obj) { return $null }
  $p = $obj.PSObject.Properties[$name]
  if ($p) { return $p.Value } else { return $null }
}

if ($Preinstall) {
  $utf8Pre = New-Object Text.UTF8Encoding $false
  $allThemes = @(Get-OmarchyThemes $Root)
  Write-Host "Pre-installing Omarchy assets for $($allThemes.Count) themes ..." -ForegroundColor Cyan

  # VS Code / Cursor theme extensions for every bundled theme
  foreach ($editor in @(@{ Cli='code'; Label='VS Code' }, @{ Cli='cursor'; Label='Cursor' })) {
    if ($Restore -or $env:OMARCHY_TEST) { continue }
    $cmd = Get-Command $editor.Cli -ErrorAction SilentlyContinue
    if (-not $cmd) { continue }
    $exts = @($allThemes | ForEach-Object { $_.vscode.extension } | Where-Object { $_ } | Select-Object -Unique)
    $missing = @($exts | Where-Object { -not (Test-EditorExt $editor.Cli $_) })
    if ($missing.Count -eq 0) { Write-Host "  $($editor.Label): all theme extensions already installed" -ForegroundColor DarkGray; continue }
    foreach ($ext in $missing) {
      try {
        if (Install-EditorExt $editor.Cli $ext) { Write-Host "  $($editor.Label) ext: $ext ready" -ForegroundColor DarkGray }
        else { Write-Host "  $($editor.Label) ext $ext skipped (not available)" -ForegroundColor Yellow }
      } catch { Write-Host "  $($editor.Label) ext $ext skipped: $_" -ForegroundColor Yellow }
    }
  }

  # OpenCode: every theme as a custom V2 theme file
  if (Get-Command opencode -ErrorAction SilentlyContinue) {
    $ocThemes = Join-Path $env:USERPROFILE '.config\opencode\themes'
    New-Item $ocThemes -ItemType Directory -Force | Out-Null
    foreach ($th in $allThemes) { [void](Write-OpenCodeTheme $Root $th $ocThemes) }
    Write-Host "  OpenCode: $($allThemes.Count) custom themes ready" -ForegroundColor Green
  }

  # Obsidian: snippet for every theme in every vault (not enabled until applied)
  try {
    $vaults = @()
    $oj = Get-Content "$env:APPDATA\obsidian\obsidian.json" -Raw -ErrorAction Stop | ConvertFrom-Json
    foreach ($v in $oj.vaults.PSObject.Properties) { $vaults += $v.Value.path }
    foreach ($vault in ($vaults | Select-Object -Unique)) {
      $obDir = Join-Path $vault '.obsidian'
      if (-not (Test-Path $obDir)) { continue }
      $snipDir = Join-Path $obDir 'snippets'; New-Item $snipDir -ItemType Directory -Force | Out-Null
      foreach ($th in $allThemes) {
        $css = Render-Template 'obsidian.css.tpl' $th (Get-Muted $th)
        $p = Join-Path (Convert-Path $snipDir) "omarchy-$($th.name).css"
        if (-not (Test-Path $p) -or ([IO.File]::ReadAllText($p) -ne $css)) { [IO.File]::WriteAllText($p, $css, $utf8Pre) }
      }
      Write-Host "  Obsidian: $($allThemes.Count) snippets ready ($vault)" -ForegroundColor Green
    }
  } catch { Write-Host "  Obsidian not found, skipped" -ForegroundColor DarkGray }

  # btop: every theme file next to the installed btop
  try {
    $btExe = (Get-Command btop -ErrorAction SilentlyContinue).Source
    if ($btExe) {
      $tgt = (Get-Item $btExe).Target; if ($tgt) { $btExe = @($tgt)[0] }
      $btConf = Join-Path (Split-Path $btExe -Parent) 'btop.conf'
      if (Test-Path $btConf) {
        $btThemes = Join-Path (Split-Path $btConf -Parent) 'themes'; New-Item $btThemes -ItemType Directory -Force | Out-Null
        foreach ($th in $allThemes) {
          $staged = Join-Path (Join-Path $Root "themes\$($th.name)") 'btop.theme'
          $btText = if (Test-Path $staged) { [IO.File]::ReadAllText($staged) } else { Render-Template 'btop.theme.tpl' $th (Get-Muted $th) }
          $p = Join-Path (Convert-Path $btThemes) "omarchy-$($th.name).theme"
          if (-not (Test-Path $p) -or ([IO.File]::ReadAllText($p) -ne $btText)) { [IO.File]::WriteAllText($p, $btText, $utf8Pre) }
        }
        Write-Host "  btop: $($allThemes.Count) themes ready" -ForegroundColor Green
      }
    }
  } catch { Write-Host "  btop not found, skipped" -ForegroundColor DarkGray }

  # Windows Terminal: all schemes in settings (current selected scheme left alone)
  try {
    $wtPath = @(Get-WindowsTerminalSettingsPaths | Where-Object { Test-Path $_ }) | Select-Object -First 1
    if ($wtPath) {
      $wt = Get-Content $wtPath -Raw | ConvertFrom-Json
      $keep = @($wt.schemes | Where-Object { $_.name -notlike 'Omarchy *' })
      $allSchemes = @($keep) + @($allThemes | ForEach-Object { Get-WindowsTerminalScheme $_ })
      $wt | Add-Member -NotePropertyName schemes -NotePropertyValue $allSchemes -Force
      $json = $wt | ConvertTo-Json -Depth 20
      if ([IO.File]::ReadAllText($wtPath) -ne $json) { Backup-File $wtPath; Set-Content $wtPath $json -Encoding UTF8 }
      Write-Host "  Windows Terminal: $($allThemes.Count) schemes ready" -ForegroundColor Green
    } else { Write-Host "  Windows Terminal settings not found, skipped" -ForegroundColor DarkGray }
  } catch { Write-Warning "Windows Terminal preinstall failed: $_" }

  Write-Host "Done: theme assets pre-installed." -ForegroundColor Cyan
  try { Stop-Transcript | Out-Null } catch {}
  exit 0
}

# ---------- Integrations: one file per app, run in integrations\apps.json order ----------
$omarchyRan = @{}
$omarchySteps = @((Get-Content (Join-Path $Root 'integrations\apps.json') -Raw | ConvertFrom-Json) | Where-Object { Use-App $_.key } | Where-Object { -not $omarchyRan[$_.file] -and ($omarchyRan[$_.file] = $true) })
$omarchyStep = 0
# restarting apps counts as the last step, so the bar ends when everything has the new theme
$omarchyTotal = $omarchySteps.Count + [int][bool]$RestartApps
foreach ($omarchyApp in $omarchySteps) {
  # registry-writing + process-spawning integrations no-op in the sandbox: the test
  # snapshot only sees files, and these would touch the real registry/profile.
  if ($env:OMARCHY_TEST -and $omarchyApp.key -in @('windows','console','icons','office','flow','rainmeter','spotify','omarchywm')) {
    Write-Host "  $($omarchyApp.label): skipped in sandbox test (real registry/process)" -ForegroundColor DarkGray
    continue
  }
  # the picker reads these lines from the log for its progress bar
  Write-Host "[step $((++$omarchyStep))/$omarchyTotal] $($omarchyApp.label)" -ForegroundColor DarkCyan
  . (Join-Path $Root "integrations\$($omarchyApp.file)")
}

# ---------- 11. Restart apps (only with -RestartApps) ----------
if ($RestartApps -and -not $env:OMARCHY_TEST) {
  Write-Host "[step $omarchyTotal/$omarchyTotal] Restarting apps" -ForegroundColor DarkCyan
  function Restart-App($procName) {
    try {
      $procs = Get-Process -Name $procName -ErrorAction SilentlyContinue
      if (-not $procs) { Write-Host "  $procName not running, nothing to restart" -ForegroundColor DarkGray; return }
      $exe = $null
      try { $exe = ($procs | Select-Object -First 1).Path } catch {}
      foreach ($p in $procs) { try { $p.CloseMainWindow() | Out-Null } catch {} }
      $sw = [Diagnostics.Stopwatch]::StartNew()
      while ($sw.ElapsedMilliseconds -lt 3000 -and (Get-Process -Name $procName -ErrorAction SilentlyContinue)) { Start-Sleep -Milliseconds 100 }
      $still = Get-Process -Name $procName -ErrorAction SilentlyContinue
      if ($still) {
        foreach ($p in $still) { try { Stop-Process -Id $p.Id -Force } catch {} }
        $sw.Restart()
        while ($sw.ElapsedMilliseconds -lt 2000 -and (Get-Process -Name $procName -ErrorAction SilentlyContinue)) { Start-Sleep -Milliseconds 100 }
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
