function Get-WinKBLangPresetsDir {
    param([string]$Root)
    $dir = Join-Path $Root 'presets'
    if (-not (Test-Path -LiteralPath $dir)) {
        New-Item -ItemType Directory -Path $dir -Force | Out-Null
    }
    return $dir
}

function Get-WinKBLangPresetFiles {
    param([string]$Root)
    $dir = Get-WinKBLangPresetsDir -Root $Root
    Get-ChildItem -LiteralPath $dir -Filter '*.json' -ErrorAction SilentlyContinue |
        Sort-Object Name
}

function Save-WinKBLangPreset {
    param(
        [string]$Root,
        [string]$FileName,
        [hashtable]$Plan,
        [string]$DisplayName = $null,
        [string]$Description = ''
    )
    $dir = Get-WinKBLangPresetsDir -Root $Root
    $safe = ($FileName -replace '[^\w\-.]+', '-').Trim('-')
    if (-not $safe) { throw 'Invalid preset file name.' }
    if ($safe -notmatch '\.json$') { $safe = "$safe.json" }
    $path = Join-Path $dir $safe

    $obj = [ordered]@{
        Name              = if ($DisplayName) { $DisplayName } else { [IO.Path]::GetFileNameWithoutExtension($safe) }
        Description       = $Description
        Mode              = $Plan.Mode
        LanguageTag       = @($Plan.LanguageTags | Select-Object -First 1)
        LanguageTags      = @($Plan.LanguageTags)
        KeyboardLayoutId  = @($Plan.PreloadIds | Select-Object -First 1)
        KeyboardLayoutIds = @($Plan.PreloadIds)
        InputMethodTips   = @($Plan.InputMethodTips)
        DisableHotkeys    = [bool]$Plan.DisableHotkeys
        ClearSubstitutes  = [bool]$Plan.ClearSubstitutes
        FixDefault        = [bool]$Plan.FixDefault
    }
    ($obj | ConvertTo-Json -Depth 6) | Set-Content -LiteralPath $path -Encoding UTF8
    return $path
}

function Read-WinKBLangPreset {
    param([string]$Path)
    $p = Get-Content -LiteralPath $Path -Raw -Encoding UTF8 | ConvertFrom-Json
    return $p
}
