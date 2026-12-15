# Sourced by scripts\Set-OmarchyTheme.ps1, which provides $T, $Restore, $O, $B and the helpers.
# ---------- Claude Code (custom theme file + theme setting; hot-reloads) ----------
try {
  $claudeDir = "$env:USERPROFILE\.claude"
  $settings = Join-Path $claudeDir 'settings.json'
  $themeFile = Join-Path $claudeDir 'themes\omarchy.json'
  $utf8 = New-Object Text.UTF8Encoding $false
  if (-not (Test-Path $claudeDir)) { Write-Host "  Claude Code not found, skipped" -ForegroundColor DarkGray }
  elseif ($Restore) {
    Remove-Item $themeFile -Force -ErrorAction SilentlyContinue
    if (Test-Path $settings) {
      $origHas = $false; $origTheme = $null
      if (Test-Path "$settings.bak-omarchy") {
        try {
          $orig = Get-Content "$settings.bak-omarchy" -Raw | ConvertFrom-Json
          if ($orig.PSObject.Properties['theme']) { $origHas = $true; $origTheme = $orig.theme }
        } catch {}
      }
      $prev = [IO.File]::ReadAllText($settings)
      $sj = $prev | ConvertFrom-Json
      if ($origHas) { $sj | Add-Member -NotePropertyName theme -NotePropertyValue $origTheme -Force }
      elseif ($sj.PSObject.Properties['theme']) { $sj.PSObject.Properties.Remove('theme') }
      $json = $sj | ConvertTo-Json -Depth 30
      if ($prev.TrimEnd() -ne $json.TrimEnd()) { [IO.File]::WriteAllText($settings, $json, $utf8) }
    }
    Write-Host "  Claude Code -> original theme restored" -ForegroundColor Green
  } else {
    $json = Render-Template 'claude.json.tpl'
    $dir = Split-Path $themeFile -Parent
    New-Item $dir -ItemType Directory -Force | Out-Null
    if (-not (Test-Path $themeFile) -or ([IO.File]::ReadAllText($themeFile) -ne $json)) { [IO.File]::WriteAllText($themeFile, $json, $utf8) }
    if (Test-Path $settings) {
      $prev = [IO.File]::ReadAllText($settings)
      $sj = $prev | ConvertFrom-Json
      $sj | Add-Member -NotePropertyName theme -NotePropertyValue 'custom:omarchy' -Force
      $next = $sj | ConvertTo-Json -Depth 30
      if ($prev.TrimEnd() -ne $next.TrimEnd()) { Backup-File $settings; [IO.File]::WriteAllText($settings, $next, $utf8) }
    } else {
      [IO.File]::WriteAllText($settings, "{`"theme`": `"custom:omarchy`"}", $utf8)
    }
    Write-Host "  Claude Code -> custom:omarchy ($($T.displayName), hot-reloads)" -ForegroundColor Green
  }
} catch { Write-Warning "Claude Code failed: $_" }
