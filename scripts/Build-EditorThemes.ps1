# Offline, data-only VSIX for palettes without an upstream editor theme.
param([Parameter(Mandatory)][string]$OutFile)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
. "$PSScriptRoot\Theme.ps1"
. "$PSScriptRoot\Colors.ps1"
Add-Type -AssemblyName System.IO.Compression.FileSystem
$version = (Get-Content "$root\VERSION" -Raw).Trim().TrimStart('v')
$zip = [IO.Compression.ZipFile]::Open($OutFile, 'Create')
function Add-TextFile($path, $body) {
  $writer = [IO.StreamWriter]::new($zip.CreateEntry($path).Open())
  try { $writer.Write($body) } finally { $writer.Dispose() }
}
try {
  $entries = foreach ($t in Get-OmarchyThemes $root) {
    if ($t.vscode.extension -ne 'omarchy-local.palette-themes') { continue }
    $file = "themes/$($t.name).json"
    $mode = if ($t.windows.personalizeAppsLight) { 'vs' } else { 'vs-dark' }
    $colors = [ordered]@{
      'editor.background'=$t.background; 'editor.foreground'=$t.foreground; 'editorCursor.foreground'=$t.cursor
      'editor.selectionBackground'=$t.selectionBackground; 'editorLineNumber.foreground'=Get-Muted $t
      'sideBar.background'=$t.backgroundDark; 'activityBar.background'=$t.backgroundDark; 'focusBorder'=$t.accent
      'tab.activeBorderTop'=$t.accent; 'statusBar.background'=$t.background; 'statusBar.foreground'=$t.foreground
      'terminal.background'=$t.background; 'terminal.foreground'=$t.foreground
    }
    $tokens = foreach ($pair in @(@('comment',(Get-Muted $t)),@('keyword',$t.magenta),@('string',$t.green),@('constant.numeric',$t.yellow),@('entity.name.function',$t.blue),@('entity.name.type',$t.cyan))) {
      @{scope=$pair[0];settings=@{foreground=$pair[1]}}
    }
    Add-TextFile "extension/$file" (@{colors=$colors;tokenColors=@($tokens)} | ConvertTo-Json -Depth 6)
    @{label=$t.vscode.colorTheme;uiTheme=$mode;path="./$file"}
  }
  $package = @{name='palette-themes';publisher='omarchy-local';version=$version;displayName='Omarchy Palettes'
    engines=@{vscode='^1.70.0'};categories=@('Themes');contributes=@{themes=@($entries)}}
  Add-TextFile 'extension/package.json' ($package | ConvertTo-Json -Depth 6)
  Add-TextFile '[Content_Types].xml' '<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types"><Default Extension="json" ContentType="application/json"/><Default Extension="vsixmanifest" ContentType="text/xml"/></Types>'
  Add-TextFile 'extension.vsixmanifest' @"
<PackageManifest Version="2.0.0" xmlns="http://schemas.microsoft.com/developer/vsx-schema/2011">
  <Metadata><Identity Language="en-US" Id="palette-themes" Version="$version" Publisher="omarchy-local"/><DisplayName>Omarchy Palettes</DisplayName><Description>Local editor colors</Description><Categories>Themes</Categories><Properties><Property Id="Microsoft.VisualStudio.Code.Engine" Value="^1.70.0"/></Properties></Metadata>
  <Installation><InstallationTarget Id="Microsoft.VisualStudio.Code"/></Installation>
  <Dependencies/><Assets><Asset Type="Microsoft.VisualStudio.Code.Manifest" Path="extension/package.json" Addressable="true"/></Assets>
</PackageManifest>
"@
} finally { $zip.Dispose() }
