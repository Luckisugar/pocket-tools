function Get-WinFormatPaths {
    param([Parameter(Mandatory)][string]$Root)
    return [pscustomobject]@{
        Root     = $Root
        Presets  = Join-Path $Root 'presets'
        Logs     = Join-Path $Root 'logs'
        Src      = Join-Path $Root 'src'
        I18n     = Join-Path $Root 'src\i18n'
        LangFile = Join-Path $Root 'ui-language.txt'
        LastApply= Join-Path $Root 'last-apply.txt'
        Version  = Join-Path $Root 'VERSION'
    }
}

function Ensure-WinFormatFolders {
    param($Paths)
    foreach ($p in @($Paths.Logs, $Paths.Presets)) {
        if (-not (Test-Path -LiteralPath $p)) {
            New-Item -ItemType Directory -Path $p -Force | Out-Null
        }
    }
}
