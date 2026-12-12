# Sourced by scripts\Set-OmarchyTheme.ps1, which provides $T, $Restore, $O, $B and the helpers.
# ---------- JetBrains IDEs (editor scheme light/dark flip; chrome needs a theme plugin) ----------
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
