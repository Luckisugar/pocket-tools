function Get-WbtPaths {
    param([Parameter(Mandatory)][string]$Root)
    [pscustomobject]@{
        Root       = $Root
        Backups    = Join-Path $Root 'backups'
        StateFile  = Join-Path $Root 'disabled-state.json'
        LogFile    = Join-Path $Root 'activity-log.txt'
        LangFile   = Join-Path $Root 'ui-language.txt'
        I18nDir    = Join-Path $Root 'src\i18n'
        LastError  = Join-Path $Root 'last-error.txt'
    }
}

function Ensure-WbtFolders {
    param([Parameter(Mandatory)]$Paths)
    foreach ($d in @($Paths.Backups)) {
        if (-not (Test-Path -LiteralPath $d)) {
            New-Item -ItemType Directory -Path $d -Force | Out-Null
        }
    }
}

function Expand-WbtUiString {
    param([string]$Text)
    if ([string]::IsNullOrEmpty($Text)) { return $Text }
    return $Text.Replace('`n', [Environment]::NewLine)
}

function Resolve-WbtUiLanguage {
    param(
        [Parameter(Mandatory)][string]$Root,
        [string]$Requested = ''
    )
    $langFile = Join-Path $Root 'ui-language.txt'
    if ($Requested -and $Requested.Trim()) {
        $Requested.Trim() | Set-Content -LiteralPath $langFile -Encoding UTF8
        return $Requested.Trim()
    }
    if (Test-Path -LiteralPath $langFile) {
        $saved = (Get-Content -LiteralPath $langFile -Raw -ErrorAction SilentlyContinue)
        if ($saved) { return $saved.Trim() }
    }
    $picked = Show-WbtLanguagePicker
    if (-not $picked) { $picked = 'en-US' }
    $picked | Set-Content -LiteralPath $langFile -Encoding UTF8
    return $picked
}

function Get-WbtStrings {
    param(
        [Parameter(Mandatory)][string]$Root,
        [string]$UiLanguage = 'en-US'
    )
    $i18n = Join-Path $Root 'src\i18n'
    $file = Join-Path $i18n "$UiLanguage.psd1"
    if (-not (Test-Path -LiteralPath $file)) {
        $file = Join-Path $i18n 'en-US.psd1'
    }
    $data = Import-PowerShellDataFile -LiteralPath $file
    $ht = @{}
    foreach ($k in $data.Keys) {
        $ht[$k] = Expand-WbtUiString -Text ([string]$data[$k])
    }
    return $ht
}
