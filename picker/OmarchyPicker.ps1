# The app is dist\OmarchyThemeSystem.exe. This file only lets a 1.x picker reopen into it after pressing Update.
Start-Process (Join-Path (Split-Path -Parent $PSScriptRoot) 'dist\OmarchyThemeSystem.exe')
