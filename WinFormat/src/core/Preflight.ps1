function Test-WinFormatAdmin {
    $id = [Security.Principal.WindowsIdentity]::GetCurrent()
    $p = New-Object Security.Principal.WindowsPrincipal($id)
    return $p.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

function Start-WinFormatElevated {
    param([Parameter(Mandatory)][string]$Root)
    $script = Join-Path $Root 'WinFormat.ps1'
    $args = "-NoProfile -ExecutionPolicy Bypass -File `"$script`""
    try {
        Start-Process -FilePath 'powershell.exe' -Verb RunAs -ArgumentList $args | Out-Null
        return $true
    } catch {
        return $false
    }
}

function Invoke-WinFormatPreflight {
    param([Parameter(Mandatory)][string]$Root)

    $checks = New-Object System.Collections.Generic.List[object]
    $canRun = $true

    function Add-Check([string]$Name, [string]$Status, [string]$Detail = '') {
        $checks.Add([pscustomobject]@{ Name = $Name; Status = $Status; Detail = $Detail })
        if ($Status -eq 'Fail') { $script:canRun = $false }
    }

    # OS
    try {
        $os = Get-CimInstance Win32_OperatingSystem -ErrorAction Stop
        $caption = $os.Caption
        if ($caption -match 'Windows 10|Windows 11') {
            Add-Check 'Windows' 'Pass' $caption
        } else {
            Add-Check 'Windows' 'Warn' $caption
        }
    } catch {
        Add-Check 'Windows' 'Fail' $_.Exception.Message
    }

    # PowerShell
    $psVer = $PSVersionTable.PSVersion.ToString()
    if ($PSVersionTable.PSVersion.Major -ge 5) {
        Add-Check 'PowerShell' 'Pass' $psVer
    } else {
        Add-Check 'PowerShell' 'Fail' "Need 5.1+, got $psVer"
    }

    # Admin
    if (Test-WinFormatAdmin) {
        Add-Check 'Administrator' 'Pass' 'Elevated'
    } else {
        Add-Check 'Administrator' 'Fail' 'Not elevated - most tweaks and installs need admin'
        $canRun = $false
    }

    # winget
    $winget = Get-Command winget -ErrorAction SilentlyContinue
    if ($winget) {
        try {
            $wv = & winget --version 2>$null
            Add-Check 'winget' 'Pass' "$wv"
        } catch {
            Add-Check 'winget' 'Warn' 'Found but version check failed'
        }
    } else {
        Add-Check 'winget' 'Fail' 'winget not found - install App Installer from Microsoft Store'
        $canRun = $false
    }

    # Network (best effort)
    try {
        $r = Test-Connection -ComputerName '1.1.1.1' -Count 1 -Quiet -ErrorAction SilentlyContinue
        if ($r) { Add-Check 'Network' 'Pass' 'Reachable' }
        else { Add-Check 'Network' 'Warn' 'Ping failed - installs may fail' }
    } catch {
        Add-Check 'Network' 'Warn' 'Could not test network'
    }

    # Disk free on system drive
    try {
        $sys = $env:SystemDrive
        $drive = Get-PSDrive -Name $sys.TrimEnd(':') -ErrorAction Stop
        $freeGb = [math]::Round($drive.Free / 1GB, 1)
        if ($freeGb -lt 5) {
            Add-Check 'Disk space' 'Fail' "${freeGb} GB free on $sys (need ~5+ GB)"
            $canRun = $false
        } elseif ($freeGb -lt 15) {
            Add-Check 'Disk space' 'Warn' "${freeGb} GB free on $sys"
        } else {
            Add-Check 'Disk space' 'Pass' "${freeGb} GB free on $sys"
        }
    } catch {
        Add-Check 'Disk space' 'Warn' 'Could not read free space'
    }

    # Write access to tool folder
    $logs = Join-Path $Root 'logs'
    try {
        if (-not (Test-Path -LiteralPath $logs)) {
            New-Item -ItemType Directory -Path $logs -Force | Out-Null
        }
        $probe = Join-Path $logs '.write-probe'
        Set-Content -LiteralPath $probe -Value 'ok' -Encoding ASCII
        Remove-Item -LiteralPath $probe -Force -ErrorAction SilentlyContinue
        Add-Check 'Tool folder write' 'Pass' $Root
    } catch {
        Add-Check 'Tool folder write' 'Fail' $_.Exception.Message
        $canRun = $false
    }

    # Laptop / battery warning for Ultimate Performance
    try {
        $chassis = (Get-CimInstance Win32_SystemEnclosure).ChassisTypes
        $laptopTypes = @(8,9,10,11,12,14,18,21,30,31,32)
        $isLaptop = $false
        foreach ($t in @($chassis)) {
            if ($laptopTypes -contains [int]$t) { $isLaptop = $true; break }
        }
        if ($isLaptop) {
            Add-Check 'Device type' 'Warn' 'Laptop detected - Ultimate Performance can hurt battery'
        } else {
            Add-Check 'Device type' 'Pass' 'Desktop / non-laptop chassis'
        }
    } catch {
        Add-Check 'Device type' 'Warn' 'Could not detect chassis'
    }

    return [pscustomobject]@{
        CanRun = $canRun
        Checks = $checks
        IsAdmin = (Test-WinFormatAdmin)
    }
}
