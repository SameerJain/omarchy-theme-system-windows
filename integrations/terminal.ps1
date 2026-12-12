# Sourced by scripts\Set-OmarchyTheme.ps1, which provides $T, $Restore, $O, $B and the helpers.
# ---------- Windows Terminal ----------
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
