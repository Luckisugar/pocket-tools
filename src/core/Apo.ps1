function Find-WeqEqualizerApo {
    $dirs = @(
        (Join-Path $env:ProgramFiles 'EqualizerAPO')
        (Join-Path ${env:ProgramFiles(x86)} 'EqualizerAPO')
    )
    foreach ($d in $dirs) {
        if ($d -and (Test-Path -LiteralPath (Join-Path $d 'EqualizerAPO.dll'))) {
            return [pscustomobject]@{
                Found           = $true
                InstallDir      = $d
                ConfigDir       = Join-Path $d 'config'
                ConfigTxt       = Join-Path $d 'config\config.txt'
                DeviceSelector  = Join-Path $d 'DeviceSelector.exe'
                Editor          = Join-Path $d 'Editor.exe'
            }
        }
    }
    try {
        $uninst = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*' -ErrorAction SilentlyContinue |
            Where-Object { $_.DisplayName -like 'Equalizer APO*' } |
            Select-Object -First 1
        if ($uninst -and $uninst.InstallLocation) {
            $d = $uninst.InstallLocation.TrimEnd('\')
            if (Test-Path -LiteralPath (Join-Path $d 'EqualizerAPO.dll')) {
                return [pscustomobject]@{
                    Found          = $true
                    InstallDir     = $d
                    ConfigDir      = Join-Path $d 'config'
                    ConfigTxt      = Join-Path $d 'config\config.txt'
                    DeviceSelector = Join-Path $d 'DeviceSelector.exe'
                    Editor         = Join-Path $d 'Editor.exe'
                }
            }
        }
    } catch { }
    return [pscustomobject]@{
        Found          = $false
        InstallDir     = $null
        ConfigDir      = $null
        ConfigTxt      = $null
        DeviceSelector = $null
        Editor         = $null
    }
}

function Get-WeqApoDownloadUrl {
    $arch = $env:PROCESSOR_ARCHITECTURE
    if ($arch -eq 'ARM64') {
        return 'https://downloads.sourceforge.net/project/equalizerapo/1.4.2/EqualizerAPO-ARM64-1.4.2.exe'
    }
    if ([Environment]::Is64BitOperatingSystem) {
        return 'https://downloads.sourceforge.net/project/equalizerapo/1.4.2/EqualizerAPO-x64-1.4.2.exe'
    }
    return 'https://downloads.sourceforge.net/project/equalizerapo/1.4.2/EqualizerAPO-x86-1.4.2.exe'
}

function Get-WeqHookBlock {
    param([Parameter(Mandatory)]$Paths)
    $eq = $Paths.EqFile
    $nl = [Environment]::NewLine
    return @"
# --- WinEQ hook (managed by WinEQ - do not remove the markers) ---
Include: $eq
# --- WinEQ hook end ---
"@
}

function Test-WeqHooked {
    param(
        [Parameter(Mandatory)]$Paths,
        $Apo = $null
    )
    if (-not $Apo) { $Apo = Find-WeqEqualizerApo }
    if (-not $Apo.Found) { return $false }
    if (-not (Test-Path -LiteralPath $Apo.ConfigTxt)) { return $false }
    $txt = Get-Content -LiteralPath $Apo.ConfigTxt -Raw -ErrorAction SilentlyContinue
    if (-not $txt) { return $false }
    if ($txt -match 'WinEQ hook') { return $true }
    $leaf = [regex]::Escape($Paths.EqFile)
    if ($txt -match $leaf) { return $true }
    if ($txt -match '(?i)Include:\s*WinEQ\.txt') { return $true }
    return $false
}

function Backup-WeqApoConfig {
    param(
        [Parameter(Mandatory)]$Paths,
        [Parameter(Mandatory)]$Apo
    )
    if (-not (Test-Path -LiteralPath $Apo.ConfigTxt)) { return $null }
    $stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
    $dest = Join-Path $Paths.Backups ("config.txt.$stamp.bak")
    Copy-Item -LiteralPath $Apo.ConfigTxt -Destination $dest -Force
    return $dest
}

function Install-WeqHook {
    param(
        [Parameter(Mandatory)]$Paths,
        $Apo = $null
    )
    if (-not $Apo) { $Apo = Find-WeqEqualizerApo }
    if (-not $Apo.Found) {
        return [pscustomobject]@{ Ok = $false; Detail = 'Equalizer APO is not installed.' }
    }
    if (-not (Test-Path -LiteralPath $Apo.ConfigDir)) {
        try { New-Item -ItemType Directory -Path $Apo.ConfigDir -Force | Out-Null } catch {
            return [pscustomobject]@{ Ok = $false; Detail = "Cannot create APO config folder: $($_.Exception.Message)" }
        }
    }
    $bak = $null
    try {
        if (Test-Path -LiteralPath $Apo.ConfigTxt) {
            $bak = Backup-WeqApoConfig -Paths $Paths -Apo $Apo
        }
        $existing = ''
        if (Test-Path -LiteralPath $Apo.ConfigTxt) {
            $existing = Get-Content -LiteralPath $Apo.ConfigTxt -Raw -ErrorAction SilentlyContinue
            if ($null -eq $existing) { $existing = '' }
        }
        if ($existing -match 'WinEQ hook') {
            return [pscustomobject]@{ Ok = $true; Detail = 'Hook already present.'; Backup = $bak }
        }
        $block = Get-WeqHookBlock -Paths $Paths
        $nl = [Environment]::NewLine
        $newTxt = if ([string]::IsNullOrWhiteSpace($existing)) {
            $block + $nl
        } else {
            $existing.TrimEnd() + $nl + $nl + $block + $nl
        }
        $utf8NoBom = New-Object System.Text.UTF8Encoding $false
        [System.IO.File]::WriteAllText($Apo.ConfigTxt, $newTxt, $utf8NoBom)
        return [pscustomobject]@{ Ok = $true; Detail = "Hooked Equalizer APO config.txt (backup: $bak)"; Backup = $bak }
    } catch {
        return [pscustomobject]@{ Ok = $false; Detail = "Hook failed (need Administrator to write Program Files): $($_.Exception.Message)"; Backup = $bak }
    }
}

function Remove-WeqHook {
    param(
        [Parameter(Mandatory)]$Paths,
        $Apo = $null
    )
    if (-not $Apo) { $Apo = Find-WeqEqualizerApo }
    if (-not $Apo.Found -or -not (Test-Path -LiteralPath $Apo.ConfigTxt)) {
        return [pscustomobject]@{ Ok = $true; Detail = 'No APO config to unhook.' }
    }
    try {
        $bak = Backup-WeqApoConfig -Paths $Paths -Apo $Apo
        $txt = Get-Content -LiteralPath $Apo.ConfigTxt -Raw
        $pattern = '(?ms)# --- WinEQ hook.*?WinEQ hook end ---\s*'
        $newTxt = [regex]::Replace($txt, $pattern, '')
        $eqEsc = [regex]::Escape($Paths.EqFile)
        $newTxt = [regex]::Replace($newTxt, "(?mi)^Include:\s*$eqEsc\s*$", '')
        $newTxt = [regex]::Replace($newTxt, '(?mi)^Include:\s*WinEQ\.txt\s*$', '')
        $utf8NoBom = New-Object System.Text.UTF8Encoding $false
        [System.IO.File]::WriteAllText($Apo.ConfigTxt, $newTxt.TrimEnd() + [Environment]::NewLine, $utf8NoBom)
        return [pscustomobject]@{ Ok = $true; Detail = "Removed WinEQ hook (backup: $bak)" }
    } catch {
        return [pscustomobject]@{ Ok = $false; Detail = "Unhook failed: $($_.Exception.Message)" }
    }
}

function Write-WeqLiveConfig {
    param(
        [Parameter(Mandatory)]$Paths,
        [Parameter(Mandatory)][string]$Text
    )
    $dir = Split-Path -Parent $Paths.EqFile
    if (-not (Test-Path -LiteralPath $dir)) {
        New-Item -ItemType Directory -Path $dir -Force | Out-Null
    }
    $utf8NoBom = New-Object System.Text.UTF8Encoding $false
    [System.IO.File]::WriteAllText($Paths.EqFile, $Text.TrimEnd() + [Environment]::NewLine, $utf8NoBom)

    $apo = Find-WeqEqualizerApo
    if ($apo.Found -and $apo.ConfigDir -and (Test-Path -LiteralPath $apo.ConfigDir)) {
        $copy = Join-Path $apo.ConfigDir 'WinEQ.txt'
        try {
            [System.IO.File]::WriteAllText($copy, $Text.TrimEnd() + [Environment]::NewLine, $utf8NoBom)
        } catch { }
    }
    return $Paths.EqFile
}

function Start-WeqApoDeviceSelector {
    $apo = Find-WeqEqualizerApo
    if (-not $apo.Found -or -not (Test-Path -LiteralPath $apo.DeviceSelector)) {
        return [pscustomobject]@{ Ok = $false; Detail = 'Device Selector not found. Install Equalizer APO first.' }
    }
    try {
        Start-Process -FilePath $apo.DeviceSelector
        return [pscustomobject]@{ Ok = $true; Detail = 'Opened Equalizer APO Device Selector. Tick your speakers/headphones, then OK.' }
    } catch {
        return [pscustomobject]@{ Ok = $false; Detail = $_.Exception.Message }
    }
}

function Start-WeqApoDownloadPage {
    Start-Process 'https://sourceforge.net/projects/equalizerapo/'
}

function Install-WeqApoEngine {
    param([Parameter(Mandatory)]$Paths)
    $url = Get-WeqApoDownloadUrl
    $leaf = Split-Path -Leaf ([Uri]$url).AbsolutePath
    if (-not $leaf) { $leaf = 'EqualizerAPO-setup.exe' }
    $dest = Join-Path $Paths.VendorDir $leaf
    try {
        Invoke-WebRequest -Uri $url -OutFile $dest -UseBasicParsing -TimeoutSec 120
    } catch {
        return [pscustomobject]@{ Ok = $false; Detail = "Download failed: $($_.Exception.Message)"; Path = $null }
    }
    if (-not (Test-Path -LiteralPath $dest) -or ((Get-Item -LiteralPath $dest).Length -lt 100000)) {
        return [pscustomobject]@{ Ok = $false; Detail = 'Download looked too small / incomplete.'; Path = $dest }
    }
    try {
        Start-Process -FilePath $dest
        return [pscustomobject]@{
            Ok     = $true
            Detail = "Installer launched ($leaf). Tick your playback device in Device Selector. Audio may restart."
            Path   = $dest
        }
    } catch {
        return [pscustomobject]@{ Ok = $false; Detail = "Could not start installer: $($_.Exception.Message)"; Path = $dest }
    }
}
