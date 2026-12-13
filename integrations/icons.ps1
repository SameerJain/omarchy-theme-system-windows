# Sourced by scripts\Set-OmarchyTheme.ps1, which provides $T, $Restore, $O, $B and the helpers.
# ---------- Desktop + folder icons ----------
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
    $curPc = (Get-ItemProperty $thispc -Name '(default)' -ErrorAction SilentlyContinue).'(default)'
    $curEmpty = (Get-ItemProperty $bin -Name 'empty' -ErrorAction SilentlyContinue).empty
    $curFull = (Get-ItemProperty $bin -Name 'full' -ErrorAction SilentlyContinue).full
    $curSi = (Get-ItemProperty $si -Name '3' -ErrorAction SilentlyContinue).'3'
    $wantSi = $(if ($Restore) { $null } else { $fi })
    if ((-not $Restore -and ($curPc -eq $pcIcon) -and ($curEmpty -eq $re) -and ($curFull -eq $rf) -and ($curSi -eq $wantSi)) -or ($Restore -and (-not $curSi) -and ($curPc -eq $pcIcon))) {
      Write-Host "  Icons -> already $(if ($Restore) { 'original' } else { $T.displayName })" -ForegroundColor DarkGray
    } else {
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
  }
} catch { Write-Warning "Icons failed: $_" }
