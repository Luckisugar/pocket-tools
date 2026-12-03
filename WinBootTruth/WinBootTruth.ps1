# WinBootTruth - real Windows boot/logon autostart inventory + control
# Portable. Delete this folder = uninstall.
# UI language: en-US (ui-language.txt in tool folder, or first-run picker)

param(
    [string]$UiLanguage = ''
)

$ErrorActionPreference = 'Stop'
$Root = $PSScriptRoot
$Version = (Get-Content -LiteralPath (Join-Path $Root 'VERSION') -Raw).Trim()

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
[System.Windows.Forms.Application]::EnableVisualStyles()

. (Join-Path $Root 'src\core\Paths.ps1')
. (Join-Path $Root 'src\core\Preflight.ps1')
. (Join-Path $Root 'src\core\Models.ps1')
. (Join-Path $Root 'src\core\Backup.ps1')
. (Join-Path $Root 'src\core\Scan.ps1')
. (Join-Path $Root 'src\core\Disable.ps1')
. (Join-Path $Root 'src\core\Add.ps1')
. (Join-Path $Root 'src\core\ProcessInfo.ps1')
. (Join-Path $Root 'src\core\Teach.ps1')
. (Join-Path $Root 'src\ui\LanguagePicker.ps1')
. (Join-Path $Root 'src\ui\MainForm.ps1')

$paths = Get-WbtPaths -Root $Root
Ensure-WbtFolders -Paths $paths

$lang = Resolve-WbtUiLanguage -Root $Root -Requested $UiLanguage
$strings = Get-WbtStrings -Root $Root -UiLanguage $lang

Show-WbtMainForm -Root $Root -Paths $paths -Version $Version -Strings $strings -UiLanguage $lang
