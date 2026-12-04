function Get-WinKBLangBackupDir {
    param([string]$Root)
    $dir = Join-Path $Root 'backups'
    if (-not (Test-Path -LiteralPath $dir)) {
        New-Item -ItemType Directory -Path $dir -Force | Out-Null
    }
    return $dir
}

function Save-WinKBLangBackup {
    param(
        [string]$Root,
        $Diag
    )
    $dir = Get-WinKBLangBackupDir -Root $Root
    $stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
    $path = Join-Path $dir "backup-$stamp.json"

    $payload = [ordered]@{
        Version            = 1
        Timestamp          = (Get-Date).ToString('o')
        Languages          = @($Diag.Languages | ForEach-Object {
                [ordered]@{
                    LanguageTag     = $_.LanguageTag
                    InputMethodTips = @($_.InputMethodTips)
                }
            })
        PreloadUser        = @{}
        SubstitutesUser    = @{}
        Toggle             = @{}
        PreloadDefault     = @{}
        SubstitutesDefault = @{}
    }
    foreach ($k in $Diag.PreloadUser.Keys) { $payload.PreloadUser[$k] = $Diag.PreloadUser[$k] }
    foreach ($k in $Diag.SubstitutesUser.Keys) { $payload.SubstitutesUser[$k] = $Diag.SubstitutesUser[$k] }
    foreach ($k in $Diag.Toggle.Keys) { $payload.Toggle[$k] = $Diag.Toggle[$k] }
    foreach ($k in $Diag.PreloadDefault.Keys) { $payload.PreloadDefault[$k] = $Diag.PreloadDefault[$k] }
    foreach ($k in $Diag.SubstitutesDefault.Keys) { $payload.SubstitutesDefault[$k] = $Diag.SubstitutesDefault[$k] }

    $json = $payload | ConvertTo-Json -Depth 8
    Set-Content -LiteralPath $path -Value $json -Encoding UTF8
    return $path
}

function Get-WinKBLangBackupFiles {
    param([string]$Root)
    $dir = Get-WinKBLangBackupDir -Root $Root
    Get-ChildItem -LiteralPath $dir -Filter 'backup-*.json' -ErrorAction SilentlyContinue |
        Sort-Object LastWriteTime -Descending
}

function Read-WinKBLangBackup {
    param([string]$Path)
    $raw = Get-Content -LiteralPath $Path -Raw -Encoding UTF8
    return $raw | ConvertFrom-Json
}
