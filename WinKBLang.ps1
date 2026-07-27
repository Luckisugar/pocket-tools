#Requires -Version 5.1
<#
.SYNOPSIS
  WinKBLang - Windows 11 keyboard & language layout tool
.NOTES
  Credit: https://github.com/Luckisugar
  No auto-start. No Guard. State files next to this tool (last-apply.txt, ui-language.txt).

  Core scripts must be dot-sourced at SCRIPT scope (not inside a function).
#>
[CmdletBinding()]
param(
    # Optional: en-US | pt-BR. If omitted, uses ui-language.txt or first-run picker.
    [string]$UiLanguage = ''
)

$ErrorActionPreference = 'Stop'
$Root = $PSScriptRoot
if (-not $Root) { $Root = Split-Path -Parent $MyInvocation.MyCommand.Path }

function Import-WinKBLangStringsFile {
    param([Parameter(Mandatory = $true)][string]$Path)

    if (-not (Test-Path -LiteralPath $Path)) {
        throw "Strings file not found: $Path"
    }

    $cmd = Get-Command Import-PowerShellDataFile -ErrorAction SilentlyContinue
    if ($cmd) {
        try { return Import-PowerShellDataFile -LiteralPath $Path } catch { }
        try { return Import-PowerShellDataFile -Path $Path } catch { }
    }

    $tokens = $null
    $parseErrors = $null
    $ast = [System.Management.Automation.Language.Parser]::ParseFile(
        $Path,
        [ref]$tokens,
        [ref]$parseErrors
    )
    if ($parseErrors -and $parseErrors.Count -gt 0) {
        throw "Could not parse strings file '$Path': $($parseErrors[0].Message)"
    }
    $hashAst = $ast.Find({
            $args[0] -is [System.Management.Automation.Language.HashtableAst]
        }, $false)
    if (-not $hashAst) {
        throw "Strings file has no hashtable root: $Path"
    }
    return $hashAst.SafeGetValue()
}

try {
    Import-Module Microsoft.PowerShell.Utility -ErrorAction SilentlyContinue

    $moduleFiles = @(
        'src\core\Layouts.ps1'
        'src\core\Preflight.ps1'
        'src\core\Diagnose.ps1'
        'src\core\Health.ps1'
        'src\core\State.ps1'
        'src\core\Backup.ps1'
        'src\core\Refresh.ps1'
        'src\core\Apply.ps1'
        'src\core\Defaults.ps1'
        'src\core\Presets.ps1'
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

    $script:WinKBLangVersion = '0.3.0'
    $verFile = Join-Path $Root 'VERSION'
    if (Test-Path -LiteralPath $verFile) {
        $script:WinKBLangVersion = (Get-Content -LiteralPath $verFile -Raw).Trim()
    }

    # UI language: CLI > saved file in tool folder > first-run picker (EN / PT-BR)
    $UiLanguage = Resolve-WinKBLangUiLanguage -Root $Root -Requested $UiLanguage

    $stringsPath = Join-Path $Root "src\i18n\$UiLanguage.psd1"
    if (-not (Test-Path -LiteralPath $stringsPath)) {
        $stringsPath = Join-Path $Root 'src\i18n\en-US.psd1'
        $UiLanguage = 'en-US'
    }
    $strings = Import-WinKBLangStringsFile -Path $stringsPath
    if (-not $strings -or -not $strings['AppTitle']) {
        throw "Failed to load UI strings from $stringsPath"
    }

    $pre = Invoke-WinKBLangPreflight -Root $Root
    if (-not $pre.CanRun) {
        $msg = ($pre.Blocking | ForEach-Object { "$($_.Name): $($_.Detail)" }) -join [Environment]::NewLine
        try {
            Add-Type -AssemblyName System.Windows.Forms
            [System.Windows.Forms.MessageBox]::Show(
                "WinKBLang cannot start / nao pode iniciar:`n`n$msg",
                'WinKBLang - Preflight',
                [System.Windows.Forms.MessageBoxButtons]::OK,
                [System.Windows.Forms.MessageBoxIcon]::Error
            ) | Out-Null
        } catch {
            Write-Host "WinKBLang cannot start:`n$msg" -ForegroundColor Red
        }
        exit 1
    }

    Show-WinKBLangMainForm -Root $Root -Strings $strings -Version $script:WinKBLangVersion -UiLanguage $UiLanguage
    exit 0
} catch {
    $err = $_.Exception.Message
    $full = $_ | Out-String
    try {
        $logPath = Join-Path $Root 'last-error.txt'
        Set-Content -LiteralPath $logPath -Value $full -Encoding UTF8
    } catch { }
    try {
        Add-Type -AssemblyName System.Windows.Forms
        [System.Windows.Forms.MessageBox]::Show($err, 'WinKBLang Error',
            [System.Windows.Forms.MessageBoxButtons]::OK,
            [System.Windows.Forms.MessageBoxIcon]::Error) | Out-Null
    } catch {
        Write-Host $err -ForegroundColor Red
    }
    exit 1
}
