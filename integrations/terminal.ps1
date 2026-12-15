# Sourced by scripts\Set-OmarchyTheme.ps1, which provides $T, $Restore, $O, $B and the helpers.
# ---------- Windows Terminal (Store, Preview or unpackaged settings.json) ----------
try {
  $wtPath = @(Get-WindowsTerminalSettingsPaths | Where-Object { Test-Path $_ }) | Select-Object -First 1
  if ($wtPath) {
    $prev = [IO.File]::ReadAllText($wtPath)
    $wt = $prev | ConvertFrom-Json
    $allThemes = @(Get-OmarchyThemes $Root)
    if ($Restore) {
      $origWt = $null
      if (Test-Path "$wtPath.bak-omarchy") { try { $origWt = Get-Content "$wtPath.bak-omarchy" -Raw | ConvertFrom-Json } catch {} }
      $kept = @($wt.schemes | Where-Object { $_.name -notlike 'Omarchy *' })
      $origHadSchemes = if ($origWt) { $null -ne $origWt.PSObject.Properties['schemes'] } else { $true }
      if ($kept.Count -gt 0) { $wt | Add-Member -NotePropertyName schemes -NotePropertyValue $kept -Force }
      elseif ($origHadSchemes) { $wt | Add-Member -NotePropertyName schemes -NotePropertyValue @() -Force }
      elseif ($wt.PSObject.Properties['schemes']) { $wt.PSObject.Properties.Remove('schemes') }
      $origColorFound = $false; $origColor = $null
      if ($origWt -and $origWt.profiles.defaults -and $origWt.profiles.defaults.PSObject.Properties['colorScheme']) {
        $origColorFound = $true; $origColor = $origWt.profiles.defaults.colorScheme
      }
      if ($wt.profiles.defaults) {
        $curColor = if ($wt.profiles.defaults.PSObject.Properties['colorScheme']) { $wt.profiles.defaults.colorScheme } else { $null }
        if ($origColorFound) { $wt.profiles.defaults | Add-Member -NotePropertyName colorScheme -NotePropertyValue $origColor -Force }
        elseif ($curColor -like 'Omarchy *') { $wt.profiles.defaults.PSObject.Properties.Remove('colorScheme') }
      }
      $schemeName = 'original'
    } else {
      $schemeName = $T.windowsTerminal.schemeName
      if (-not $wt.PSObject.Properties['schemes']) { $wt | Add-Member -NotePropertyName schemes -NotePropertyValue @() }
      $kept = @($wt.schemes | Where-Object { $_.name -notlike 'Omarchy *' })
      $wt.schemes = @($kept) + @($allThemes | ForEach-Object { Get-WindowsTerminalScheme $_ })
      if (-not $wt.profiles.defaults) { $wt.profiles | Add-Member -NotePropertyName defaults -NotePropertyValue ([pscustomobject]@{}) }
      if ($wt.profiles.defaults -is [string]) { $wt.profiles.defaults = [pscustomobject]@{} }
      $wt.profiles.defaults | Add-Member -NotePropertyName colorScheme -NotePropertyValue $schemeName -Force
    }
    $json = $wt | ConvertTo-Json -Depth 20
    if ($prev.TrimEnd() -ne $json.TrimEnd()) {
      Backup-File $wtPath
      Set-Content $wtPath $json -Encoding UTF8
      Write-Host "  Windows Terminal -> $schemeName" -ForegroundColor Green
    } else {
      Write-Host "  Windows Terminal -> $schemeName (already set)" -ForegroundColor DarkGray
    }
  } else { Write-Host "  Windows Terminal settings not found, skipped" -ForegroundColor Yellow }
} catch { Write-Warning "Windows Terminal failed: $_" }
