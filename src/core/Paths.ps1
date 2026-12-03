function Get-WeqPaths {
    param([Parameter(Mandatory)][string]$Root)
    [pscustomobject]@{
        Root          = $Root
        Backups       = Join-Path $Root 'backups'
        StateDir      = Join-Path $Root 'state'
        VendorDir     = Join-Path $Root 'vendor'
        UserPresets   = Join-Path $Root 'state\presets'
        EqFile        = Join-Path $Root 'state\WinEQ.txt'
        LastState     = Join-Path $Root 'state\last.json'
        ConsentFile   = Join-Path $Root 'state\apply-consent.txt'
        LogFile       = Join-Path $Root 'activity-log.txt'
        LangFile      = Join-Path $Root 'ui-language.txt'
        I18nDir       = Join-Path $Root 'src\i18n'
        LastError     = Join-Path $Root 'last-error.txt'
        HookMarker    = 'WinEQ hook'
    }
}

function Ensure-WeqFolders {
    param([Parameter(Mandatory)]$Paths)
    foreach ($d in @($Paths.Backups, $Paths.StateDir, $Paths.VendorDir, $Paths.UserPresets)) {
        if (-not (Test-Path -LiteralPath $d)) {
            New-Item -ItemType Directory -Path $d -Force | Out-Null
        }
    }
}

function Expand-WeqUiString {
    param([string]$Text)
    if ([string]::IsNullOrEmpty($Text)) { return $Text }
    return $Text.Replace('`n', [Environment]::NewLine)
}

function Resolve-WeqUiLanguage {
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
    $picked = Show-WeqLanguagePicker
    if (-not $picked) { $picked = 'en-US' }
    $picked | Set-Content -LiteralPath $langFile -Encoding UTF8
    return $picked
}

function Import-WeqStringsFile {
    param([Parameter(Mandatory)][string]$Path)
    if (-not (Test-Path -LiteralPath $Path)) {
        throw "Strings file not found: $Path"
    }
    Import-Module Microsoft.PowerShell.Utility -ErrorAction SilentlyContinue | Out-Null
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

function Get-WeqStrings {
    param(
        [Parameter(Mandatory)][string]$Root,
        [string]$UiLanguage = 'en-US'
    )
    $i18n = Join-Path $Root 'src\i18n'
    $file = Join-Path $i18n "$UiLanguage.psd1"
    if (-not (Test-Path -LiteralPath $file)) {
        $file = Join-Path $i18n 'en-US.psd1'
    }
    $data = Import-WeqStringsFile -Path $file
    if (-not $data -or -not $data['AppTitle']) {
        throw "Failed to load UI strings from $file"
    }
    $ht = @{}
    foreach ($k in $data.Keys) {
        $ht[$k] = Expand-WeqUiString -Text ([string]$data[$k])
    }
    return $ht
}

function Test-WeqIsAdmin {
    try {
        $id = [Security.Principal.WindowsIdentity]::GetCurrent()
        $p = New-Object Security.Principal.WindowsPrincipal($id)
        return $p.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
    } catch {
        return $false
    }
}
