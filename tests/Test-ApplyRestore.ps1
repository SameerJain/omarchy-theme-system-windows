# Applies and restores themes against sample config files in a throwaway folder.
# Checks: a second apply changes nothing, and apply then restore gives back the original files.
param([string]$Theme = 'nord', [string]$Other = 'catppuccin-latte', [string]$Native = "$PSScriptRoot\..\native\target\release\omarchy-theme-system.exe")
$ErrorActionPreference = 'Stop'
$Root = Split-Path -Parent $PSScriptRoot
$Sandbox = Join-Path ([IO.Path]::GetTempPath()) "omarchy-test-$([guid]::NewGuid().ToString('N').Substring(0,8))"
# Obsidian and Vencord rewrite their own JSON layout, so those files compare by content, not bytes
$Reformatted = '\\(FlowLauncher\\Settings\\Settings|appearance|app)\.json$|\\Vencord\\settings\\settings\.json$|\\LocalState\\settings\.json$|\\\.config\\opencode\\cli\.json$|\\\.claude\\settings\.json$|\\Microsoft\\PowerToys\\settings\.json$'
$Apps = 'vscode,cursor,obsidian,firefox,zen,thunderbird,alacritty,wezterm,nvim,discord,terminal,opencode,claude,powertoys,starship,jetbrains,qbittorrent,flow,rainmeter,omarchywm'

$files = [ordered]@{
  'AppData\FlowLauncher\Settings\Settings.json' = '{"Theme":"custom"}'
  'Home\.glzr\zebar\omarchy\styles.css' = ':root { --bg: #123456; }'
  'Home\.glzr\glazewm\config.yaml' = "focused_window:`r`n  border:`r`n    color: '#112233'"
  'AppData\Code\User\settings.json' = "{`n  // my settings`n  `"editor.fontSize`": 14,`n  `"workbench.colorTheme`": `"Monokai`",`n  `"workbench.colorCustomizations`": { `"editor.background`": `"#000000`" },`n}`n"
  'AppData\Cursor\User\settings.json' = "{`n  // cursor`n  `"editor.tabSize`": 2`n}`n"
  'AppData\obsidian\obsidian.json' = '{"vaults":{"v1":{"path":"VAULT"}}}'
  'Vault\.obsidian\appearance.json' = '{"enabledCssSnippets":["mine"]}'
  'AppData\Mozilla\Firefox\profiles.ini' = "[Profile0]`nIsRelative=1`nPath=Profiles/abc`n"
  'AppData\Mozilla\Firefox\Profiles\abc\prefs.js' = "user_pref(`"browser.startup.page`", 3);`n"
  'AppData\Mozilla\Firefox\Profiles\abc\chrome\userChrome.css' = "/* mine */`n#nav-bar { padding: 2px; }`n"
  'AppData\zen\profiles.ini' = "[Profile0]`nIsRelative=1`nPath=Profiles/z`n"
  'AppData\zen\Profiles\z\prefs.js' = "user_pref(`"toolkit.legacyUserProfileCustomizations.stylesheets`", false);`n"
  'AppData\alacritty\alacritty.toml' = "[window]`nopacity = 0.9`n"
  'Home\.config\wezterm\wezterm.lua' = "return {}`n"
  'LocalAppData\nvim\init.lua' = "-- mine`n"
  'LocalAppData\Discord-PhoenixData\device_prefs.json' = '{"keep":true}'
  'AppData\Vencord\settings\settings.json' = '{"autoUpdate": true, "enabledThemes": ["mine.css"], "plugins": {"ClientTheme": {"enabled": false, "color": "313338"}, "Other": {"enabled": true}}}'
  'LocalAppData\Packages\Microsoft.WindowsTerminal_8wekyb3d8bbwe\LocalState\settings.json' = '{"defaultProfile":"{61c54bbd-c2c6-5271-96e7-009a87ff44bf}","profiles":{"defaults":{},"list":[]},"schemes":[{"name":"Campbell","background":"#0C0C0C"}]}'
  'Home\.config\opencode\cli.json' = '{"model":"test","theme":{"name":"tokyonight","mode":"dark"}}'
  'Home\.claude\settings.json' = '{"env":{"FOO":"bar"},"permissions":{"allow":["Bash(ls)"]}}'
  'AppData\Thunderbird\profiles.ini' = "[Profile0]`nIsRelative=1`nPath=Profiles/t`n"
  'AppData\Thunderbird\Profiles\t\prefs.js' = "user_pref(`"mail.ui.theme`", 0);`n"
  'AppData\Thunderbird\Profiles\t\chrome\userChrome.css' = "/* mine */`n"
  'LocalAppData\Microsoft\PowerToys\settings.json' = '{"version":"0.0","theme":"system","general":{"startup":false}}'
  'Home\.config\starship.toml' = 'format = "$directory"`n'
  'AppData\qBittorrent\qBittorrent.ini' = "[Meta]`r`nMigrationVersion=8`r`n`r`n[Preferences]`r`nGeneral\CloseToTrayNotified=true`r`n"
  'AppData\JetBrains\IntelliJIdea2024\options\colors.scheme.xml' = '<application><component name="LafManager"><global_color_scheme name="Darcula" /></component></application>'
}

function Snapshot {
  $h = @{}
  Get-ChildItem $Sandbox -Recurse -File -Force | Where-Object { $_.Name -notlike '*.bak-omarchy' -and $_.Name -notlike 'StartupProfileData*' } | ForEach-Object {
    $h[$_.FullName.Substring($Sandbox.Length)] = if (($_.FullName -replace '/', '\') -match $Reformatted) { Get-Content $_.FullName -Raw | ConvertFrom-Json | ConvertTo-Json -Compress -Depth 20 } else { (Get-FileHash $_.FullName).Hash }
  }
  return $h
}
# not "Diff": that is an alias of Compare-Object on Windows, and aliases win over functions
function Get-Changed($a, $b) {
  @(@($a.Keys) + @($b.Keys) | Select-Object -Unique | Where-Object { $a[$_] -ne $b[$_] })
}
function Run($argList) {
  $env:APPDATA = Join-Path $Sandbox 'AppData'; $env:LOCALAPPDATA = Join-Path $Sandbox 'LocalAppData'
  $env:USERPROFILE = Join-Path $Sandbox 'Home'; $env:OMARCHY_BASELINE = Join-Path $Sandbox 'baseline.json'
  # no extension installs, admin prompts or closing this PC's real apps
  $env:OMARCHY_TEST = '1'
  # A separate process with a time limit, so a stuck integration fails the test instead of hanging it.
  $outFile = Join-Path $Sandbox 'out.log'
  $p = Start-Process $Native -PassThru -WindowStyle Hidden -RedirectStandardOutput $outFile -RedirectStandardError "$outFile.err" -ArgumentList (@('--apply','-Apps',$Apps) + $argList)
  $done = $p.WaitForExit(180000)
  if (-not $done) { Stop-Process -Id $p.Id -Force -ErrorAction SilentlyContinue }
  $out = (Get-Content $outFile, "$outFile.err" -Raw -ErrorAction SilentlyContinue) -join "`n"
  Remove-Item $outFile, "$outFile.err" -Force -ErrorAction SilentlyContinue
  $script:Log += $out
  if (-not $done) { throw "Applier still running after 3 minutes, stopped it. Last output:`n$out" }
  if ($env:OMARCHY_TEST_VERBOSE) { Write-Host $out }
  if (Test-Path "$Sandbox\LocalAppData\OmarchyThemeSystem\error.log") { throw (Get-Content "$Sandbox\LocalAppData\OmarchyThemeSystem\error.log" -Raw) }
  # PS 5.1's Start-Process leaves ExitCode null, so pwsh checks it and 5.1 relies on the output scan
  if (($null -ne $p.ExitCode -and $p.ExitCode -ne 0) -or $out -match 'WARNING|failed') { throw "Applier reported a problem:`n$out" }
}

$saved = @{ APPDATA = $env:APPDATA; LOCALAPPDATA = $env:LOCALAPPDATA; USERPROFILE = $env:USERPROFILE; OMARCHY_BASELINE = $env:OMARCHY_BASELINE; OMARCHY_TEST = $env:OMARCHY_TEST; OMARCHY_TEST_HISTORY = $env:OMARCHY_TEST_HISTORY }
$fail = @()
$script:Log = ''
try {
  foreach ($k in $files.Keys) {
    $p = Join-Path $Sandbox $k
    New-Item (Split-Path $p) -ItemType Directory -Force | Out-Null
    [IO.File]::WriteAllText($p, ($files[$k] -creplace 'VAULT', ((Join-Path $Sandbox 'Vault') -replace '\\', '/')))
  }
  # resolve 8.3 short names (RUNNER~1) so paths match what Get-ChildItem returns
  $Sandbox = (Get-Item $Sandbox).FullName
  $env:OMARCHY_TEST_HISTORY = $null
  $original = Snapshot

  Run @('-Theme', $Theme)
  if ((Get-Content "$Sandbox\LocalAppData\Discord-PhoenixData\device_prefs.json" -Raw) -ne '{"keep":true}') { $fail += 'Phoenix preferences modified' }
  if ((Get-Content "$Sandbox\AppData\Vencord\settings\settings.json" -Raw) -notmatch 'omarchy.css') { $fail += 'Vencord theme missing' }
  if (!(Test-Path "$Sandbox\AppData\qBittorrent\omarchy-theme\config.json")) { $fail += 'qBittorrent palette missing' }
  $ide = "$Sandbox\AppData\JetBrains\IntelliJIdea2024"
  $schemePath = "$ide\colors\Omarchy.icls"
  if (-not (Test-Path $schemePath)) { $fail += 'missing JetBrains editor palette' }
  else {
    $xml = [xml](Get-Content $schemePath -Raw)
    $bg = $xml.SelectSingleNode("//option[@name='TEXT']/value/option[@name='BACKGROUND']").value
    if ($Theme -eq 'nord' -and $bg -ne '2e3440') { $fail += 'incorrect Nord editor background' }
    if ((Get-Content "$ide\options\colors.scheme.xml" -Raw) -notmatch 'global_color_scheme name="Omarchy"') { $fail += 'JetBrains palette not selected' }
  }
  $scheme = Get-Content "$Sandbox\LocalAppData\nvim\colors\omarchy.vim" -Raw
  if ($scheme -match '\{\{' -or $scheme.LastIndexOf('let g:colors_name') -lt $scheme.IndexOf('hi clear')) { $fail += 'vanilla colorscheme is incomplete or cleared its name' }
  $applied = Snapshot; if ($env:OMARCHY_TEST_VERBOSE) { Get-Changed $original $applied }
  if (-not (Get-Changed $original $applied)) { $fail += "apply changed nothing ($($original.Count) files before, $($applied.Count) after)" }
  Run @('-Theme', $Theme)
  $again = Get-Changed $applied (Snapshot)
  if ($again) { $fail += "second apply changed: $($again -join ', ')" }

  if ((Get-Content "$Sandbox\AppData\FlowLauncher\Settings\Settings.json" -Raw | ConvertFrom-Json).Theme -eq 'custom') { $fail += 'Flow unchanged' }
  if (!(Test-Path "$Sandbox\Home\Documents\Rainmeter\Skins\Omarchy\Omarchy.ini")) { $fail += 'Rainmeter skin missing' }
  if ((Get-Content "$Sandbox\Home\.glzr\zebar\omarchy\styles.css" -Raw) -match '#123456') { $fail += 'Zebar unchanged' }
  if ((Get-Content "$Sandbox\Home\.glzr\glazewm\config.yaml" -Raw) -match '#112233') { $fail += 'GlazeWM unchanged' }
  $env:OMARCHY_TEST_HISTORY = '1'
  Run @('-Theme', $Theme, '-Wallpaper', 'keep')
  Run @('-Theme', $Other)
  $picker = "$Sandbox\LocalAppData\OmarchyThemeSystem\picker.json"
  $state = Get-Content $picker -Raw | ConvertFrom-Json
  if ($state.history.Count -ne 2 -or $state.health.flow.status -ne 'ok' -or $state.wallpapers.$Theme -ne 'keep') { $fail += 'History, wallpaper or health state missing' }
  Run @('--undo')
  $state = Get-Content $picker -Raw | ConvertFrom-Json
  if ($state.theme -ne $Theme -or $null -ne $state.undo -or $Theme -eq 'nord' -and (Get-Content $schemePath -Raw) -notmatch '2e3440') { $fail += 'Undo did not restore the previous theme' }
  Run @('-Restore')
  if (Test-Path $schemePath) { $fail += 'JetBrains generated scheme left behind' }
  $after = Snapshot
  $changed = @($original.Keys | Where-Object { $after[$_] -ne $original[$_] })
  if ($changed) { $fail += "restore did not give back: $($changed -join ', ')" }
} finally {
  foreach ($k in $saved.Keys) { Set-Item "env:$k" $saved[$k] }
  Remove-Item $Sandbox -Recurse -Force -ErrorAction SilentlyContinue
}
if ($fail) { Write-Host $script:Log; $fail | ForEach-Object { Write-Host "FAIL $_" -ForegroundColor Red }; exit 1 }
Write-Host "Apply is idempotent and restore gives back the originals ($Apps)." -ForegroundColor Green
