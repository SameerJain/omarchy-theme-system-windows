# Omarchy Theme System for Windows - graphical theme picker v2 (WPF, no dependencies)
# Features: live self-theming, type-to-search, keyboard control, remembered choices,
# per-app toggles with install detection, theme install from URL,
# terminal/editor/browser preview, apply log.
param([switch]$SmokeTest)
Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase, System.Windows.Forms
# PS 5.1 reads files without a byte-order mark as ANSI, which garbles names like Rosé Pine
$PSDefaultParameterValues['Get-Content:Encoding'] = 'UTF8'

# one picker at a time: a second launch brings the open one to the front
$PickerMutex = New-Object Threading.Mutex($false, 'OmarchyThemeSystemPicker')
if (-not $PickerMutex.WaitOne(0)) { [void](New-Object -ComObject WScript.Shell).AppActivate('Omarchy Theme System for Windows'); exit }

$Root = Split-Path -Parent (Split-Path -Parent $PSCommandPath)
if (-not $Root -or $Root -eq "") { throw "Could not resolve the Omarchy project folder from the picker path." }
$ThemesDir = Join-Path $Root "themes"
$ApplyScript = Join-Path $Root "scripts\Set-OmarchyTheme.ps1"
$LogDir = Join-Path $Root "logs"
$BaselinePath = Join-Path $Root "factory\baseline.json"
# last theme and ticked apps, kept per user outside the install folder
$PrefsPath = Join-Path $env:LOCALAPPDATA "OmarchyThemeSystem\picker.json"
$Prefs = $null
try { $Prefs = Get-Content $PrefsPath -Raw -ErrorAction Stop | ConvertFrom-Json } catch {}

. (Join-Path $Root "scripts\Theme.ps1")
. (Join-Path $Root "scripts\Colors.ps1")
$Themes = @(Get-OmarchyThemes $Root)

# integrations\apps.json lists every app in apply order; detect is a PowerShell expression
# the parentheses matter: PS 5.1 pipes a parsed JSON array as one object, which made one checkbox for all apps
$AppDefs = @((Get-Content (Join-Path $Root "integrations\apps.json") -Raw | ConvertFrom-Json) | ForEach-Object {
  @{ Key = $_.key; Label = $_.label; Note = $_.note; Test = [scriptblock]::Create($_.detect) }
})
foreach ($a in $AppDefs) { try { $a.Found = [bool](& $a.Test) } catch { $a.Found = $false } }

[xml]$xaml = @"
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="Omarchy Theme System for Windows" Width="920" Height="760"
        Background="#1a1b26" Foreground="#c0caf5" WindowStartupLocation="CenterScreen">
  <Window.Resources><SolidColorBrush x:Key="Accent" Color="#7aa2f7"/></Window.Resources>
  <Grid Margin="16">
    <Grid.RowDefinitions>
      <RowDefinition Height="Auto"/>
      <RowDefinition Height="*"/>
      <RowDefinition Height="Auto"/>
    </Grid.RowDefinitions>
    <StackPanel Grid.Row="0" Orientation="Vertical" Margin="0,0,0,12">
      <TextBlock Text="Omarchy Theme System for Windows" FontSize="22" FontWeight="Bold"/>
      <TextBlock Text="Type to search, arrows to browse, Enter to apply, Esc to close." FontSize="12" Foreground="#787c99" TextWrapping="Wrap"/>
      <TextBox x:Name="Search" Margin="0,8,0,0" Height="30" FontSize="14" VerticalContentAlignment="Center" Background="#16161e" Foreground="#c0caf5" BorderBrush="#292e42"/>
    </StackPanel>
    <Grid Grid.Row="1">
      <Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="150"/><RowDefinition Height="Auto"/><RowDefinition Height="150"/><RowDefinition Height="*"/></Grid.RowDefinitions>
      <TextBlock Grid.Row="0" Text="Omarchy" FontSize="13" FontWeight="Bold" Foreground="#787c99" Margin="0,0,0,4"/>
      <ListBox x:Name="ThemeList" Grid.Row="1" Height="148" VirtualizingPanel.IsVirtualizing="True" VirtualizingPanel.ScrollUnit="Pixel" Background="#16161e" Foreground="#c0caf5" BorderBrush="#292e42" FontSize="14" ScrollViewer.HorizontalScrollBarVisibility="Auto" ScrollViewer.VerticalScrollBarVisibility="Disabled" HorizontalContentAlignment="Stretch">
        <ListBox.ItemsPanel>
          <ItemsPanelTemplate><VirtualizingStackPanel Orientation="Horizontal"/></ItemsPanelTemplate>
        </ListBox.ItemsPanel>
        <ListBox.ItemTemplate>
          <DataTemplate>
            <Border Background="{Binding CardBg}" CornerRadius="8" Padding="12">
              <StackPanel Width="150"><Image Source="{Binding Preview}" Height="58" Stretch="UniformToFill"/><TextBlock Text="{Binding Label}" Foreground="{Binding CardFg}" Margin="0,8,0,0" FontWeight="SemiBold" TextWrapping="Wrap"/></StackPanel>
            </Border>
          </DataTemplate>
        </ListBox.ItemTemplate>
        <ListBox.ItemContainerStyle>
          <Style TargetType="ListBoxItem">
            <Setter Property="Width" Value="180"/><Setter Property="Padding" Value="0"/>
            <Setter Property="Template"><Setter.Value>
              <ControlTemplate TargetType="ListBoxItem">
                <Border x:Name="Ring" BorderThickness="2" BorderBrush="Transparent" CornerRadius="10" Margin="0,0,6,0"><ContentPresenter/></Border>
                <ControlTemplate.Triggers>
                  <Trigger Property="IsSelected" Value="True"><Setter TargetName="Ring" Property="BorderBrush" Value="{DynamicResource Accent}"/></Trigger>
                </ControlTemplate.Triggers>
              </ControlTemplate>
            </Setter.Value></Setter>
          </Style>
        </ListBox.ItemContainerStyle>
      </ListBox>
      <TextBlock Grid.Row="2" Text="Non-Omarchy" FontSize="13" FontWeight="Bold" Foreground="#787c99" Margin="0,10,0,4"/>
      <ListBox x:Name="NonThemeList" Grid.Row="3" Height="148" VirtualizingPanel.IsVirtualizing="True" VirtualizingPanel.ScrollUnit="Pixel" Background="#16161e" Foreground="#c0caf5" BorderBrush="#292e42" FontSize="14" ScrollViewer.HorizontalScrollBarVisibility="Auto" ScrollViewer.VerticalScrollBarVisibility="Disabled" HorizontalContentAlignment="Stretch">
        <ListBox.ItemsPanel>
          <ItemsPanelTemplate><VirtualizingStackPanel Orientation="Horizontal"/></ItemsPanelTemplate>
        </ListBox.ItemsPanel>
        <ListBox.ItemTemplate>
          <DataTemplate>
            <Border Background="{Binding CardBg}" CornerRadius="8" Padding="12">
              <StackPanel Width="150"><Image Source="{Binding Preview}" Height="58" Stretch="UniformToFill"/><TextBlock Text="{Binding Label}" Foreground="{Binding CardFg}" Margin="0,8,0,0" FontWeight="SemiBold" TextWrapping="Wrap"/></StackPanel>
            </Border>
          </DataTemplate>
        </ListBox.ItemTemplate>
        <ListBox.ItemContainerStyle>
          <Style TargetType="ListBoxItem">
            <Setter Property="Width" Value="180"/><Setter Property="Padding" Value="0"/>
            <Setter Property="Template"><Setter.Value>
              <ControlTemplate TargetType="ListBoxItem">
                <Border x:Name="Ring" BorderThickness="2" BorderBrush="Transparent" CornerRadius="10" Margin="0,0,6,0"><ContentPresenter/></Border>
                <ControlTemplate.Triggers>
                  <Trigger Property="IsSelected" Value="True"><Setter TargetName="Ring" Property="BorderBrush" Value="{DynamicResource Accent}"/></Trigger>
                </ControlTemplate.Triggers>
              </ControlTemplate>
            </Setter.Value></Setter>
          </Style>
        </ListBox.ItemContainerStyle>
      </ListBox>
      <ScrollViewer Grid.Row="4" Margin="0,10,0,0" VerticalScrollBarVisibility="Auto">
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
        <ScrollViewer x:Name="AppScroll" Height="92" VerticalScrollBarVisibility="Auto" Padding="8">
          <WrapPanel x:Name="AppPanel" Orientation="Horizontal"/>
        </ScrollViewer>
        <CheckBox x:Name="DailyBox" Content="New random theme every day" Foreground="#c0caf5" Margin="0,8,0,0" ToolTip="Same as Change theme daily in the tray menu. The tray app does the switch, so it also turns on Start with Windows."/>
        <TextBlock x:Name="Status" Text="Select a theme, tick apps, Apply." Foreground="#7aa2f7" Margin="0,10,0,0" TextWrapping="Wrap"/>
        <ProgressBar x:Name="Progress" Height="6" Margin="0,6,0,0" Minimum="0" Maximum="1" Visibility="Collapsed" Foreground="#7aa2f7" Background="#16161e" BorderThickness="0"/>
        <TextBox x:Name="LogBox" Height="110" Margin="0,8,0,0" Visibility="Collapsed" FontFamily="Consolas" FontSize="11" Background="#16161e" Foreground="#787c99" BorderBrush="#292e42" IsReadOnly="True" VerticalScrollBarVisibility="Auto" TextWrapping="Wrap"/>
      </StackPanel>
      </ScrollViewer>
    </Grid>
    <DockPanel Grid.Row="2" Margin="0,14,0,0">
    <StackPanel DockPanel.Dock="Left" Orientation="Horizontal">
      <TextBox x:Name="ThemeUrl" Width="260" Height="32" VerticalContentAlignment="Center" Background="#16161e" Foreground="#c0caf5" BorderBrush="#292e42" ToolTip="GitHub URL of an Omarchy theme"/>
      <Button x:Name="BtnInstall" Content="Install theme" Width="100" Height="32" Margin="8,0,0,0" Background="#16161e" Foreground="#c0caf5" BorderBrush="#292e42"/>
    </StackPanel>
    <StackPanel Orientation="Horizontal" HorizontalAlignment="Right">
      <Button x:Name="BtnRandom" Content="Random" Width="80" Height="32" Margin="0,0,8,0" Background="#16161e" Foreground="#c0caf5" BorderBrush="#292e42"/>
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
$NonThemeList = $win.FindName("NonThemeList")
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
$BtnRandom = $win.FindName("BtnRandom")
$Progress = $win.FindName("Progress")

# The XAML is drawn in Tokyo Night. Remember which role each of those colors plays,
# so every theme repaints the whole window, not just a few named parts.
$Roles = @{ '#FF1A1B26' = 'bg'; '#FF16161E' = 'dark'; '#FF20212E' = 'dark'; '#FFC0CAF5' = 'fg'; '#FF787C99' = 'muted'
  '#FF292E42' = 'border'; '#FF7AA2F7' = 'accent'; '#FFBB9AF7' = 'magenta'; '#FF9ECE6A' = 'green' }
$Painted = New-Object Collections.ArrayList
function Find-Painted($el) {
  foreach ($prop in 'Background', 'Foreground', 'BorderBrush') {
    $p = $el.PSObject.Properties[$prop]
    if ($p -and $p.Value -is [Windows.Media.SolidColorBrush]) { $r = $Roles[$p.Value.Color.ToString()]; if ($r) { [void]$Painted.Add(@($el, $prop, $r)) } }
  }
  foreach ($c in [Windows.LogicalTreeHelper]::GetChildren($el)) { if ($c -is [Windows.DependencyObject]) { Find-Painted $c } }
}
Find-Painted $win
$Search = $win.FindName("Search")
$ThemeUrl = $win.FindName("ThemeUrl")
$BtnInstall = $win.FindName("BtnInstall")

$Shown = @()
$script:ShownNon = @()
# whichever strip was last selected; Apply/Random follow this, not a fixed list
$script:ActiveTheme = $null
$script:HasActive = $false
$NormalLabel = "<< Normal (pre-Omarchy look)"
# cards show a 300px decode, not the full wallpaper. Decodes run a few at a time on the
# UI thread after the window is up, so the window opens instantly instead of waiting
# for every theme's full wallpaper to decode first.
$ThumbCache = @{}
$script:ThumbQueue = @()
function Get-Thumb($path) {
  if (-not $path -or -not (Test-Path $path)) { return $null }
  if (-not $ThumbCache[$path]) {
    try {
      $bmp = New-Object Windows.Media.Imaging.BitmapImage
      $bmp.BeginInit(); $bmp.UriSource = (New-Object System.Uri $path); $bmp.DecodePixelWidth = 300
      $bmp.CacheOption = [Windows.Media.Imaging.BitmapCacheOption]::OnLoad; $bmp.EndInit(); $bmp.Freeze()
      $ThumbCache[$path] = $bmp
    } catch { return $null }
  }
  return $ThumbCache[$path]
}
function Get-PreviewPath($t) {
  $preview = Join-Path $ThemesDir "$($t.name)\preview.png"
  if (-not (Test-Path $preview)) { $preview = Join-Path $ThemesDir "$($t.name)\backgrounds\omarchy.png" }
  if (-not (Test-Path $preview)) { $preview = (Get-ChildItem (Join-Path $ThemesDir "$($t.name)\backgrounds") -File -ErrorAction SilentlyContinue | Sort-Object Name | Select-Object -First 1 -ExpandProperty FullName) }
  return $preview
}
$ThumbTimer = New-Object Windows.Threading.DispatcherTimer
$ThumbTimer.Interval = [TimeSpan]::FromMilliseconds(40)
$ThumbTimer.Add_Tick({
  for ($i = 0; $i -lt 2 -and $script:ThumbQueue.Count -gt 0; $i++) {
    $job = $script:ThumbQueue[0]
    $script:ThumbQueue = @($script:ThumbQueue | Select-Object -Skip 1)
    $img = Get-Thumb $job.path
    # Refresh-List clears the queue, so only a job whose index no longer fits is stale
    if ($job.index -ge $job.list.Items.Count) { continue }
    $old = $job.list.Items[$job.index]
    $job.list.Items[$job.index] = [pscustomobject]@{ Label=$old.Label; Preview=$img; CardBg=$old.CardBg; CardFg=$old.CardFg }
  }
  if ($script:ThumbQueue.Count -eq 0) { $ThumbTimer.Stop() }
})

function Refresh-List {
  $ThemeList.Items.Clear(); $NonThemeList.Items.Clear()
  $script:Shown = @(); $script:ShownNon = @()
  $script:ThumbQueue = @()
  $q = $Search.Text.Trim()
  if (-not $q) {
    $label = if (Test-Path $BaselinePath) { $NormalLabel } else { "Normal (apply a theme first to record it)" }
    [void]$ThemeList.Items.Add([pscustomobject]@{ Label=$label; Preview=$null; CardBg='#20212e'; CardFg='#c0caf5' })
    $script:Shown += $null
  }
  foreach ($t in $Themes) {
    if ($q -and "$($t.displayName) $($t.name)" -notlike "*$q*") { continue }
    $list = if ($t.section -eq 'non-omarchy') { $NonThemeList } else { $ThemeList }
    [void]$list.Items.Add([pscustomobject]@{ Label=$t.displayName; Preview=$null; CardBg=$t.background; CardFg=$t.foregroundBright })
    $script:ThumbQueue += @{ list=$list; index=$list.Items.Count - 1; path=(Get-PreviewPath $t) }
    if ($t.section -eq 'non-omarchy') { $script:ShownNon += $t } else { $script:Shown += $t }
  }
  if ($q) {
    if ($ThemeList.Items.Count) { $ThemeList.SelectedIndex = 0 }
    elseif ($NonThemeList.Items.Count) { $NonThemeList.SelectedIndex = 0 }
  } elseif ($ThemeList.Items.Count -gt 1) { $ThemeList.SelectedIndex = 1 }
  elseif ($NonThemeList.Items.Count) { $NonThemeList.SelectedIndex = 0 }
  if ($script:ThumbQueue.Count) { $ThumbTimer.Start() }
}

function Get-Wallpapers($t) {
  $files = @()
  if ($t) {
    $td = Join-Path $ThemesDir "$($t.name)\backgrounds"
    if (Test-Path $td) { $files += Get-ChildItem $td -File | Sort-Object Name | ForEach-Object { $_.FullName } }
  }
  $pic = Join-Path ([Environment]::GetFolderPath('MyPictures')) "Wallpapers"
  if (Test-Path $pic) {
    $files += Get-ChildItem $pic -File | Where-Object { $_.Extension -match '(?i)\.(png|jpe?g|bmp|webp)' } | Sort-Object Name | ForEach-Object { $_.FullName }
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
  $cb.IsChecked = if ($Prefs.apps) { $Prefs.apps -contains $a.Key } else { $a.Found }
  $cb.Tag = $a.Key
  if ($a.Note) { $cb.ToolTip = $a.Note }
  [void]$AppPanel.Children.Add($cb)
  $CheckBoxes[$a.Key] = $cb
}

function Brush($hex) { try { return (New-Object Windows.Media.BrushConverter).ConvertFromString($hex) } catch { return $null } }

# text color that stays readable on $on: the wanted color, else the theme's foreground or background
function Readable($t, $want, $on) {
  foreach ($c in $want, $t.foregroundBright, $t.background) { if ($c -and (Get-Contrast $c $on) -ge 3) { return $c } }
  return $want
}
function Hex($brush) { '#' + $brush.Color.ToString().Substring(3) }
# self-theme the whole picker to the selection: backgrounds first, then text that reads on them
function Paint-Window($t) {
  $dark = $t.backgroundDark
  $role = @{ bg = $t.background; dark = $dark; border = $t.extra.border; magenta = $t.magenta; green = $t.green
    accent = (Readable $t $t.accent $t.background); muted = (Readable $t (Get-Muted $t) $dark); fg = (Readable $t $t.foregroundBright $dark) }
  try {
    foreach ($x in $Painted) { if ($x[1] -ne 'Foreground') { $x[0].($x[1]) = Brush $role[$x[2]] } }
    foreach ($x in $Painted) {
      if ($x[1] -ne 'Foreground') { continue }
      $on = if ($x[0] -is [Windows.Controls.Control] -and $x[0].Background -is [Windows.Media.SolidColorBrush]) { Hex $x[0].Background } else { $t.background }
      $x[0].Foreground = Brush (Readable $t $role[$x[2]] $on)
    }
    foreach ($cb in $AppPanel.Children) { $cb.Foreground = Brush $role.fg; $cb.Background = Brush $dark }
    $win.Resources['Accent'] = Brush $role.accent
  } catch {}
}

function Show-Theme($t) {
  $script:ActiveTheme = $t; $script:HasActive = $true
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
  if ($t.section -eq 'non-omarchy') { $ThemeSub.Text = "$($t.name)  |  Non-Omarchy  |  $($t.source)" }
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
  $r.Foreground = Brush (Readable $t $t.accent $t.background); $r.FontWeight = "Bold"; $TermLine1.Inlines.Add($r)
  $r = New-Object Windows.Documents.Run("on ")
  $r.Foreground = Brush $t.white; $TermLine1.Inlines.Add($r)
  $r = New-Object Windows.Documents.Run("main")
  $r.Foreground = Brush $t.brightMagenta; $TermLine1.Inlines.Add($r)
  $TermLine2.Inlines.Clear()
  # char code, not the literal: PS 5.1 reads this BOM-less file as ANSI
  $r = New-Object Windows.Documents.Run("$([char]0x276F) nw --theme $($t.name)")
  $r.Foreground = Brush $t.green; $TermLine2.Inlines.Add($r)
  Paint-Window $t
  # wallpapers for this theme: theme art first, then the user's own pictures
  foreach ($p in Get-Wallpapers $t) {
    $label = Split-Path $p -Leaf
    if ($p -like "$ThemesDir\*") { $label = "[" + $(if ($t.section -eq 'non-omarchy') { 'Non-Omarchy' } else { 'Omarchy' }) + "] $label" }
    [void]$WallBox.Items.Add($label)
    $script:WallPaths += $p
  }
  if ([Windows.Forms.Screen]::AllScreens.Count -gt 1 -and $script:WallPaths.Count -gt 2 -and $script:WallPaths[2] -like "$ThemesDir\*") {
    [void]$WallBox.Items.Add("Automatic (one per display)")
    $script:WallPaths += ''
    $WallBox.SelectedIndex = $script:WallPaths.Count - 1
    Show-WallPreview $script:WallPaths[1]
    return
  }
  if ($script:WallPaths.Count -gt 1 -and $script:WallPaths[1] -like "$Root\*") { $WallBox.SelectedIndex = 1 } else { $WallBox.SelectedIndex = 0 }
  Show-WallPreview $script:WallPaths[$WallBox.SelectedIndex]
}

function Get-SelectedFrom($list, $shown) {
  $i = $list.SelectedIndex
  # a clear during Refresh-List has no selection yet; keep showing the last theme
  if ($i -lt 0 -or $i -ge $shown.Count) { return $script:ActiveTheme }
  return $shown[$i]
}

function Get-SelectedTheme {
  if ($script:HasActive) { return $script:ActiveTheme }
  return $Shown | Where-Object { $_.name -eq "tokyo-night" } | Select-Object -First 1
}

function Selected-Apps {
  $keys = @()
  foreach ($k in $CheckBoxes.Keys) { if ($CheckBoxes[$k].IsChecked) { $keys += $k } }
  return $keys
}

# per-app outcome from the applier's log: lines that say skipped, need a restart, or need admin
function Get-ResultSummary {
  try {
    $latest = Get-ChildItem (Join-Path $LogDir "*.log") -ErrorAction Stop | Sort-Object LastWriteTime -Descending | Select-Object -First 1
    $lines = @(Get-Content $latest.FullName | Where-Object { $_ -match '^  \S' })
    $missing = @($lines | Where-Object { $_ -match 'not found|not installed' }).Count
    $skipped = @($lines | Where-Object { $_ -match 'skipped' -and $_ -notmatch 'not found|not installed' }).Count
    $restart = @($lines | Where-Object { $_ -match 'restart|reopen' }).Count
    $admin = @($lines | Where-Object { $_ -match 'admin' }).Count
    $failed = @(Get-Content $latest.FullName | Where-Object { $_ -match 'WARNING' }).Count
    $parts = @("$($lines.Count - $skipped - $missing) done"); if ($missing) { $parts += "$missing not installed" }; if ($skipped) { $parts += "$skipped skipped" }
    if ($restart) { $parts += "$restart need a restart" }; if ($admin) { $parts += "$admin need admin" }; if ($failed) { $parts += "$failed failed" }
    return " (" + ($parts -join ", ") + ")"
  } catch { return "" }
}

function Show-LogTail {
  try {
    # only this run's log, so the progress bar never reads the last run's steps
    $latest = Get-ChildItem (Join-Path $LogDir "*.log") -ErrorAction Stop | Where-Object { $_.LastWriteTime -ge $script:StartedAt } | Sort-Object LastWriteTime -Descending | Select-Object -First 1
    if ($latest) { $LogBox.Text = (Get-Content $latest.FullName -Tail 30) -join "`r`n"; $LogBox.ScrollToEnd() }
  } catch {}
}

# The applier runs as its own hidden process and a timer follows its log,
# so the window stays responsive instead of freezing until it finishes.
$Proc = $null
$StartedAt = [datetime]::MinValue
$Timer = New-Object Windows.Threading.DispatcherTimer
$Timer.Interval = [TimeSpan]::FromMilliseconds(250)
$Timer.Add_Tick({
  Show-LogTail
  # the applier logs "[step 3/12] Discord" before each app
  $step = [regex]::Matches($LogBox.Text, '\[step (\d+)/(\d+)\] (.+)') | Select-Object -Last 1
  if ($step) {
    $Progress.Maximum = [int]$step.Groups[2].Value
    $Progress.Value = [int]$step.Groups[1].Value - 1
    $Status.Text = "$($script:BusyText) $($step.Groups[3].Value.Trim()) ($($step.Groups[1].Value) of $($step.Groups[2].Value))"
  }
  if ($script:Proc.HasExited) { $Timer.Stop(); $Progress.Value = $Progress.Maximum; $Status.Text = $script:DoneText + (Get-ResultSummary) }
})

function Start-Applier($argList, $busyText, $doneText) {
  if ($script:Proc -and -not $script:Proc.HasExited) { $Status.Text = "Still working on the last one, one moment..."; return }
  $keys = Selected-Apps
  if ($keys.Count -eq 0) { $Status.Text = "Tick at least one app first."; return }
  $Status.Text = $busyText
  $script:BusyText = $busyText
  $script:StartedAt = Get-Date
  $script:DoneText = $doneText
  $Progress.IsIndeterminate = $false; $Progress.Value = 0; $Progress.Visibility = 'Visible'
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
  try {
    New-Item (Split-Path $PrefsPath) -ItemType Directory -Force | Out-Null
    @{ theme = [string]$t.name; apps = @(Selected-Apps) } | ConvertTo-Json | Set-Content $PrefsPath -Encoding UTF8
  } catch {}
  if (-not $t) {
    if (-not (Test-Path $BaselinePath)) { $Status.Text = "Nothing to restore yet: the first apply on this PC records your current look."; return }
    $a = @('-Restore'); if ($Restart) { $a += '-RestartApps' }
    Start-Applier $a "Restoring the ticked apps to how they were before Omarchy..." "Originals restored for the ticked apps. Reopen Flow Launcher and Obsidian to see them."
    return
  }
  $a = @('-Theme', $t.name) + (Selected-WallpaperArg)
  if ($Restart) { $a += '-RestartApps' }
  Start-Applier $a "Applying $($t.displayName)..." "$($t.displayName) applied. Terminal: open a new tab. Zen and Firefox: restart to see it."
}

$ThemeList.Add_SelectionChanged({ Show-Theme (Get-SelectedFrom $ThemeList $script:Shown) })
$NonThemeList.Add_SelectionChanged({ Show-Theme (Get-SelectedFrom $NonThemeList $script:ShownNon) })
$WallBox.Add_SelectionChanged({
  $path = $script:WallPaths[$WallBox.SelectedIndex]
  if ($path -eq '') { $path = $script:WallPaths[1] }
  Show-WallPreview $path
})
$BtnApply.Add_Click({ Apply-Theme (Get-SelectedTheme) })
$BtnRestart.Add_Click({ Apply-Theme (Get-SelectedTheme) -Restart })
# the updater runs hidden and leaves one result line; the picker stays open and says what happened
$UpdateTimer = New-Object Windows.Threading.DispatcherTimer
$UpdateTimer.Interval = [TimeSpan]::FromMilliseconds(500)
$UpdateTimer.Add_Tick({
  if (-not $script:UpdateProc.HasExited) { return }
  $UpdateTimer.Stop(); $BtnUpdate.IsEnabled = $true; $Progress.Visibility = 'Collapsed'; $Progress.IsIndeterminate = $false
  $state, $text = ((Get-Content $script:UpdateResult -Raw -ErrorAction SilentlyContinue) -replace '\s+$', '') -split '\|', 2
  Remove-Item $script:UpdateResult -Force -ErrorAction SilentlyContinue
  switch ($state) {
    'uptodate' { $Status.Text = "You're on the latest version ($text)." }
    'updated' {
      $Status.Text = "Updated to $text. Reopening..."
      Start-Process powershell -WindowStyle Hidden -ArgumentList @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$PSCommandPath`"")
      $PickerMutex.ReleaseMutex(); $win.Close()
    }
    'error' { $Status.Text = $text }
    default { $Status.Text = "The update check stopped unexpectedly. Try again in a moment." }
  }
})
$BtnUpdate.Add_Click({
  $BtnUpdate.IsEnabled = $false
  $Status.Text = "Checking for updates..."
  $Progress.Visibility = 'Visible'; $Progress.IsIndeterminate = $true
  $script:UpdateResult = Join-Path $env:TEMP "omarchy-update-$PID.txt"
  Remove-Item $script:UpdateResult -Force -ErrorAction SilentlyContinue
  try {
    $script:UpdateProc = Start-Process powershell -WindowStyle Hidden -PassThru -ArgumentList @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$Root\scripts\Update-OmarchyThemePicker.ps1`"", '-ResultFile', "`"$script:UpdateResult`"")
    $UpdateTimer.Start()
  } catch { $BtnUpdate.IsEnabled = $true; $Progress.Visibility = 'Collapsed'; $Status.Text = "Couldn't start the updater: $($_.Exception.Message)" }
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
# shares app.json with the tray app, which does the daily switch
$AppPrefs = Join-Path $env:LOCALAPPDATA 'OmarchyThemeSystem\app.json'
$DailyBox = $win.FindName("DailyBox")
$DailyBox.IsChecked = try { [bool](Get-Content $AppPrefs -Raw | ConvertFrom-Json).changeDaily } catch { $false }
$DailyBox.Add_Click({
  $p = try { Get-Content $AppPrefs -Raw | ConvertFrom-Json } catch { $null }
  if (-not $p) { $p = [pscustomobject]@{} }
  $on = [bool]$DailyBox.IsChecked
  $p | Add-Member changeDaily $on -Force
  # today's theme stays; the first switch happens tomorrow
  if ($on) { $p | Add-Member lastDailyDate (Get-Date -Format 'yyyy-MM-dd') -Force }
  New-Item (Split-Path $AppPrefs) -ItemType Directory -Force | Out-Null
  $p | ConvertTo-Json | Set-Content $AppPrefs -Encoding UTF8
  $exe = Join-Path $Root 'dist\OmarchyThemeSystem.exe'
  if ($on -and (Test-Path $exe)) { Set-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run' OmarchyThemeSystem "`"$exe`" --startup" }
  $Status.Text = if ($on) { 'A new random theme every day, starting tomorrow.' } else { 'Daily theme change is off.' }
})
$BtnRandom.Add_Click({
  $pick = @(($Shown + $ShownNon) | Where-Object { $_ -and $_ -ne (Get-SelectedTheme) }) | Get-Random
  if ($pick) {
    if ($pick.section -eq 'non-omarchy') { $NonThemeList.SelectedIndex = [array]::IndexOf($ShownNon, $pick); $NonThemeList.ScrollIntoView($NonThemeList.SelectedItem) }
    else { $ThemeList.SelectedIndex = [array]::IndexOf($Shown, $pick); $ThemeList.ScrollIntoView($ThemeList.SelectedItem) }
    Apply-Theme $pick
  }
})

$Search.Add_TextChanged({ Refresh-List })
# keys work while typing in the search box, like Omarchy's picker
$win.Add_PreviewKeyDown({
  param($sender, $e)
  # only from the search box or a theme strip, so the wallpaper list and app toggles keep their own keys
  if (-not ($Search.IsKeyboardFocused -or $ThemeList.IsKeyboardFocusWithin -or $NonThemeList.IsKeyboardFocusWithin)) { return }
  $list = if ($NonThemeList.IsKeyboardFocusWithin) { $NonThemeList } else { $ThemeList }
  $n = $list.Items.Count
  switch ($e.Key) {
    { $_ -in 'Right', 'Down' } { if ($n) { $list.SelectedIndex = ($list.SelectedIndex + 1) % $n; $list.ScrollIntoView($list.SelectedItem) }; $e.Handled = $true }
    { $_ -in 'Left', 'Up' } { if ($n) { $list.SelectedIndex = ($list.SelectedIndex - 1 + $n) % $n; $list.ScrollIntoView($list.SelectedItem) }; $e.Handled = $true }
    'Return' { if ($ThemeList.SelectedIndex -ge 0 -or $NonThemeList.SelectedIndex -ge 0) { Apply-Theme (Get-SelectedTheme) }; $e.Handled = $true }
    'Escape' { if ($Search.Text) { $Search.Text = '' } else { $win.Close() }; $e.Handled = $true }
  }
})

Refresh-List
$want = if ($Prefs.theme) { $Prefs.theme } else { 'tokyo-night' }
$found = $false
for ($i = 0; $i -lt $Shown.Count; $i++) { if ($Shown[$i] -and $Shown[$i].name -eq $want) { $ThemeList.SelectedIndex = $i; $found = $true } }
if (-not $found) { for ($i = 0; $i -lt $ShownNon.Count; $i++) { if ($ShownNon[$i].name -eq $want) { $NonThemeList.SelectedIndex = $i } } }
if ($SmokeTest) {
  # CI check: the window must open, render the list and close on its own. Any
  # exception above exits non-zero; reaching here with 0 counts means it worked.
  $close = New-Object Windows.Threading.DispatcherTimer
  $close.Interval = [TimeSpan]::FromSeconds(3)
  $close.Add_Tick({ $win.Close() })
  $close.Start()
  [void]$win.ShowDialog()
  $count = $ThemeList.Items.Count + $NonThemeList.Items.Count
  if ($count -eq 0) { throw "Picker smoke test: no themes listed" }
  # PowerShell 5.1 does not reliably report a child's exit code, so the test checks this file.
  [IO.File]::WriteAllText((Join-Path $env:TEMP 'omarchy-picker-smoke.txt'), "passed $count")
  Write-Host "Picker smoke test passed ($count entries, window opened and closed)."
  exit 0
}
# a hotkey launch can open behind the active window, so bring it to the front once drawn
$win.Add_ContentRendered({ $win.Topmost = $true; $win.Activate(); $win.Topmost = $false; [void]$Search.Focus() })
[void]$win.ShowDialog()
