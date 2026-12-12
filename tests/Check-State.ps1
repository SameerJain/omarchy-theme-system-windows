$ErrorActionPreference = 'SilentlyContinue'
$c = Get-ItemProperty HKCU:\Console
"console     00={0:X6} 07={1:X6} 15={2:X6} screen={3}" -f $c.ColorTable00, $c.ColorTable07, $c.ColorTable15, $c.ScreenColors
"shellIcons3 " + (Get-ItemProperty "HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\Shell Icons").'3' + " keyExists=" + (Test-Path "HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\Shell Icons")
"thisPC      " + (Get-ItemProperty "HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\CLSID\{20D04FE0-3AEA-1069-A2D8-08002B30309D}\DefaultIcon").'(default)'
$b = Get-ItemProperty "HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\CLSID\{645FF040-5081-101B-9F08-00AA002F954E}\DefaultIcon"
"bin         default=$($b.'(default)') | empty=$($b.empty) | full=$($b.full)"
"lazygit     " + $(if (Test-Path "$env:APPDATA\lazygit\config.yml") { Get-Content "$env:APPDATA\lazygit\config.yml" -TotalCount 1 } else { "(none)" })
"starship    palette=" + ((& starship print-config palette 2>&1 | Out-String).Trim() -replace '\s+',' ') + " | omarchyTables=" + ([regex]::Matches((Get-Content "$env:USERPROFILE\.config\starship.toml" -Raw), '\[palettes\.omarchy\]').Count)
$wt = Get-Content "$env:LOCALAPPDATA\Packages\Microsoft.WindowsTerminal_8wekyb3d8bbwe\LocalState\settings.json" -Raw | ConvertFrom-Json
"terminal    scheme=$($wt.profiles.defaults.colorScheme) font=$($wt.profiles.defaults.font.face) schemes=$(($wt.schemes | % name) -join '/')"
$vs = Get-Content "$env:APPDATA\Code\User\settings.json" -Raw | ConvertFrom-Json
"vscode      theme=$($vs.'workbench.colorTheme') custom=$([bool]$vs.'workbench.colorCustomizations')"
$cu = Get-Content "$env:APPDATA\Cursor\User\settings.json" -Raw | ConvertFrom-Json
"cursor      theme=$($cu.'workbench.colorTheme') custom=$([bool]$cu.'workbench.colorCustomizations')"
"flow        " + (Get-Content "$env:APPDATA\FlowLauncher\Settings\Settings.json" -Raw | ConvertFrom-Json).Theme
"obsidian    " + (Get-Content "$env:USERPROFILE\Documents\Software\Obsidian Vault\.obsidian\appearance.json" -Raw).Replace("`r`n",' ')
$d = Get-ItemProperty "HKCU:\Control Panel\Desktop"
"wallpaper   $($d.WallPaper) style=$($d.WallpaperStyle)"
$w = Get-ItemProperty HKCU:\SOFTWARE\Microsoft\Windows\DWM; $p = Get-ItemProperty HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Themes\Personalize
"accent      dwm={0:X8} colorization={1:X8} dwmPrev={2} taskbarPrev={3} appsLight={4}" -f $w.AccentColor, $w.ColorizationColor, $w.ColorPrevalence, $p.ColorPrevalence, $p.AppsUseLightTheme
"profiles    omarchyBlocks=" + ((@("$([Environment]::GetFolderPath('MyDocuments'))\PowerShell\Microsoft.PowerShell_profile.ps1","$([Environment]::GetFolderPath('MyDocuments'))\PowerShell\Microsoft.VSCode_profile.ps1","$([Environment]::GetFolderPath('MyDocuments'))\WindowsPowerShell\Microsoft.PowerShell_profile.ps1") | % { ([regex]::Matches((Get-Content $_ -Raw), '# >>> Omarchy')).Count }) -join ',')
$cp = (Get-Content "$env:LOCALAPPDATA\Google\Chrome\User Data\Default\Preferences" -Raw | ConvertFrom-Json).browser.theme
"chrome      color_scheme=$($cp.color_scheme) color_scheme2=$($cp.color_scheme2) running=$([bool](Get-Process chrome -ErrorAction SilentlyContinue))"
"chrometint  chrome=" + (Get-ItemProperty "HKCU:\SOFTWARE\Policies\Google\Chrome" -ErrorAction SilentlyContinue).BrowserThemeColor + " edge=" + (Get-ItemProperty "HKCU:\SOFTWARE\Policies\Microsoft\Edge" -ErrorAction SilentlyContinue).BrowserThemeColor
"powertoys   bytes=" + (Get-Item "$env:LOCALAPPDATA\Microsoft\PowerToys\settings.json" -ErrorAction SilentlyContinue).Length
$ocCli = "$env:USERPROFILE\.config\opencode\cli.json"
"opencode    " + $(if (Test-Path $ocCli) { $th=(Get-Content $ocCli -Raw | ConvertFrom-Json).theme; if ($th) { "$($th.name)/$($th.mode)" } else { "(cli.json, no theme)" } } else { "(no cli.json)" })
"bt         " + $(try { $bx=(Get-Command btop -ErrorAction Stop).Source; $tg=(Get-Item $bx -ErrorAction Stop).Target; if ($tg) { $bx=@($tg)[0] }; $cf=Join-Path (Split-Path $bx -Parent) 'btop.conf'; ((Select-String -Path $cf -Pattern '^color_theme' -ErrorAction Stop | ForEach-Object { $_.Line.Trim() }) -join ';') } catch { "(btop.conf not found)" })
"bat         " + $(if (Test-Path "$env:APPDATA\bat\config") { (Select-String -Path "$env:APPDATA\bat\config" -Pattern '^--theme' | ForEach-Object { $_.Line.Trim() }) -join ';' } else { "(no bat config)" })
"delta       " + $(if (Test-Path "$env:USERPROFILE\.gitconfig") { (Select-String -Path "$env:USERPROFILE\.gitconfig" -Pattern 'syntax-theme' | ForEach-Object { $_.Line.Trim() }) -join ';' } else { "(no gitconfig)" })
"fzf         " + ([string][Environment]::GetEnvironmentVariable('FZF_DEFAULT_OPTS','User')).Substring(0, [Math]::Min(80, ([string][Environment]::GetEnvironmentVariable('FZF_DEFAULT_OPTS','User')).Length))
"eza         " + ([string][Environment]::GetEnvironmentVariable('EZA_COLORS','User')).Substring(0, [Math]::Min(60, ([string][Environment]::GetEnvironmentVariable('EZA_COLORS','User')).Length))
"mintty      " + $(if (Test-Path "$env:USERPROFILE\.minttyrc") { (Select-String -Path "$env:USERPROFILE\.minttyrc" -Pattern '^BackgroundColour' | ForEach-Object { $_.Line.Trim() }) -join ';' } else { "(no .minttyrc)" })
"nvim        " + $([regex]::Match((Get-Content "$env:LOCALAPPDATA\nvim\lua\conf\plugins\theme.lua" -Raw -ErrorAction SilentlyContinue), 'local default\s*=\s*"([^"]+)"').Groups[1].Value)
"jetbrains   " + $((Get-ChildItem "$env:APPDATA\JetBrains" -Directory -ErrorAction SilentlyContinue | ForEach-Object { $_.Name -replace '20\d\d\.\d','' } | Sort-Object | ForEach-Object { $_ + '=' + ([regex]::Match((Get-Content "$env:APPDATA\JetBrains\$_*\options\colors.scheme.xml" -Raw -ErrorAction SilentlyContinue), 'global_color_scheme name="([^"]+)"').Groups[1].Value) }) -join ' ')
"rainmeter   skin=" + (Test-Path "$env:USERPROFILE\Documents\Rainmeter\Skins\Omarchy\Omarchy.ini") + " rainmeter=" + (Test-Path "C:\Program Files\Rainmeter\Rainmeter.exe") + " lively=" + ([bool](Get-Command lively -ErrorAction SilentlyContinue))
$z = "$env:USERPROFILE\.glzr"
"bar         " + ((Select-String "$z\zebar\omarchy\styles.css","$z\zebar\omarchy\popup.css" -Pattern '--accent:' | ForEach-Object { $_.Filename + ' ' + $_.Line.Trim() }) -join ' ') + " borders=" + ((Select-String "$z\glazewm\config.yaml" -Pattern "color: '(#\w+)'" | ForEach-Object { $_.Matches[0].Groups[1].Value }) -join '/')
"baterrors   " + @(& bat --color=never --style=plain $PSCommandPath 2>&1 | Where-Object { "$_" -match '^\[bat error\]' }).Count
