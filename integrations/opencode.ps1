# Sourced by scripts\Set-OmarchyTheme.ps1, which provides $T, $Restore, $O, $B and the helpers.
# ---------- OpenCode TUI (custom Omarchy V2 theme in ~/.config/opencode/themes) ----------
try {
  $cli = "$env:USERPROFILE\.config\opencode\cli.json"
  $themesDir = "$env:USERPROFILE\.config\opencode\themes"
  if ($Restore) {
    # only the theme key goes back, anything added since stays
    if (Test-Path $cli) {
      $orig = if (Test-Path "$cli.bak-omarchy") { (Get-Content "$cli.bak-omarchy" -Raw | ConvertFrom-Json).theme }
      $cj = Get-Content $cli -Raw | ConvertFrom-Json
      $cj.PSObject.Properties.Remove('theme')
      if ($orig) { $cj | Add-Member -NotePropertyName theme -NotePropertyValue $orig }
      [IO.File]::WriteAllText($cli, ($cj | ConvertTo-Json -Depth 20))
      Write-Host "  OpenCode theme -> original (other cli.json settings kept)" -ForegroundColor Green
    } else { Write-Host "  OpenCode cli.json absent, nothing to restore" -ForegroundColor DarkGray }
  } else {
    $name = "omarchy-$($T.name)"
    $mode = if ($T.windows.personalizeAppsLight -eq 1) { 'light' } else { 'dark' }
    New-Item $themesDir -ItemType Directory -Force | Out-Null
    [void](Write-OpenCodeTheme $Root $T $themesDir)
    if (Test-Path $cli) { Backup-File $cli; $cj = Get-Content $cli -Raw | ConvertFrom-Json }
    else { $cj = New-Object PSObject; New-Item (Split-Path $cli -Parent) -ItemType Directory -Force | Out-Null }
    $cj | Add-Member -NotePropertyName theme -NotePropertyValue ([pscustomobject][ordered]@{ name = $name; mode = $mode }) -Force
    $json = $cj | ConvertTo-Json -Depth 20
    $prev = if (Test-Path $cli) { [IO.File]::ReadAllText($cli) } else { '' }
    if ($prev.TrimEnd() -ne $json.TrimEnd()) { [IO.File]::WriteAllText($cli, $json, (New-Object Text.UTF8Encoding $false)) }
    Write-Host "  OpenCode -> $name ($mode, custom theme)" -ForegroundColor Green
  }
} catch { Write-Warning "OpenCode failed: $_" }
