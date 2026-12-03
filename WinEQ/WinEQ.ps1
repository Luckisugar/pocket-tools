#Requires -Version 5.1
# WinEQ - Windows 11 system-wide graphic equalizer (GUI over Equalizer APO)
# Portable. Delete this folder = uninstall of WinEQ (Equalizer APO is separate).

param(
    [string]$UiLanguage = ''
)

$ErrorActionPreference = 'Stop'
$Root = $PSScriptRoot
if (-not $Root) { $Root = Split-Path -Parent $MyInvocation.MyCommand.Path }
$Version = '0.1.0'
$verFile = Join-Path $Root 'VERSION'
if (Test-Path -LiteralPath $verFile) {
    $Version = (Get-Content -LiteralPath $verFile -Raw).Trim()
}

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
[System.Windows.Forms.Application]::EnableVisualStyles()

try {
    $moduleFiles = @(
        'src\core\Paths.ps1'
        'src\core\Audio.ps1'
        'src\core\Eq.ps1'
        'src\core\Presets.ps1'
        'src\core\Apo.ps1'
        'src\core\Preflight.ps1'
        'src\core\State.ps1'
        'src\ui\LanguagePicker.ps1'
        'src\ui\MainForm.ps1'
    )
    foreach ($rel in $moduleFiles) {
        $path = Join-Path $Root $rel
        if (-not (Test-Path -LiteralPath $path)) {
            throw "Missing required file: $path"
        }
        . $path
    }

    $paths = Get-WeqPaths -Root $Root
    Ensure-WeqFolders -Paths $paths

    $lang = Resolve-WeqUiLanguage -Root $Root -Requested $UiLanguage
    $strings = Get-WeqStrings -Root $Root -UiLanguage $lang

    Show-WeqMainForm -Root $Root -Paths $paths -Version $Version -Strings $strings -UiLanguage $lang
    exit 0
} catch {
    $err = $_.Exception.Message
    $full = $_ | Out-String
    try {
        Set-Content -LiteralPath (Join-Path $Root 'last-error.txt') -Value $full -Encoding UTF8
    } catch { }
    try {
        [System.Windows.Forms.MessageBox]::Show(
            $err,
            'WinEQ Error',
            [System.Windows.Forms.MessageBoxButtons]::OK,
            [System.Windows.Forms.MessageBoxIcon]::Error
        ) | Out-Null
    } catch {
        Write-Host $err -ForegroundColor Red
    }
    exit 1
}
