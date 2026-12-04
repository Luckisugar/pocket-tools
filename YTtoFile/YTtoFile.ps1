# YTtoFile - YouTube / Shorts / Music -> MP3 or MP4
# Portable. Delete this folder = uninstall.
# UI language: en-US | pt-BR (ui-language.txt in tool folder, or first-run picker)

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
. (Join-Path $Root 'src\core\Deps.ps1')
. (Join-Path $Root 'src\core\Download.ps1')
. (Join-Path $Root 'src\core\Probe.ps1')
. (Join-Path $Root 'src\ui\LanguagePicker.ps1')
. (Join-Path $Root 'src\ui\MainForm.ps1')

$paths = Get-YtToFilePaths -Root $Root
Ensure-YtToFileFolders -Paths $paths

$lang = Resolve-YtToFileUiLanguage -Root $Root -Requested $UiLanguage
$strings = Get-YtToFileStrings -Root $Root -UiLanguage $lang

Show-YtToFileMainForm -Root $Root -Paths $paths -Version $Version -Strings $strings -UiLanguage $lang
