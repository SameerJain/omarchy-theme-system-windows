# Omarchy Theme System for Windows - graphical theme picker v2 (WPF, no dependencies)
# Features: live self-theming, search, per-app toggles with install detection,
# terminal/editor/browser preview, apply log.
Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase

$Root = Split-Path -Parent (Split-Path -Parent $PSCommandPath)
if (-not $Root -or $Root -eq "") { throw "Could not resolve the Omarchy project folder from the picker path." }
$ThemesDir = Join-Path $Root "themes"
$ApplyScript = Join-Path $Root "scripts\Set-OmarchyTheme.ps1"
$LogDir = Join-Path $Root "logs"

. (Join-Path $Root "scripts\Theme.ps1")
$Themes = @(Get-OmarchyThemes $Root)

$AppDefs = @(
  @{ Key='terminal';  Label='Terminal';    Test={ Test-Path "$env:LOCALAPPDATA\Packages\Microsoft.WindowsTerminal_8wekyb3d8bbwe\LocalState\settings.json" } },
  @{ Key='vscode';    Label='VS Code';     Test={ Test-Path "$env:APPDATA\Code\User\settings.json" } },
  @{ Key='cursor';    Label='Cursor';      Test={ Test-Path "$env:APPDATA\Cursor\User\settings.json" } },
  @{ Key='windows';   Label='Windows+wallpaper'; Test={ $true } },
  @{ Key='flow';      Label='Flow Launcher'; Test={ Test-Path "$env:APPDATA\FlowLauncher\Settings\Settings.json" } },
  @{ Key='chrome';    Label='Chrome';      Test={ Test-Path "$env:LOCALAPPDATA\Google\Chrome\User Data\Default\Preferences" } },
  @{ Key='edge';      Label='Edge';        Test={ Test-Path "$env:LOCALAPPDATA\Microsoft\Edge\User Data\Default\Preferences" } },
  @{ Key='zen';       Label='Zen Browser'; Test={ Test-Path "$env:APPDATA\zen\profiles.ini" } },
  @{ Key='firefox';   Label='Firefox';     Test={ Test-Path "$env:APPDATA\Mozilla\Firefox\profiles.ini" } },
  @{ Key='alacritty'; Label='Alacritty';   Test={ Test-Path "$env:APPDATA\alacritty" } },
  @{ Key='wezterm';   Label='WezTerm';     Test={ (Test-Path "$env:USERPROFILE\.config\wezterm") -or (Test-Path "$env:USERPROFILE\.wezterm.lua") } },
  @{ Key='discord';   Label='Discord theme plugin'; Test={ (Test-Path "$env:APPDATA\Vencord") -or (Test-Path "$env:APPDATA\BetterDiscord") } },
  @{ Key='shell';     Label='Shell prompt'; Test={ $true } },
  @{ Key='obsidian';  Label='Obsidian';    Test={ Test-Path "$env:APPDATA\obsidian\obsidian.json" } },
  @{ Key='starship';  Label='Starship';    Test={ Test-Path "$env:USERPROFILE\.config\starship.toml" } },
  @{ Key='powertoys'; Label='PowerToys';   Test={ Test-Path "$env:LOCALAPPDATA\Microsoft\PowerToys\settings.json" } },
  @{ Key='yasb';      Label='YASB (staged)'; Test={ Test-Path "$env:USERPROFILE\.config\yasb\styles.css" } },
  @{ Key='console';   Label='Console colors'; Test={ $true } },
  @{ Key='icons';     Label='Desktop + folder icons'; Test={ $true } },
  @{ Key='extras';    Label='lazygit';     Test={ [bool](Get-Command lazygit -ErrorAction SilentlyContinue) } },
  @{ Key='opencode';  Label='OpenCode';    Test={ [bool](Get-Command opencode -ErrorAction SilentlyContinue) } },
  @{ Key='btop';      Label='btop';        Test={ [bool](Get-Command btop -ErrorAction SilentlyContinue) } },
  @{ Key='cli';       Label='CLI (bat/delta/fzf/eza)'; Test={ [bool](Get-Command bat -ErrorAction SilentlyContinue) } },
  @{ Key='nvim';      Label='Neovim';      Test={ Test-Path "$env:LOCALAPPDATA\nvim\lua\plugins" } },
  @{ Key='jetbrains'; Label='JetBrains IDEs'; Test={ Test-Path "$env:APPDATA\JetBrains" } },
  @{ Key='rainmeter'; Label='Rainmeter';   Test={ Test-Path "C:\Program Files\Rainmeter\Rainmeter.exe" } },
  @{ Key='omarchywm'; Label='Tiling WM + bar'; Test={ Test-Path "$env:USERPROFILE\.glzr\zebar\omarchy" } }
)
foreach ($a in $AppDefs) { try { $a.Found = [bool](& $a.Test) } catch { $a.Found = $false } }

[xml]$xaml = @"
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="Omarchy Theme System for Windows" Width="920" Height="680"
        Background="#1a1b26" Foreground="#c0caf5" WindowStartupLocation="CenterScreen">
  <Grid Margin="16">
    <Grid.RowDefinitions>
      <RowDefinition Height="Auto"/>
      <RowDefinition Height="*"/>
      <RowDefinition Height="Auto"/>
    </Grid.RowDefinitions>
    <StackPanel Grid.Row="0" Orientation="Vertical" Margin="0,0,0,12">
      <TextBlock Text="Omarchy Theme System for Windows" FontSize="22" FontWeight="Bold"/>
      <TextBlock Text="Scroll through the themes, preview the palette, then apply it across the apps you choose." FontSize="12" Foreground="#787c99" TextWrapping="Wrap"/>
    </StackPanel>
    <Grid Grid.Row="1">
      <Grid.RowDefinitions><RowDefinition Height="132"/><RowDefinition Height="*"/></Grid.RowDefinitions>
      <ListBox x:Name="ThemeList" Grid.Row="0" Height="124" Background="#16161e" Foreground="#c0caf5" BorderBrush="#292e42" FontSize="14" ScrollViewer.HorizontalScrollBarVisibility="Auto" ScrollViewer.VerticalScrollBarVisibility="Disabled" HorizontalContentAlignment="Stretch">
        <ListBox.ItemsPanel>
          <ItemsPanelTemplate><StackPanel Orientation="Horizontal"/></ItemsPanelTemplate>
        </ListBox.ItemsPanel>
        <ListBox.ItemTemplate>
          <DataTemplate>
            <Border Background="{Binding CardBg}" CornerRadius="8" Padding="12" Margin="0,0,8,0">
              <StackPanel Width="150"><Image Source="{Binding Preview}" Height="58" Stretch="UniformToFill"/><TextBlock Text="{Binding Label}" Foreground="{Binding CardFg}" Margin="0,8,0,0" FontWeight="SemiBold" TextWrapping="Wrap"/></StackPanel>
            </Border>
          </DataTemplate>
        </ListBox.ItemTemplate>
        <ListBox.ItemContainerStyle>
          <Style TargetType="ListBoxItem">
            <Setter Property="Width" Value="180"/><Setter Property="Padding" Value="0"/>
          </Style>
        </ListBox.ItemContainerStyle>
      </ListBox>
      <ScrollViewer Grid.Row="1" Margin="0,10,0,0" VerticalScrollBarVisibility="Auto">
      <StackPanel Orientation="Vertical">
        <TextBlock x:Name="ThemeTitle" Text="Tokyo Night" FontSize="20" FontWeight="Bold"/>
        <TextBlock x:Name="ThemeSub" Text="" FontSize="11" Foreground="#787c99" Margin="0,0,0,10" TextWrapping="Wrap"/>
        <WrapPanel x:Name="Swatches" Orientation="Horizontal"/>
        <Border x:Name="TermMock" Margin="0,10,0,0" CornerRadius="8" BorderThickness="1" Padding="10" Background="#1a1b26" BorderBrush="#292e42">
          <StackPanel Orientation="Vertical">
            <TextBlock x:Name="TermLine1" FontFamily="Consolas" FontSize="13"/>
            <TextBlock x:Name="TermLine2" FontFamily="Consolas" FontSize="13"/>
          </StackPanel>
        </Border>
        <Grid Margin="0,10,0,0">
          <Grid.ColumnDefinitions><ColumnDefinition Width="110"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
          <Grid.RowDefinitions><RowDefinition/><RowDefinition/><RowDefinition/><RowDefinition/></Grid.RowDefinitions>
          <TextBlock Text="Background" Foreground="#787c99" Grid.Row="0" Grid.Column="0" Margin="0,2"/>
          <TextBlock x:Name="BgVal" Text="" Grid.Row="0" Grid.Column="1" Margin="0,2"/>
          <TextBlock Text="Foreground" Foreground="#787c99" Grid.Row="1" Grid.Column="0" Margin="0,2"/>
          <TextBlock x:Name="FgVal" Text="" Grid.Row="1" Grid.Column="1" Margin="0,2"/>
          <TextBlock Text="Accent" Foreground="#787c99" Grid.Row="2" Grid.Column="0" Margin="0,2"/>
          <TextBlock x:Name="AccentVal" Text="" Grid.Row="2" Grid.Column="1" Margin="0,2"/>
          <TextBlock Text="VS Code" Foreground="#787c99" Grid.Row="3" Grid.Column="0" Margin="0,2"/>
          <TextBlock x:Name="VsVal" Text="" Grid.Row="3" Grid.Column="1" Margin="0,2"/>
        </Grid>
        <TextBlock Text="Wallpaper" Foreground="#787c99" Margin="0,10,0,4" FontWeight="Bold"/>
        <ComboBox x:Name="WallBox"/>
        <Image x:Name="WallPreview" Margin="0,8,0,0" MaxHeight="180" Stretch="Uniform"/>
        <TextBlock Text="Integrations" Foreground="#787c99" Margin="0,10,0,4" FontWeight="Bold"/>
        <ScrollViewer Height="92" VerticalScrollBarVisibility="Auto" Background="#16161e" Padding="8">
          <WrapPanel x:Name="AppPanel" Orientation="Horizontal"/>
        </ScrollViewer>
        <TextBlock x:Name="Status" Text="Select a theme, tick apps, Apply." Foreground="#7aa2f7" Margin="0,10,0,0" TextWrapping="Wrap"/>
        <TextBox x:Name="LogBox" Height="110" Margin="0,8,0,0" FontFamily="Consolas" FontSize="11" Background="#16161e" Foreground="#787c99" BorderBrush="#292e42" IsReadOnly="True" VerticalScrollBarVisibility="Auto" TextWrapping="Wrap"/>
      </StackPanel>
      </ScrollViewer>
    </Grid>
    <DockPanel Grid.Row="2" Margin="0,14,0,0">
    <StackPanel DockPanel.Dock="Left" Orientation="Horizontal">
      <TextBox x:Name="ThemeUrl" Width="260" Height="32" VerticalContentAlignment="Center" Background="#16161e" Foreground="#c0caf5" BorderBrush="#292e42" ToolTip="GitHub URL of an Omarchy theme"/>
      <Button x:Name="BtnInstall" Content="Install theme" Width="100" Height="32" Margin="8,0,0,0" Background="#16161e" Foreground="#c0caf5" BorderBrush="#292e42"/>
    </StackPanel>
    <StackPanel Orientation="Horizontal" HorizontalAlignment="Right">
      <Button x:Name="BtnApply" Content="Apply" Width="80" Height="32" Margin="0,0,8,0" Background="#7aa2f7" Foreground="#1a1b26" FontWeight="Bold"/>
      <Button x:Name="BtnRestart" Content="Apply + Restart apps" Width="150" Height="32" Margin="0,0,8,0" Background="#bb9af7" Foreground="#1a1b26" FontWeight="Bold"/>
      <Button x:Name="BtnUpdate" Content="Update" Width="80" Height="32" Margin="0,0,8,0" Background="#9ece6a" Foreground="#1a1b26" FontWeight="Bold"/>
      <Button x:Name="BtnClose" Content="Close" Width="80" Height="32" Background="#16161e" Foreground="#c0caf5" BorderBrush="#292e42"/>
    </StackPanel>
    </DockPanel>
  </Grid>
</Window>
"@

$reader = New-Object System.Xml.XmlNodeReader $xaml
$win = [Windows.Markup.XamlReader]::Load($reader)

$ThemeList = $win.FindName("ThemeList")
$ThemeTitle = $win.FindName("ThemeTitle")
$ThemeSub = $win.FindName("ThemeSub")
$Swatches = $win.FindName("Swatches")
$TermMock = $win.FindName("TermMock")
$TermLine1 = $win.FindName("TermLine1")
$TermLine2 = $win.FindName("TermLine2")
$BgVal = $win.FindName("BgVal")
$FgVal = $win.FindName("FgVal")
$AccentVal = $win.FindName("AccentVal")
$VsVal = $win.FindName("VsVal")
$WallBox = $win.FindName("WallBox")
$WallPreview = $win.FindName("WallPreview")
$AppPanel = $win.FindName("AppPanel")
$Status = $win.FindName("Status")
$LogBox = $win.FindName("LogBox")
$BtnApply = $win.FindName("BtnApply")
$BtnRestart = $win.FindName("BtnRestart")
$BtnUpdate = $win.FindName("BtnUpdate")
$BtnClose = $win.FindName("BtnClose")
$ThemeUrl = $win.FindName("ThemeUrl")
$BtnInstall = $win.FindName("BtnInstall")

$Shown = @()
$NormalLabel = "<< Normal (pre-Omarchy look)"
function Refresh-List {
  $ThemeList.Items.Clear()
  $script:Shown = @()
  [void]$ThemeList.Items.Add([pscustomobject]@{ Label=$NormalLabel; Preview=$null; CardBg='#20212e'; CardFg='#c0caf5' })
  $script:Shown += $null
  foreach ($t in $Themes) {
    # Omarchy's preview.png, else the theme's first background
    $preview = Join-Path $ThemesDir "$($t.name)\preview.png"
    if (-not (Test-Path $preview)) { $preview = Join-Path $ThemesDir "$($t.name)\backgrounds\omarchy.png" }
    if (-not (Test-Path $preview)) { $preview = (Get-ChildItem (Join-Path $ThemesDir "$($t.name)\backgrounds") -File -ErrorAction SilentlyContinue | Sort-Object Name | Select-Object -First 1 -ExpandProperty FullName) }
    [void]$ThemeList.Items.Add([pscustomobject]@{ Label=$t.displayName; Preview=$preview; CardBg=$t.background; CardFg=$t.foregroundBright })
    $script:Shown += $t
  }
  if ($ThemeList.Items.Count -gt 0) { $ThemeList.SelectedIndex = 1 }
}

function Get-Wallpapers($t) {
  $files = @()
  if ($t) {
    $td = Join-Path $ThemesDir "$($t.name)\backgrounds"
    if (Test-Path $td) { $files += Get-ChildItem $td -File | Sort-Object Name | ForEach-Object { $_.FullName } }
  }
  $pic = Join-Path ([Environment]::GetFolderPath('MyPictures')) "Wallpapers"
  if (Test-Path $pic) {
    $files += Get-ChildItem $pic -File | Where-Object { $_.Extension -match '(?i)\.(png|jpe?g|bmp)' } | Sort-Object Name | ForEach-Object { $_.FullName }
  }
  return $files | Select-Object -Unique
}

function Show-WallPreview($path) {
  try {
    if ($path -and (Test-Path $path)) {
      $bmp = New-Object Windows.Media.Imaging.BitmapImage
      $bmp.BeginInit()
      $bmp.UriSource = (New-Object System.Uri $path)
      $bmp.DecodePixelWidth = 400
      $bmp.CacheOption = [Windows.Media.Imaging.BitmapCacheOption]::OnLoad
      $bmp.EndInit()
      $WallPreview.Source = $bmp
    } else { $WallPreview.Source = $null }
  } catch { $WallPreview.Source = $null }
}

$script:WallPaths = @()

$CheckBoxes = @{}
foreach ($a in $AppDefs) {
  $cb = New-Object Windows.Controls.CheckBox
  $mark = if ($a.Found) { "[found]" } else { "[missing]" }
  $cb.Content = "$($a.Label) $mark"
  $cb.Margin = "0,0,8,6"
  $cb.Padding = "8,5"
  $cb.Width = 185
  $cb.Background = (New-Object Windows.Media.BrushConverter).ConvertFromString("#20212e")
  $cb.Foreground = (New-Object Windows.Media.BrushConverter).ConvertFromString("#c0caf5")
  $cb.IsChecked = $a.Found
  $cb.Tag = $a.Key
  [void]$AppPanel.Children.Add($cb)
  $CheckBoxes[$a.Key] = $cb
}

function Brush($hex) { try { return (New-Object Windows.Media.BrushConverter).ConvertFromString($hex) } catch { return $null } }

function Show-Theme($t) {
  $WallBox.Items.Clear()
  $script:WallPaths = @()
  [void]$WallBox.Items.Add("Keep my wallpaper")
  $script:WallPaths += $null
  if (-not $t) {
    $ThemeTitle.Text = "Normal - restore originals"
    $ThemeSub.Text = "Puts the ticked apps back to how they were before Omarchy (your original wallpaper included). No theme to preview."
    $BgVal.Text = "(original)"; $FgVal.Text = "(original)"; $AccentVal.Text = "(original)"; $VsVal.Text = "(original)"
    $Swatches.Children.Clear()
    $TermMock.Background = (Brush "#1a1b26")
    $TermLine1.Inlines.Clear(); $TermLine2.Inlines.Clear()
    $r = New-Object Windows.Documents.Run("Applies -Restore to the ticked apps.")
    $r.Foreground = Brush "#c0caf5"; $TermLine1.Inlines.Add($r)
    $WallBox.SelectedIndex = 0
    Show-WallPreview $null
    return
  }
  $ThemeTitle.Text = $t.displayName
  $ThemeSub.Text = "$($t.name)  |  $($t.source)"
  $BgVal.Text = $t.background
  $FgVal.Text = "$($t.foreground) / $($t.foregroundBright)"
  $AccentVal.Text = $t.accent
  if ($t.vscode.colorTheme) { $VsVal.Text = $t.vscode.colorTheme } else { $VsVal.Text = "(keeps current + chrome match)" }
  $Swatches.Children.Clear()
  $cols = @($t.background, $t.black, $t.red, $t.green, $t.yellow, $t.blue, $t.magenta, $t.cyan, $t.white, $t.brightBlack, $t.brightRed, $t.brightGreen, $t.brightYellow, $t.brightBlue, $t.brightMagenta, $t.brightCyan, $t.accent, $t.foregroundBright)
  foreach ($c in $cols) {
    if (-not $c) { continue }
    $b = New-Object Windows.Controls.Border
    $b.Width = 40; $b.Height = 28; $b.Margin = "0,0,6,6"
    $b.CornerRadius = "6"
    $b.BorderBrush = (Brush "#292e42"); $b.BorderThickness = "1"
    $bg = Brush $c; if ($bg) { $b.Background = $bg }
    $b.ToolTip = $c
    [void]$Swatches.Children.Add($b)
  }
  # terminal mock: prompt + git line
  $TermMock.Background = Brush $t.background
  $TermMock.BorderBrush = Brush $t.extra.border
  $TermLine1.Inlines.Clear()
  $r = New-Object Windows.Documents.Run("~ ")
  $r.Foreground = Brush $t.white; $TermLine1.Inlines.Add($r)
  $r = New-Object Windows.Documents.Run("omarchy ")
  $r.Foreground = Brush $t.accent; $r.FontWeight = "Bold"; $TermLine1.Inlines.Add($r)
  $r = New-Object Windows.Documents.Run("on ")
  $r.Foreground = Brush $t.white; $TermLine1.Inlines.Add($r)
  $r = New-Object Windows.Documents.Run("main")
  $r.Foreground = Brush $t.brightMagenta; $TermLine1.Inlines.Add($r)
  $TermLine2.Inlines.Clear()
  # char code, not the literal: PS 5.1 reads this BOM-less file as ANSI
  $r = New-Object Windows.Documents.Run("$([char]0x276F) nw --theme $($t.name)")
  $r.Foreground = Brush $t.green; $TermLine2.Inlines.Add($r)
  # self-theme the picker chrome to the selection
  try {
    $win.Background = Brush $t.background
    $win.Foreground = Brush $t.foregroundBright
    foreach ($cb in $AppPanel.Children) { $cb.Foreground = $win.Foreground; $cb.Background = Brush $t.backgroundDark }
    $ThemeList.Background = Brush $t.backgroundDark
    $ThemeList.Foreground = Brush $t.foregroundBright
    $LogBox.Background = Brush $t.backgroundDark
    $BtnApply.Background = Brush $t.accent
    $BtnApply.Foreground = Brush $t.background
    $Status.Foreground = Brush $t.accent
  } catch {}
  # wallpapers for this theme: theme art first, then the user's own pictures
  foreach ($p in Get-Wallpapers $t) {
    $label = Split-Path $p -Leaf
    if ($p -like "$ThemesDir\*") { $label = "[Omarchy] $label" }
    [void]$WallBox.Items.Add($label)
    $script:WallPaths += $p
  }
  # themes without Omarchy art default to keeping the current wallpaper
  if ($script:WallPaths.Count -gt 1 -and $script:WallPaths[1] -like "$Root\*") { $WallBox.SelectedIndex = 1 } else { $WallBox.SelectedIndex = 0 }
  Show-WallPreview $script:WallPaths[$WallBox.SelectedIndex]
}

function Get-SelectedTheme {
  $i = $ThemeList.SelectedIndex
  if ($i -lt 0 -or $i -ge $Shown.Count) { return $Shown | Where-Object { $_.name -eq "tokyo-night" } | Select-Object -First 1 }
  return $Shown[$i]
}

function Selected-Apps {
  $keys = @()
  foreach ($k in $CheckBoxes.Keys) { if ($CheckBoxes[$k].IsChecked) { $keys += $k } }
  return $keys
}

function Show-LogTail {
  try {
    $latest = Get-ChildItem (Join-Path $LogDir "*.log") -ErrorAction Stop | Sort-Object LastWriteTime -Descending | Select-Object -First 1
    if ($latest) { $LogBox.Text = (Get-Content $latest.FullName -Tail 30) -join "`r`n"; $LogBox.ScrollToEnd() }
  } catch {}
}

# The applier runs as its own hidden process and a timer follows its log,
# so the window stays responsive instead of freezing until it finishes.
$Proc = $null
$Timer = New-Object Windows.Threading.DispatcherTimer
$Timer.Interval = [TimeSpan]::FromMilliseconds(600)
$Timer.Add_Tick({
  Show-LogTail
  if ($script:Proc.HasExited) { $Timer.Stop(); $Status.Text = $script:DoneText }
})

function Start-Applier($argList, $busyText, $doneText) {
  if ($script:Proc -and -not $script:Proc.HasExited) { $Status.Text = "Still working on the last one, one moment..."; return }
  $keys = Selected-Apps
  if ($keys.Count -eq 0) { $Status.Text = "Tick at least one app first."; return }
  $Status.Text = $busyText
  $script:DoneText = $doneText
  try {
    $script:Proc = Start-Process powershell -WindowStyle Hidden -PassThru -ArgumentList (@('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$ApplyScript`"", '-Apps', ($keys -join ',')) + $argList)
    $Timer.Start()
  } catch { $Status.Text = "Failed to start: $_" }
}

function Selected-WallpaperArg {
  $i = $WallBox.SelectedIndex
  if ($i -le 0) { return @('-Wallpaper', 'keep') }
  $p = $script:WallPaths[$i]
  # quoted: Start-Process joins arguments with spaces, so a path with spaces would split
  if ($p -and (Test-Path $p)) { return @('-Wallpaper', "`"$p`"") }
  return @()
}

function Apply-Theme($t, [switch]$Restart) {
  if (-not $t) {
    $a = @('-Restore'); if ($Restart) { $a += '-RestartApps' }
    Start-Applier $a "Restoring the ticked apps to how they were before Omarchy..." "Originals restored for the ticked apps. Reopen Flow Launcher and Obsidian to see them."
    return
  }
  $a = @('-Theme', $t.name) + (Selected-WallpaperArg)
  if ($Restart) { $a += '-RestartApps' }
  Start-Applier $a "Applying $($t.displayName)..." "$($t.displayName) applied. Terminal: open a new tab. Browsers: reopen after closing."
}

$ThemeList.Add_SelectionChanged({ Show-Theme (Get-SelectedTheme) })
$WallBox.Add_SelectionChanged({ Show-WallPreview $script:WallPaths[$WallBox.SelectedIndex] })
$BtnApply.Add_Click({ Apply-Theme (Get-SelectedTheme) })
$BtnRestart.Add_Click({ Apply-Theme (Get-SelectedTheme) -Restart })
$BtnUpdate.Add_Click({
  $Status.Text = "Updating the picker..."
  try {
    Start-Process powershell -WindowStyle Hidden -ArgumentList @('-NoProfile','-ExecutionPolicy','Bypass','-File',"$Root\scripts\Update-OmarchyThemePicker.ps1",'-Restart')
    $win.Close()
  } catch { $Status.Text = "Update failed: $_" }
})
$BtnInstall.Add_Click({
  $url = $ThemeUrl.Text.Trim()
  if (-not $url) { $Status.Text = "Paste the GitHub URL of an Omarchy theme first."; return }
  $Status.Text = "Installing theme from $url..."
  $out = & powershell -NoProfile -ExecutionPolicy Bypass -File "$Root\scripts\Install-OmarchyTheme.ps1" -Url $url 2>&1 | Out-String
  $LogBox.Text = $out
  if ($LASTEXITCODE -ne 0) { $Status.Text = "Install failed, see the log below."; return }
  $script:Themes = @(Get-OmarchyThemes $Root)
  Refresh-List
  $ThemeUrl.Text = ""
  $Status.Text = "Theme installed. It's in the list now."
})
$BtnClose.Add_Click({ $win.Close() })

Refresh-List
$idx = 0
for ($i = 0; $i -lt $Shown.Count; $i++) { if ($Shown[$i].name -eq "tokyo-night") { $idx = $i } }
$ThemeList.SelectedIndex = $idx
# a hotkey launch can open behind the active window, so bring it to the front once drawn
$win.Add_ContentRendered({ $win.Topmost = $true; $win.Activate(); $win.Topmost = $false })
[void]$win.ShowDialog()
