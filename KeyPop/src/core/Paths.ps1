function Get-KeyPopPaths {
    param([Parameter(Mandatory = $true)][string]$Root)
    [pscustomobject]@{
        Root     = $Root
        StateDir = (Join-Path $Root 'state')
        State    = (Join-Path $Root 'state\overlay.json')
        LangFile = (Join-Path $Root 'ui-language.txt')
        LogFile  = (Join-Path $Root 'activity-log.txt')
        ErrorFile = (Join-Path $Root 'last-error.txt')
        I18nDir  = (Join-Path $Root 'src\i18n')
    }
}

function Ensure-KeyPopFolders {
    param($Paths)
    if (-not (Test-Path -LiteralPath $Paths.StateDir)) {
        New-Item -ItemType Directory -Path $Paths.StateDir | Out-Null
    }
}
