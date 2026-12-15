# Generates a complete OpenCode V2 custom theme document from an Omarchy palette.
# Skeleton comes from OpenCode's own documented V2 theme structure (base tokens + hue palettes).
function New-OpenCodeHueSteps($color, $fg, $bg) {
  return [pscustomobject][ordered]@{
    '100' = Mix-Hex $color $fg 55
    '200' = Mix-Hex $color $fg 35
    '300' = Mix-Hex $color $fg 15
    '400' = $color
    '500' = Mix-Hex $color $bg 35
    '600' = Mix-Hex $color $bg 55
    '700' = Mix-Hex $color $bg 70
    '800' = Mix-Hex $color $bg 82
    '900' = Mix-Hex $color $bg 90
  }
}
function New-OpenCodeNeutralSteps($fg, $bg) {
  return [pscustomobject][ordered]@{
    '100' = $fg
    '200' = Mix-Hex $fg $bg 25
    '300' = Mix-Hex $fg $bg 45
    '400' = Mix-Hex $fg $bg 58
    '500' = Mix-Hex $fg $bg 70
    '600' = Mix-Hex $fg $bg 80
    '700' = Mix-Hex $fg $bg 88
    '800' = Mix-Hex $fg $bg 94
    '900' = $bg
  }
}
function Write-OpenCodeTheme($Root, $ThemeObj, $Dir) {
  $tpl = Join-Path $Root 'templates\opencode.theme.json'
  $doc = Get-Content $tpl -Raw -Encoding UTF8 | ConvertFrom-Json
  $bg = $ThemeObj.background; $fg = $ThemeObj.foregroundBright
  $accent = New-OpenCodeHueSteps $ThemeObj.accent $fg $bg
  $hue = [pscustomobject][ordered]@{
    gray = (New-OpenCodeNeutralSteps $fg $bg)
    red = (New-OpenCodeHueSteps $ThemeObj.red $fg $bg)
    orange = (New-OpenCodeHueSteps $ThemeObj.extra.orange $fg $bg)
    yellow = (New-OpenCodeHueSteps $ThemeObj.yellow $fg $bg)
    green = (New-OpenCodeHueSteps $ThemeObj.green $fg $bg)
    cyan = (New-OpenCodeHueSteps $ThemeObj.cyan $fg $bg)
    blue = (New-OpenCodeHueSteps $ThemeObj.blue $fg $bg)
    purple = (New-OpenCodeHueSteps $ThemeObj.magenta $fg $bg)
    accent = $accent
    interactive = $accent
    neutral = (New-OpenCodeNeutralSteps $fg $bg)
  }
  $doc.dark.hue = $hue
  $doc.light.hue = $hue
  $json = $doc | ConvertTo-Json -Depth 30
  $path = Join-Path $Dir ("omarchy-$($ThemeObj.name).json")
  if ((Test-Path $path) -and ([IO.File]::ReadAllText($path) -eq $json)) { return $path }
  [IO.File]::WriteAllText($path, $json, (New-Object Text.UTF8Encoding $false))
  return $path
}
