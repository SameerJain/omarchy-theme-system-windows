# Sourced by scripts\Set-OmarchyTheme.ps1, which provides $T, $Restore, $O, $B and the helpers.
# ---------- Obsidian (per-theme snippet switch) ----------
try {
  $vaults = @()
  try {
    $oj = Get-Content "$env:APPDATA\obsidian\obsidian.json" -Raw | ConvertFrom-Json
    foreach ($v in $oj.vaults.PSObject.Properties) { $vaults += $v.Value.path }
  } catch {}
  $vaults = $vaults | Select-Object -Unique
  $wantBt = if ($T.windows.personalizeAppsLight -eq 1) { 'light' } else { 'dark' }
  $needsOb = $false
  foreach ($vault in $vaults) {
    $app = Join-Path $vault ".obsidian\appearance.json"
    if (-not (Test-Path $app)) { continue }
    try {
      $a = Get-Content $app -Raw | ConvertFrom-Json
      $has = @($a.enabledCssSnippets) -contains "omarchy-$Theme"
      $aj = Join-Path (Split-Path $app -Parent) "app.json"
      $ajOk = $true
      if (Test-Path $aj) { $ajOk = ((Get-Content $aj -Raw | ConvertFrom-Json).baseTheme -eq $wantBt) }
      if ($Restore) { if (@($a.enabledCssSnippets | Where-Object { $_ -like 'omarchy-*' }).Count -gt 0) { $needsOb = $true } }
      elseif (-not ($has -and $ajOk)) { $needsOb = $true }
    } catch { $needsOb = $true }
  }
  if (-not $needsOb -and -not $Restore) {
    Write-Host "  Obsidian vault -> already omarchy-$Theme" -ForegroundColor DarkGray
    return
  }
  # Obsidian keeps appearance.json in memory and writes it back on exit, so close it first.
  # Close gently so it saves the note being typed; force only if it hangs.
  $obProcs = @()
  $obExe = $null
  if (-not $env:OMARCHY_TEST) { $obProcs = @(Get-Process Obsidian -ErrorAction SilentlyContinue) }
  if ($obProcs.Count -gt 0) {
    try { $obExe = $obProcs[0].Path } catch {}
    foreach ($p in $obProcs) { try { $p.CloseMainWindow() | Out-Null } catch {} }
    for ($i = 0; $i -lt 20 -and (Get-Process Obsidian -ErrorAction SilentlyContinue); $i++) { Start-Sleep -Milliseconds 500 }
    Get-Process Obsidian -ErrorAction SilentlyContinue | Stop-Process -Force
  }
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
  if ($obExe -and -not $env:OMARCHY_TEST) { Start-Process $obExe }
} catch { Write-Warning "Obsidian failed: $_" }
