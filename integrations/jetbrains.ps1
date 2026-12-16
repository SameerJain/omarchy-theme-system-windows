# The editor reads a user color scheme at startup. Leave IDE chrome and plugins alone.
try {
  if (-not $Restore) {
    $parent = if ($T.windows.personalizeAppsLight) { 'Default' } else { 'Darcula' }
    $scheme = (Render-Template 'jetbrains.icls').Replace('PARENT',$parent).Replace('#','')
  }
  foreach ($d in Get-ChildItem "$env:APPDATA\JetBrains" -Directory -ErrorAction SilentlyContinue) {
    $cs = Join-Path $d.FullName 'options\colors.scheme.xml'
    $icls = Join-Path $d.FullName 'colors\Omarchy.icls'
    if (-not (Test-Path $cs)) { continue }
    $x = [IO.File]::ReadAllText($cs)
    if ($x -notmatch 'global_color_scheme name="([^"]+)"') { continue }
    $current = $Matches[1]
    $old = if (Test-Path $icls) { [IO.File]::ReadAllText($icls) }
    if ($null -ne $old -and -not $old.StartsWith('<!-- created by Omarchy for Windows -->')) {
      Write-Host "  JetBrains $($d.Name) has its own Omarchy.icls, skipped" -ForegroundColor Yellow
      continue
    }
    if ($Restore) {
      $want = Get-BaselineProp (Get-BaselineProp $O 'jetbrainsSchemes') $d.Name
      if (-not $want -and (Test-Path "$cs.bak-omarchy")) {
        $want = [regex]::Match([IO.File]::ReadAllText("$cs.bak-omarchy"), 'global_color_scheme name="([^"]+)"').Groups[1].Value
      }
      if (-not $want) { continue }
    } else {
      Backup-File $cs
      $want = 'Omarchy'
      if ($old -cne $scheme) {
        New-Item (Split-Path $icls) -ItemType Directory -Force | Out-Null
        [IO.File]::WriteAllText($icls, $scheme)
      }
    }
    if ($current -ne $want) {
      [IO.File]::WriteAllText($cs, $x.Replace('global_color_scheme name="' + $current + '"', 'global_color_scheme name="' + $want + '"'))
    }
    if ($Restore -and $old -and $want -ne 'Omarchy') { Remove-Item -LiteralPath $icls }
    Write-Host "  JetBrains $($d.Name) -> $want (reopen IDE to reload)" -ForegroundColor Green
  }
} catch { Write-Warning "JetBrains failed: $_" }
