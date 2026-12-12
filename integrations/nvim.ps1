# Sourced by scripts\Set-OmarchyTheme.ps1, which provides $T, $Restore, $O, $B and the helpers.
# ---------- Neovim (switches the installed tokyonight.nvim style) ----------
try {
  # Same as Omarchy: the theme's neovim.lua is a LazyVim plugin spec dropped into lua\plugins.
  $nvPlugins = "$env:LOCALAPPDATA\nvim\lua\plugins"; $nvFile = Join-Path $nvPlugins 'omarchy-theme.lua'
  $nvSrc = Join-Path $ThemeDir 'neovim.lua'
  if (-not (Test-Path $nvPlugins)) { Write-Host "  Neovim: no LazyVim lua\plugins folder, skipped" -ForegroundColor DarkGray }
  elseif ($Restore -or -not (Test-Path $nvSrc)) {
    Remove-Item $nvFile -Force -ErrorAction SilentlyContinue
    Write-Host "  Neovim -> $(if ($Restore) { 'Omarchy theme spec removed' } else { "no upstream Neovim theme for $Theme, your own colorscheme is used" })" -ForegroundColor Green
  } else {
    Copy-Item $nvSrc $nvFile -Force
    Write-Host "  Neovim -> $($T.displayName) (LazyVim installs the plugin on next start)" -ForegroundColor Green
  }
} catch { Write-Warning "Neovim failed: $_" }
