function New-WbtEntry {
    param(
        [string]$Id = '',
        [string]$Name = '',
        [string]$Type = '',
        [string]$Command = '',
        [string]$ImagePath = '',
        [string]$Folder = '',
        [string]$Publisher = '',
        [string]$Location = '',
        [string]$Enabled = 'Yes',
        [bool]$IsSystem = $false,
        [bool]$CanDisable = $true,
        [bool]$NeedsAdmin = $false,
        [string]$TeachKey = '',
        [hashtable]$Meta = $null
    )
    if (-not $Id) {
        $raw = "$Type|$Location|$Name|$Command"
        $bytes = [System.Text.Encoding]::UTF8.GetBytes($raw)
        $sha = [System.Security.Cryptography.SHA256]::Create()
        try {
            $hash = $sha.ComputeHash($bytes)
            $Id = ([BitConverter]::ToString($hash) -replace '-', '').Substring(0, 16)
        } finally {
            $sha.Dispose()
        }
    }
    if (-not $Meta) { $Meta = @{} }
    if (-not $Folder -and $ImagePath) {
        try { $Folder = [System.IO.Path]::GetDirectoryName($ImagePath) } catch { $Folder = '' }
    }
    if (-not $Publisher -and $ImagePath) {
        $Publisher = Get-WbtFilePublisher -Path $ImagePath
    }
    [pscustomobject]@{
        Id         = $Id
        Name       = $Name
        Type       = $Type
        Command    = $Command
        ImagePath  = $ImagePath
        Folder     = $Folder
        Publisher  = $Publisher
        Location   = $Location
        Enabled    = $Enabled
        IsSystem   = $IsSystem
        CanDisable = $CanDisable
        NeedsAdmin = $NeedsAdmin
        TeachKey   = $TeachKey
        Meta       = $Meta
        Running    = $false
        Pids       = @()
    }
}

function Get-WbtFilePublisher {
    param([string]$Path)
    if ([string]::IsNullOrWhiteSpace($Path)) { return '' }
    $clean = $Path.Trim('"')
    # Expand env and strip args for first token
    if ($clean -match '^"([^"]+)"') {
        $clean = $Matches[1]
    } elseif ($clean -match '^(\S+\.exe)') {
        $clean = $Matches[1]
    }
    try {
        $clean = [Environment]::ExpandEnvironmentVariables($clean)
    } catch {}
    if (-not (Test-Path -LiteralPath $clean -PathType Leaf -ErrorAction SilentlyContinue)) {
        return ''
    }
    try {
        $vi = [System.Diagnostics.FileVersionInfo]::GetVersionInfo($clean)
        if ($vi.CompanyName) { return $vi.CompanyName.Trim() }
        if ($vi.FileDescription) { return $vi.FileDescription.Trim() }
    } catch {}
    return ''
}

function Get-WbtImagePathFromCommand {
    param([string]$Command)
    if ([string]::IsNullOrWhiteSpace($Command)) { return '' }
    $c = $Command.Trim()
    if ($c -match '^"([^"]+)"') { return [Environment]::ExpandEnvironmentVariables($Matches[1]) }
    if ($c -match '^(.*?\.exe)(\s|$)') {
        return [Environment]::ExpandEnvironmentVariables($Matches[1].Trim('"'))
    }
    # bare path without .exe
    if ($c -match '^([A-Za-z]:\\[^\s]+)') {
        return [Environment]::ExpandEnvironmentVariables($Matches[1].Trim('"'))
    }
    return ''
}

function Test-WbtIsSystemEntry {
    param(
        [string]$Publisher = '',
        [string]$ImagePath = '',
        [string]$Command = '',
        [string]$Name = '',
        [string]$Type = ''
    )
    $pub = "$Publisher".ToLowerInvariant()
    $path = "$ImagePath".ToLowerInvariant()
    $cmd = "$Command".ToLowerInvariant()
    $nm = "$Name".ToLowerInvariant()

    $msPublishers = @(
        'microsoft corporation',
        'microsoft windows',
        'microsoft',
        'windows publisher'
    )
    foreach ($p in $msPublishers) {
        if ($pub -eq $p -or $pub.StartsWith('microsoft ')) { return $true }
    }

    $sysPathHints = @(
        '\windows\system32\',
        '\windows\syswow64\',
        '\windows\winsxs\',
        '\windows\systemapps\',
        '\windows\immersivecontrolpanel\',
        '\program files\windows defender',
        '\program files\windowsapps\',
        '\program files (x86)\microsoft\',
        '\program files\microsoft\',
        '\program files\windows nt\',
        '\programdata\microsoft\windowsdefender'
    )
    foreach ($h in $sysPathHints) {
        if ($path.Contains($h) -or $cmd.Contains($h)) { return $true }
    }

    # Common core service / task names when path empty
    if ($Type -eq 'Service') {
        $coreSvc = @('rpcss', 'dcomlaunch', 'lsass', 'winlogon', 'csrss', 'smss', 'services', 'system', 'themes', 'audio', 'eventlog', 'schedule', 'profsvc', 'user service', 'broker', 'cdpsvc')
        # Don't mark all services system - only obvious path under system32 already covered
        if ($path.Contains('\windows\system32\') -or $path.Contains('\windows\syswow64\')) { return $true }
    }

    if ($nm -match '^(windows|microsoft|securityhealth|runtimebroker|searchhost|shellexperience|startmenuexperience)') {
        return $true
    }

    return $false
}
