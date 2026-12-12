# Sourced by scripts\Set-OmarchyTheme.ps1, which provides $T, $Restore, $O, $B and the helpers.
# ---------- CLI extras (lazygit theme; btop staged) ----------
try {
  $lg = "$env:APPDATA\lazygit\config.yml"
  $marker = "# created by Omarchy for Windows"
  if ($Restore) {
    if ((Test-Path $lg) -and (Get-Content $lg -TotalCount 1) -eq $marker) { Remove-Item $lg; Write-Host "  lazygit theme removed" -ForegroundColor Green }
    else { Write-Host "  lazygit config isn't ours, left alone" -ForegroundColor DarkGray }
  } elseif (-not (Get-Command lazygit -ErrorAction SilentlyContinue)) {
    Write-Host "  lazygit not installed, skipped (btop themes live in themes\<name>\btop.theme)" -ForegroundColor DarkGray
  } elseif ((Test-Path $lg) -and (Get-Content $lg -TotalCount 1) -ne $marker) {
    Write-Host "  lazygit has your own config, left alone" -ForegroundColor DarkGray
  } else {
    New-Item "$env:APPDATA\lazygit" -ItemType Directory -Force | Out-Null
    $yml = @"
$marker
gui:
  theme:
    activeBorderColor:
      - "$($T.accent)"
      - bold
    inactiveBorderColor:
      - "$($T.brightBlack)"
    searchingActiveBorderColor:
      - "$($T.accent)"
      - bold
    optionsTextColor:
      - "$($T.accent)"
    selectedLineBgColor:
      - "$($T.selectionBackground)"
    defaultFgColor:
      - "$($T.foregroundBright)"
    unstagedChangesColor:
      - "$($T.red)"
"@
    # no BOM, so the first line reads back as the marker
    [IO.File]::WriteAllText($lg, $yml, (New-Object Text.UTF8Encoding $false))
    Write-Host "  lazygit theme -> $($T.displayName)" -ForegroundColor Green
  }
} catch { Write-Warning "Extras failed: $_" }
