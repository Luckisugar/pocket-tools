#Requires -Version 5.1
# KeyPop - on-screen keys for a livestream. Display only. Delete this folder to uninstall.

param(
    [string]$UiLanguage = '',
    [switch]$SelfTest
)

$ErrorActionPreference = 'Stop'
$Root = $PSScriptRoot

function Import-KeyPopStringsFile {
    param([string]$Path)
    $cmd = Get-Command Import-PowerShellDataFile -ErrorAction SilentlyContinue
    if ($cmd) {
        return Import-PowerShellDataFile -LiteralPath $Path
    }
    $text = Get-Content -LiteralPath $Path -Raw -Encoding UTF8
    return (Invoke-Expression $text)
}
if (-not $Root) { $Root = Split-Path -Parent $MyInvocation.MyCommand.Path }
$Version = '0.2.0'
$verFile = Join-Path $Root 'VERSION'
if (Test-Path -LiteralPath $verFile) {
    $Version = (Get-Content -LiteralPath $verFile -Raw).Trim()
}

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
[System.Windows.Forms.Application]::EnableVisualStyles()

$moduleFiles = @(
    'src\core\Native.ps1'
    'src\core\Paths.ps1'
    'src\core\State.ps1'
    'src\core\Keys.ps1'
    'src\core\Stroke.ps1'
    'src\core\Preflight.ps1'
    'src\ui\LanguagePicker.ps1'
    'src\ui\Overlay.ps1'
    'src\ui\MainForm.ps1'
)

try {
    foreach ($rel in $moduleFiles) {
        $path = Join-Path $Root $rel
        if (-not (Test-Path -LiteralPath $path)) {
            throw "Missing required file: $path"
        }
        . $path
    }

    $paths = Get-KeyPopPaths -Root $Root
    Ensure-KeyPopFolders -Paths $paths

    if ($SelfTest) {
        $strings = Import-KeyPopStringsFile -Path (Join-Path $paths.I18nDir 'en-US.psd1')
        $pf = Invoke-KeyPopPreflight -Strings $strings
        if (-not $pf.CanRun) {
            Write-Output ('SELFTEST FAIL ' + $pf.Summary)
            exit 1
        }
        Initialize-KeyPopInput
        $snap = Update-KeyPopInput -ShowMouse $true -ShowRecent $true -HistoryCount 8
        $layout = Get-KeyPopLayout -Snapshot $snap -ScaleName 'M' -ShowMouse $true -ShowRecent $true
        $fake = [pscustomobject]@{ Held = @('W', 'LMB', 'SPACE'); History = @('SHIFT', 'W', 'SPACE') }
        $layout2 = Get-KeyPopLayout -Snapshot $fake -ScaleName 'M' -ShowMouse $true -ShowRecent $true
        $layout3 = Get-KeyPopLayout -Snapshot $fake -ScaleName 'M' -ShowMouse $true -ShowRecent $false
        $names = @($layout2.Pills | ForEach-Object { $_.Text })
        $wPill = @($layout2.Pills | Where-Object { $_.Text -eq 'W' })
        $shiftPill = @($layout2.Pills | Where-Object { $_.Text -eq 'SHIFT' })
        $shiftHidden = @($layout3.Pills | Where-Object { $_.Text -eq 'SHIFT' })
        $need = @('W', 'A', 'S', 'D', 'LMB', 'RMB', 'MMB', 'MB4', 'MB5')
        $missing = @($need | Where-Object { $names -notcontains $_ })
        if ($layout.Width -ne $layout2.Width -or $missing.Count -gt 0 -or $wPill.Count -ne 1 -or $wPill[0].Kind -ne 'held' -or $shiftPill.Count -lt 1 -or $shiftHidden.Count -ne 0) {
            Write-Output 'SELFTEST FAIL layout'
            exit 1
        }
        $strokePath = Open-KeyPopStrokeLog -Paths $paths -Version $Version
        Write-KeyPopStroke -Events @(
            [pscustomobject]@{ Action = 'DOWN'; Name = 'W' }
            [pscustomobject]@{ Action = 'UP'; Name = 'W' }
            [pscustomobject]@{ Action = 'DOWN'; Name = 'A' }
        )
        Close-KeyPopStrokeLog
        $strokeText = Get-Content -LiteralPath $strokePath -Raw
        Remove-Item -LiteralPath $strokePath -Force
        if ($strokeText -notmatch '(?m)^W A\s*$' -or $strokeText -match 'UP' -or $strokeText -match 'DOWN') {
            Write-Output 'SELFTEST FAIL stroke'
            exit 1
        }
        $oem = Get-KeyPopOemLabel -Vk 0xBA -Fallback ';'
        Write-Output ("SELFTEST OK checks={0} pills={1} oem={2} width={3}" -f $pf.Checks.Count, $layout2.Pills.Count, $oem, $layout2.Width)
        exit 0
    }

    $created = $false
    $mutex = New-Object System.Threading.Mutex($false, 'Local\Luckisugar.KeyPop', [ref]$created)
    if (-not $mutex.WaitOne(2500)) {
        $note = 'KeyPop is already open.'
        try {
            $langFile = $paths.LangFile
            $langId = 'en-US'
            if (Test-Path -LiteralPath $langFile) {
                $t = (Get-Content -LiteralPath $langFile -Raw).Trim()
                if ($t -in @('en-US', 'pt-BR')) { $langId = $t }
            }
            $bag = Import-KeyPopStringsFile -Path (Join-Path $paths.I18nDir ($langId + '.psd1'))
            if ($bag.AlreadyRunning) { $note = $bag.AlreadyRunning }
        } catch { }
        [System.Windows.Forms.MessageBox]::Show($note, 'KeyPop') | Out-Null
        exit 0
    }

    $lang = $UiLanguage
    if ($lang -notin @('en-US', 'pt-BR')) {
        $lang = ''
        if (Test-Path -LiteralPath $paths.LangFile) {
            $t = (Get-Content -LiteralPath $paths.LangFile -Raw).Trim()
            if ($t -in @('en-US', 'pt-BR')) { $lang = $t }
        }
    }
    if (-not $lang) {
        $seed = Import-KeyPopStringsFile -Path (Join-Path $paths.I18nDir 'en-US.psd1')
        $lang = Show-KeyPopLanguagePicker -Strings $seed
        Set-Content -LiteralPath $paths.LangFile -Value $lang -Encoding UTF8
    }
    $strings = Import-KeyPopStringsFile -Path (Join-Path $paths.I18nDir ($lang + '.psd1'))

    if (Test-Path -LiteralPath $paths.ErrorFile) {
        Remove-Item -LiteralPath $paths.ErrorFile -Force -ErrorAction SilentlyContinue
    }

    Show-KeyPopMainForm -Root $Root -Paths $paths -Version $Version -Strings $strings -UiLanguage $lang
    $mutex.ReleaseMutex() | Out-Null
    $mutex.Dispose()
    exit 0
} catch {
    $err = $_.Exception.Message
    $full = $_ | Out-String
    try {
        Set-Content -LiteralPath (Join-Path $Root 'last-error.txt') -Value $full -Encoding UTF8
    } catch { }
    if (-not $SelfTest) {
        try {
            [System.Windows.Forms.MessageBox]::Show(
                $err,
                'KeyPop',
                [System.Windows.Forms.MessageBoxButtons]::OK,
                [System.Windows.Forms.MessageBoxIcon]::Error
            ) | Out-Null
        } catch {
            Write-Host $err
        }
    } else {
        Write-Output $full
    }
    exit 1
}
