# Sourced by scripts\Set-OmarchyTheme.ps1, which provides $T, $Restore, $O, $B and the helpers.
# ---------- Neovim (LazyVim plugin spec, or a vanilla colorscheme file) ----------
try {
  # Same as Omarchy: the theme's neovim.lua is a LazyVim plugin spec dropped into lua\plugins.
  $nvPlugins = "$env:LOCALAPPDATA\nvim\lua\plugins"; $nvFile = Join-Path $nvPlugins 'omarchy-theme.lua'
  $nvSrc = Join-Path $ThemeDir 'neovim.lua'
  # vanilla configs have no lua\plugins spec dir, so they get a plain colorscheme file instead
  $nvColors = "$env:LOCALAPPDATA\nvim\colors"; $nvColorFile = Join-Path $nvColors 'omarchy.vim'
  $nvHome = "$env:LOCALAPPDATA\nvim"
  if (-not (Test-Path $nvHome)) { Write-Host "  Neovim config not found, skipped" -ForegroundColor DarkGray }
  elseif ($Restore) {
    Remove-Item $nvFile -Force -ErrorAction SilentlyContinue
    $col = if (Test-Path $nvColorFile) { try { [IO.File]::ReadAllText($nvColorFile) } catch { '' } } else { '' }
    if ($col -and ($col -match 'created by Omarchy for Windows')) { Remove-Item $nvColorFile -Force }
    Write-Host "  Neovim -> Omarchy colorscheme removed" -ForegroundColor Green
  } elseif (Test-Path $nvPlugins) {
    if (-not (Test-Path $nvSrc)) {
      # LazyVim: no upstream spec for this theme, your own colorscheme is used
      Write-Host "  Neovim: no upstream theme for $Theme, your own colorscheme is used" -ForegroundColor Green
    } else {
      Copy-Item $nvSrc $nvFile -Force
      Write-Host "  Neovim -> $($T.displayName) (LazyVim installs the plugin on next start)" -ForegroundColor Green
    }
  } else {
    $css = Render-Template 'nvim.colorscheme.vim'
    $cur = if (Test-Path $nvColorFile) { [IO.File]::ReadAllText($nvColorFile) } else { '' }
    if ($cur -eq $css) { Write-Host "  Neovim -> $($T.displayName) (already set)" -ForegroundColor DarkGray }
    else {
      New-Item $nvColors -ItemType Directory -Force | Out-Null
      [IO.File]::WriteAllText($nvColorFile, $css, (New-Object Text.UTF8Encoding $false))
      Write-Host "  Neovim -> $($T.displayName) colorscheme (set :colorscheme omarchy)" -ForegroundColor Green
    }
  }
} catch { Write-Warning "Neovim failed: $_" }
