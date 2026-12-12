# Color helpers shared by the applier and the tests.
function Get-Luminance($hex) {
  $h = ([string]$hex).TrimStart('#')
  $c = 0, 2, 4 | ForEach-Object {
    $v = [Convert]::ToInt32($h.Substring($_, 2), 16) / 255
    if ($v -le 0.03928) { $v / 12.92 } else { [Math]::Pow(($v + 0.055) / 1.055, 2.4) }
  }
  return 0.2126 * $c[0] + 0.7152 * $c[1] + 0.0722 * $c[2]
}
function Get-Contrast($a, $b) {
  $la = Get-Luminance $a; $lb = Get-Luminance $b
  return ([Math]::Max($la, $lb) + 0.05) / ([Math]::Min($la, $lb) + 0.05)
}
# Muted text (comments, headers): the palette's "white" is a dim grey that some themes make too faint.
function Get-Muted($t) {
  foreach ($c in $t.white, $t.brightBlack) { if ((Get-Contrast $c $t.background) -ge 3) { return $c } }
  return $t.foreground
}
