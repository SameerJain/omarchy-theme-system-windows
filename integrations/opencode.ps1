# Sourced by scripts\Set-OmarchyTheme.ps1, which provides $T, $Restore, $O, $B and the helpers.
# ---------- OpenCode TUI (cli.json theme.name + mode; built-ins per opencode.ai/docs/themes) ----------
try {
  $ocMap = @{
    'tokyo-night'='tokyonight'; 'catppuccin'='catppuccin'; 'catppuccin-latte'='catppuccin';
    'everforest'='everforest'; 'flexoki-light'='flexoki'; 'gruvbox'='gruvbox'; 'kanagawa'='kanagawa';
    'nord'='nord'; 'rose-pine'='rosepine'; 'white'='github'; 'lupine'='github';
    'anduril-bluechip'='cobalt2'; 'ethereal'='palenight'; 'hackerman'='matrix'; 'jade-horse'='osaka-jade';
    'last-horizon'='zenburn'; 'lumon'='nightowl'; 'matte-black'='orng'; 'miasma'='one-dark';
    'retro-82'='synthwave84'; 'ristretto'='dracula'; 'solitude'='carbonfox'; 'starship'='cursor';
    'vantablack'='vercel'
  }
  $cli = "$env:USERPROFILE\.config\opencode\cli.json"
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
    $name = $ocMap[$T.name]; if (-not $name) { $name = 'opencode' }
    $mode = if ($T.windows.personalizeAppsLight -eq 1) { 'light' } else { 'dark' }
    if (Test-Path $cli) { Backup-File $cli; $cj = Get-Content $cli -Raw | ConvertFrom-Json }
    else { $cj = New-Object PSObject; New-Item (Split-Path $cli -Parent) -ItemType Directory -Force | Out-Null }
    $cj | Add-Member -NotePropertyName theme -NotePropertyValue @{ name = $name; mode = $mode } -Force
    [IO.File]::WriteAllText($cli, ($cj | ConvertTo-Json -Depth 20))
    Write-Host "  OpenCode -> $name ($mode)" -ForegroundColor Green
  }
} catch { Write-Warning "OpenCode failed: $_" }
