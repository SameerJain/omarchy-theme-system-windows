# Sourced by scripts\Set-OmarchyTheme.ps1, which provides $T, $Restore, $O, $B and the helpers.
# ---------- CLI tools (bat + delta + fzf + eza + mintty, all follow the palette) ----------
if ($env:OMARCHY_TEST) { Write-Host "  CLI tools: skipped in sandbox test (real User env + git config)" -ForegroundColor DarkGray; return }
try {
  # bat/delta share bat's syntax-theme registry (verified via bat --list-themes / delta --list-syntax-themes)
  $batMap = @{
    'tokyo-night'='TwoDark'; 'catppuccin'='Catppuccin Mocha'; 'catppuccin-latte'='Catppuccin Latte';
    'everforest'='Solarized (dark)'; 'flexoki-light'='OneHalfLight'; 'gruvbox'='gruvbox-dark';
    'hackerman'='DarkNeon'; 'jade-horse'='OneHalfDark'; 'kanagawa'='Monokai Extended';
    'last-horizon'='1337'; 'lumon'='Coldark-Dark'; 'matte-black'='Monokai Extended Bright';
    'miasma'='zenburn'; 'nord'='Nord'; 'retro-82'='Sublime Snazzy'; 'ristretto'='gruvbox-dark';
    'rose-pine'='GitHub'; 'anduril-bluechip'='Visual Studio Dark+'; 'ethereal'='Dracula';
    'solitude'='ansi'; 'starship'='1337'; 'vantablack'='base16'; 'white'='GitHub'; 'lupine'='OneHalfLight'
  }
  $syn = $batMap[$T.name]; if (-not $syn) { $syn = 'TwoDark' }
  $cliMark = "# created by Omarchy for Windows"
  $batConf = "$env:APPDATA\bat\config"
  if ($Restore) {
    if (Test-Path $batConf) {
      if ((Get-Content $batConf -TotalCount 1) -eq $cliMark) { Remove-Item $batConf -Force }
      else {
        # only the --theme line goes back, your other bat settings stay
        $keep = @(Get-Content $batConf | Where-Object { $_ -notmatch '^--theme=' })
        if (Test-Path "$batConf.bak-omarchy") { $keep += @(Get-Content "$batConf.bak-omarchy" | Where-Object { $_ -match '^--theme=' }) }
        [IO.File]::WriteAllLines($batConf, [string[]]$keep)
      }
    }
    # only the delta theme goes back; copying the old file over would lose git settings made since
    $gc = "$env:USERPROFILE\.gitconfig"
    $origSyn = $null; if (Test-Path "$gc.bak-omarchy") { $origSyn = & git config --file "$gc.bak-omarchy" --get delta.syntax-theme }
    if ($origSyn) { & git config --global delta.syntax-theme $origSyn } else { & git config --global --unset delta.syntax-theme }
    # baseline env values are empty, so removing the variable restores the original
    foreach ($v in @('FZF_DEFAULT_OPTS','EZA_COLORS')) { [Environment]::SetEnvironmentVariable($v, $null, 'User') }
    $mrc = "$env:USERPROFILE\.minttyrc"
    if ((Test-Path $mrc) -and ((Get-Content $mrc -TotalCount 1) -eq $cliMark)) { Remove-Item $mrc -Force }
    Write-Host "  CLI tools -> originals (bat/delta/fzf/eza/mintty)" -ForegroundColor Green
  } else {
    # bat pager theme
    # bat takes a byte-order mark for a file name, so WriteAllLines (which adds none) and not Set-Content
    if (Test-Path $batConf) {
      Backup-File $batConf
      $keep = @(Get-Content $batConf | Where-Object { $_ -notmatch '^--theme=' })
    } else {
      New-Item (Split-Path $batConf -Parent) -ItemType Directory -Force | Out-Null
      $keep = @($cliMark)
    }
    [IO.File]::WriteAllLines($batConf, [string[]]($keep + "--theme=`"$syn`""))
    Write-Host "  bat -> $syn" -ForegroundColor Green
    # delta diff theme: git edits its own config, so nothing else in it can be disturbed
    $gc = "$env:USERPROFILE\.gitconfig"
    if (Test-Path $gc) {
      Backup-File $gc
      $curSyn = (& git config --global --get delta.syntax-theme 2>$null | Select-Object -First 1)
      if ($curSyn -ne $syn) { & git config --global delta.syntax-theme $syn }
      Write-Host "  delta -> $syn" -ForegroundColor Green
    }
    # fzf finder colors (user env, picked up by new shells)
    $fzf = "--color=fg:#$($T.foreground.TrimStart('#')),bg:#$($T.background.TrimStart('#')),hl:#$($T.accent.TrimStart('#')),fg+:#$($T.foregroundBright.TrimStart('#')),bg+:#$($T.selectionBackground.TrimStart('#')),hl+:#$($T.accent.TrimStart('#')),info:#$($T.yellow.TrimStart('#')),prompt:#$($T.green.TrimStart('#')),pointer:#$($T.cyan.TrimStart('#')),marker:#$($T.magenta.TrimStart('#')),spinner:#$($T.cyan.TrimStart('#')),header:#$($Muted.TrimStart('#'))"
    if ([Environment]::GetEnvironmentVariable('FZF_DEFAULT_OPTS', 'User') -ne $fzf) {
      [Environment]::SetEnvironmentVariable('FZF_DEFAULT_OPTS', $fzf, 'User')
    }
    Write-Host "  fzf -> palette ($($T.displayName))" -ForegroundColor Green
    # eza file colors (LS_COLORS style user env)
    $eza = "di=1;38;2;$(HexToRgb $T.accent):fi=38;2;$(HexToRgb $T.foreground):ex=38;2;$(HexToRgb $T.green):ln=38;2;$(HexToRgb $T.cyan):or=38;2;$(HexToRgb $T.red):pi=38;2;$(HexToRgb $T.yellow):so=38;2;$(HexToRgb $T.magenta):*.zip=38;2;$(HexToRgb $T.yellow):*.7z=38;2;$(HexToRgb $T.yellow):*.png=38;2;$(HexToRgb $T.magenta):*.jpg=38;2;$(HexToRgb $T.magenta)"
    if ([Environment]::GetEnvironmentVariable('EZA_COLORS', 'User') -ne $eza) {
      [Environment]::SetEnvironmentVariable('EZA_COLORS', $eza, 'User')
    }
    Write-Host "  eza -> palette ($($T.displayName))" -ForegroundColor Green
    # mintty (Git Bash) palette file
    $mrc = "$env:USERPROFILE\.minttyrc"
    if (-not (Test-Path $mrc) -or (Get-Content $mrc -TotalCount 1) -eq $cliMark) {
      $mt = @($cliMark,
        "ForegroundColour=$((HexToRgb $T.foreground) -replace ';',',')",
        "BackgroundColour=$((HexToRgb $T.background) -replace ';',',')",
        "CursorColour=$((HexToRgb $T.cursor) -replace ';',',')",
        "Black=$((HexToRgb $T.black) -replace ';',',')",
        "BoldBlack=$((HexToRgb $T.brightBlack) -replace ';',',')",
        "Red=$((HexToRgb $T.red) -replace ';',',')",
        "BoldRed=$((HexToRgb $T.brightRed) -replace ';',',')",
        "Green=$((HexToRgb $T.green) -replace ';',',')",
        "BoldGreen=$((HexToRgb $T.brightGreen) -replace ';',',')",
        "Yellow=$((HexToRgb $T.yellow) -replace ';',',')",
        "BoldYellow=$((HexToRgb $T.brightYellow) -replace ';',',')",
        "Blue=$((HexToRgb $T.blue) -replace ';',',')",
        "BoldBlue=$((HexToRgb $T.brightBlue) -replace ';',',')",
        "Magenta=$((HexToRgb $T.magenta) -replace ';',',')",
        "BoldMagenta=$((HexToRgb $T.brightMagenta) -replace ';',',')",
        "Cyan=$((HexToRgb $T.cyan) -replace ';',',')",
        "BoldCyan=$((HexToRgb $T.brightCyan) -replace ';',',')",
        "White=$((HexToRgb $T.white) -replace ';',',')",
        "BoldWhite=$((HexToRgb $T.brightWhite) -replace ';',',')")
      [IO.File]::WriteAllLines($mrc, [string[]]$mt)
      Write-Host "  mintty -> palette ($($T.displayName))" -ForegroundColor Green
    } else { Write-Host "  mintty has your own .minttyrc, left alone" -ForegroundColor DarkGray }
  }
} catch { Write-Warning "CLI tools failed: $_" }
