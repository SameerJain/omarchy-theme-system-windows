# Sourced by scripts\Set-OmarchyTheme.ps1, which provides $T, $Restore, $O, $B and the helpers.
# ---------- Console palette (classic cmd / PS 5.1 window colors) ----------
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
