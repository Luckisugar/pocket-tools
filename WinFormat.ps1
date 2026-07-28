# WinFormat - post-format Windows setup (apps + tweaks)
# Portable. Delete this folder = uninstall tool (system changes stay).
# UI language: en-US | pt-BR (ui-language.txt)

param(
    [string]$UiLanguage = ''
)

$ErrorActionPreference = 'Stop'
$Root = $PSScriptRoot
$Version = '0.1.0'
$verFile = Join-Path $Root 'VERSION'
if (Test-Path -LiteralPath $verFile) {
    $Version = (Get-Content -LiteralPath $verFile -Raw).Trim()
}

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
[System.Windows.Forms.Application]::EnableVisualStyles()

. (Join-Path $Root 'src\core\Paths.ps1')
. (Join-Path $Root 'src\core\Catalog.ps1')
. (Join-Path $Root 'src\core\Preflight.ps1')
. (Join-Path $Root 'src\core\Status.ps1')
. (Join-Path $Root 'src\core\Install.ps1')
. (Join-Path $Root 'src\core\Tweaks.ps1')
. (Join-Path $Root 'src\core\Apply.ps1')
. (Join-Path $Root 'src\ui\LanguagePicker.ps1')
. (Join-Path $Root 'src\ui\MainForm.ps1')

$paths = Get-WinFormatPaths -Root $Root
Ensure-WinFormatFolders -Paths $paths

$lang = Resolve-WinFormatUiLanguage -Root $Root -Requested $UiLanguage
$strings = Get-WinFormatStrings -Root $Root -UiLanguage $lang

Show-WinFormatMainForm -Root $Root -Paths $paths -Version $Version -Strings $strings -UiLanguage $lang
