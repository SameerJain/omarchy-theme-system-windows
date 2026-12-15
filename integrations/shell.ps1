# Sourced by scripts\Set-OmarchyTheme.ps1, which provides $T, $Restore, $O, $B and the helpers.
# ---------- PowerShell profiles (PSReadLine Tokyo Night block, idempotent) ----------
if ($env:OMARCHY_TEST) { Write-Host "  PowerShell profiles: skipped in sandbox test (real Documents)" -ForegroundColor DarkGray; return }
try {
  $block = @"
# >>> Omarchy $($T.displayName) >>>
try {
  Set-PSReadLineOption -Colors @{ Command = '$($T.blue)'; Parameter = '$($T.cyan)'; String = '$($T.green)'; Operator = '$($T.magenta)'; Variable = '$($T.brightCyan)'; Member = '$($T.foregroundBright)'; Type = '$($T.yellow)'; Number = '$($T.brightYellow)'; Comment = '$Muted'; ContinuationPrompt = '$Muted'; Emphasis = '$($T.accent)'; Error = '$($T.red)'; Selection = '$($T.selectionBackground)' } -ErrorAction SilentlyContinue
  # Starship's init sets STARSHIP_SHELL; its prompt wins over this one
  if (-not `$env:STARSHIP_SHELL) {
    # truecolor escapes: Write-Host -ForegroundColor only takes the 16 console color names
    function global:prompt {
      `$e = [char]27
      "`$e[38;2;$(HexToRgb $T.green)m$([char]0x276F)`$e[38;2;$(HexToRgb $T.accent)m`$(Split-Path -Leaf (Get-Location))`$e[0m "
    }
  }
} catch {}
# <<< Omarchy $($T.displayName) <<<
"@
  $profiles = @(
    "$([Environment]::GetFolderPath('MyDocuments'))\PowerShell\Microsoft.PowerShell_profile.ps1",
    "$([Environment]::GetFolderPath('MyDocuments'))\PowerShell\Microsoft.VSCode_profile.ps1",
    "$([Environment]::GetFolderPath('MyDocuments'))\WindowsPowerShell\Microsoft.PowerShell_profile.ps1"
  )
  foreach ($prof in $profiles) {
    try {
      $dir = Split-Path $prof -Parent
      if (-not (Test-Path $dir)) { New-Item $dir -ItemType Directory -Force | Out-Null }
      if (Test-Path $prof) {
        $content = [string](Get-Content $prof -Raw)
        # remove any previous Omarchy block
        $content = $content -replace '(?s)# >>> Omarchy.*?# <<< Omarchy.*?<<<\r?\n?', ''
        Backup-File $prof
      } elseif ($Restore) { continue } else { $content = "" }
      $out = $content.TrimEnd() + "`r`n"
      if (-not $Restore) { $out += $block + "`r`n" }
      $out | Set-Content $prof -Encoding UTF8
      Write-Host "  PowerShell profile $(if ($Restore) { 'cleaned' } else { 'themed' }) -> $(Split-Path (Split-Path $prof -Parent) -Leaf)/$(Split-Path $prof -Leaf)" -ForegroundColor Green
    } catch { Write-Warning "Profile $prof failed: $_" }
  }
} catch { Write-Warning "PowerShell profiles failed: $_" }
