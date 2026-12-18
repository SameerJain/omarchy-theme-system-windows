# Sourced by scripts\Set-OmarchyTheme.ps1, which provides $T, $Restore, $O, $B and the helpers.
# ---------- qBittorrent (folder UI theme: config.json palette + stylesheet) ----------
try {
  $qbIni = "$env:APPDATA\qBittorrent\qBittorrent.ini"
  $qbDir = "$env:APPDATA\qBittorrent\omarchy-theme"
  $utf8 = New-Object Text.UTF8Encoding $false
  # qBittorrent keeps settings in memory and writes them on exit, so the ini is only touched while it's closed
  $running = -not $env:OMARCHY_TEST -and (Get-Process qbittorrent -ErrorAction SilentlyContinue)
  if (-not (Test-Path $qbIni)) { Write-Host "  qBittorrent not found, skipped" -ForegroundColor DarkGray }
  elseif ($Restore) {
    if ($running) { Write-Host "  qBittorrent is open: quit it from the tray, then restore again" -ForegroundColor Yellow }
    else {
      if (Test-Path "$qbIni.bak-omarchy") { Copy-Item "$qbIni.bak-omarchy" $qbIni -Force }
      Remove-Item $qbDir -Recurse -Force -ErrorAction SilentlyContinue
      Write-Host "  qBittorrent -> original UI theme" -ForegroundColor Green
    }
  } else {
    $sel = $T.selectionBackground; $dim = $T.brightBlack
    $colors = [ordered]@{
      'Palette.Window' = $T.background; 'Palette.WindowText' = $T.foreground; 'Palette.Base' = $T.background
      'Palette.AlternateBase' = $T.backgroundDark; 'Palette.Text' = $T.foreground; 'Palette.ToolTipBase' = $T.backgroundDark
      'Palette.ToolTipText' = $T.foreground; 'Palette.BrightText' = $T.foregroundBright; 'Palette.Highlight' = $sel
      'Palette.HighlightedText' = $T.selectionForeground; 'Palette.Button' = $T.background; 'Palette.ButtonText' = $T.foreground
      'Palette.Link' = $T.accent; 'Palette.LinkVisited' = $T.magenta; 'Palette.Light' = $dim; 'Palette.Midlight' = $dim
      'Palette.Mid' = $T.extra.border; 'Palette.Dark' = $T.backgroundDark; 'Palette.Shadow' = $T.backgroundDark
      'Palette.WindowTextDisabled' = $dim; 'Palette.TextDisabled' = $dim; 'Palette.ButtonTextDisabled' = $dim
      'Log.Time' = $dim; 'Log.Normal' = $T.foreground; 'Log.Info' = $T.blue; 'Log.Warning' = $T.yellow; 'Log.Critical' = $T.red; 'Log.BannedPeer' = $T.red
      'TransferList.Downloading' = $T.green; 'TransferList.DownloadingMetadata' = $T.green; 'TransferList.ForcedDownloading' = $T.green
      'TransferList.StalledDownloading' = $dim; 'TransferList.Uploading' = $T.accent; 'TransferList.ForcedUploading' = $T.accent
      'TransferList.StalledUploading' = $dim; 'TransferList.QueuedDownloading' = $T.yellow; 'TransferList.QueuedUploading' = $T.yellow
      'TransferList.Allocating' = $T.yellow; 'TransferList.CheckingDownloading' = $T.cyan; 'TransferList.CheckingUploading' = $T.cyan
      'TransferList.CheckingResumeData' = $T.cyan; 'TransferList.Moving' = $T.cyan; 'TransferList.PausedDownloading' = $dim
      'TransferList.PausedUploading' = $dim; 'TransferList.MissingFiles' = $T.red; 'TransferList.Error' = $T.red
    }
    New-Item $qbDir -ItemType Directory -Force | Out-Null
    [IO.File]::WriteAllText("$qbDir\config.json", (@{ colors = $colors } | ConvertTo-Json), $utf8)
    # the native Windows style ignores most of the palette; a stylesheet colors every widget
    [IO.File]::WriteAllText("$qbDir\stylesheet.qss", "/* created by Omarchy for Windows: $($T.displayName) */`r`nQWidget { background-color: $($T.background); color: $($T.foreground); selection-background-color: $sel; selection-color: $($T.selectionForeground); }`r`n", $utf8)
    $path = "$qbDir\config.json" -replace '\\', '/'
    $ini = [IO.File]::ReadAllText($qbIni)
    $next = $ini -replace '(?m)^General\\(UseCustomUITheme|CustomUIThemePath)=.*\r?\n?', ''
    $lines = "General\CustomUIThemePath=$path`r`nGeneral\UseCustomUITheme=true`r`n"
    $next = if ($next -match '(?m)^\[Preferences\]\r?$') { $next -replace '(?m)^\[Preferences\]\r?\n', ('[Preferences]' + "`r`n" + $lines) } else { $next.TrimEnd() + "`r`n`r`n[Preferences]`r`n" + $lines }
    if ($ini -match [regex]::Escape("CustomUIThemePath=$path") -and $ini -match '(?m)^General\\UseCustomUITheme=true') {
      Write-Host "  qBittorrent -> $($T.displayName) (reopen qBittorrent to load it)" -ForegroundColor Green
    } elseif ($running) {
      Write-Host "  qBittorrent is open: quit it from the tray and apply once more to switch it to the Omarchy theme" -ForegroundColor Yellow
    } else {
      Backup-File $qbIni
      [IO.File]::WriteAllText($qbIni, $next, $utf8)
      Write-Host "  qBittorrent -> $($T.displayName) (reopen qBittorrent to load it)" -ForegroundColor Green
    }
  }
} catch { Write-Warning "qBittorrent failed: $_" }
