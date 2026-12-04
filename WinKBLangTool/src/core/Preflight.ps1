function Get-WinKBLangIsAdmin {
    try {
        $id = [Security.Principal.WindowsIdentity]::GetCurrent()
        $p = New-Object Security.Principal.WindowsPrincipal($id)
        return $p.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
    } catch {
        return $false
    }
}

function Invoke-WinKBLangPreflight {
    param([string]$Root = $null)

    $checks = New-Object System.Collections.Generic.List[object]

    function Add-Check([string]$Name, [string]$Status, [string]$Detail) {
        $checks.Add([pscustomobject]@{ Name = $Name; Status = $Status; Detail = $Detail }) | Out-Null
    }

    # OS
    $osOk = $true
    $osDetail = [string]$PSVersionTable.OS
    $build = 0
    try {
        $cv = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' -ErrorAction Stop
        $product = $cv.ProductName
        $build = [int]$cv.CurrentBuildNumber
        $display = if ($cv.DisplayVersion) { $cv.DisplayVersion } else { $cv.ReleaseId }
        $friendly = if ($build -ge 22000) { 'Windows 11' } else { $product }
        $osDetail = "$friendly $display (build $build) - ProductName: $product"
        if ($build -lt 22000) {
            $osOk = $false
            $osDetail += ' - this tool targets Windows 11 (build 22000+).'
        }
    } catch {
        $osDetail = "Could not read OS version: $($_.Exception.Message)"
        $osOk = $false
    }
    Add-Check 'OperatingSystem' $(if ($osOk) { 'Pass' } else { 'Fail' }) $osDetail

    # PowerShell
    $psMajor = [int]$PSVersionTable.PSVersion.Major
    $psOk = $psMajor -ge 5
    Add-Check 'PowerShell' $(if ($psOk) { 'Pass' } else { 'Fail' }) "PowerShell $($PSVersionTable.PSVersion) (need 5.1+)"

    # Host process (powershell.exe vs pwsh)
    $hostName = try { $Host.Name } catch { '?' }
    Add-Check 'Host' 'Pass' "Host=$hostName PID=$PID Edition=$($PSVersionTable.PSEdition)"

    # Admin
    $isAdmin = Get-WinKBLangIsAdmin
    Add-Check 'Administrator' $(if ($isAdmin) { 'Pass' } else { 'Warn' }) $(
        if ($isAdmin) { 'Running elevated' }
        else { 'Not elevated - use [Admin] Run as Admin for full elevation; child UAC does not elevate this window' }
    )

    # Execution policy (process may be Bypass via run.bat)
    try {
        $pol = Get-ExecutionPolicy -List | ForEach-Object { "$($_.Scope)=$($_.ExecutionPolicy)" }
        $procPol = Get-ExecutionPolicy -Scope Process -ErrorAction SilentlyContinue
        $polStatus = 'Pass'
        $polDetail = ($pol -join '; ')
        if ($procPol -eq 'Restricted') {
            $polStatus = 'Warn'
            $polDetail += ' - Process is Restricted; use run.bat (Bypass) or unblock scripts'
        }
        Add-Check 'ExecutionPolicy' $polStatus $polDetail
    } catch {
        Add-Check 'ExecutionPolicy' 'Warn' $_.Exception.Message
    }

    # Language API
    $apiOk = $true
    $apiDetail = 'Get/Set/New-WinUserLanguageList available'
    try {
        $null = Get-Command Get-WinUserLanguageList -ErrorAction Stop
        $null = Get-Command Set-WinUserLanguageList -ErrorAction Stop
        $null = Get-Command New-WinUserLanguageList -ErrorAction Stop
        $ll = Get-WinUserLanguageList
        $tipN = 0
        foreach ($x in $ll) { $tipN += @($x.InputMethodTips).Count }
        $apiDetail += " - current tips count=$tipN"
        if ($tipN -gt 1) {
            Add-Check 'LanguageApi' 'Pass' $apiDetail
            Add-Check 'MultiLayout' 'Warn' "Multiple input methods active ($tipN) - tray switcher will show until purged/locked"
        } else {
            Add-Check 'LanguageApi' 'Pass' $apiDetail
        }
    } catch {
        $apiOk = $false
        Add-Check 'LanguageApi' 'Fail' "Language list API not usable: $($_.Exception.Message)"
    }

    # International module
    try {
        $mod = Get-Module Microsoft.PowerShell.International -ListAvailable -ErrorAction SilentlyContinue
        if ($mod) { Add-Check 'InternationalModule' 'Pass' "Microsoft.PowerShell.International present" }
        else { Add-Check 'InternationalModule' 'Warn' 'International module not listed (cmdlets may still work)' }
    } catch {
        Add-Check 'InternationalModule' 'Warn' $_.Exception.Message
    }

    # WinForms
    $formsOk = $true
    try {
        Add-Type -AssemblyName System.Windows.Forms -ErrorAction Stop
        Add-Type -AssemblyName System.Drawing -ErrorAction Stop
        Add-Check 'WinForms' 'Pass' 'System.Windows.Forms loadable'
    } catch {
        $formsOk = $false
        Add-Check 'WinForms' 'Fail' "WinForms not available: $($_.Exception.Message)"
    }

    # Tool folder writable
    if ($Root) {
        try {
            $testFile = Join-Path $Root ('.wkl-write-test-{0}.tmp' -f [guid]::NewGuid().ToString('N'))
            'ok' | Set-Content -LiteralPath $testFile -Encoding ASCII -ErrorAction Stop
            Remove-Item -LiteralPath $testFile -Force -ErrorAction SilentlyContinue
            $bak = Join-Path $Root 'backups'
            if (-not (Test-Path $bak)) { New-Item -ItemType Directory -Path $bak -Force | Out-Null }
            Add-Check 'ToolFolderWrite' 'Pass' "Writable: $Root (last-apply + backups)"
        } catch {
            Add-Check 'ToolFolderWrite' 'Fail' "Cannot write tool folder: $($_.Exception.Message)"
        }
    }

    # last-apply presence
    if ($Root) {
        $la = Join-Path $Root 'last-apply.txt'
        if (Test-Path -LiteralPath $la) {
            try {
                $item = Get-Item -LiteralPath $la
                Add-Check 'LastApplyFile' 'Pass' "Found last-apply.txt (modified $($item.LastWriteTime))"
            } catch {
                Add-Check 'LastApplyFile' 'Warn' 'last-apply.txt exists but unreadable'
            }
        } else {
            Add-Check 'LastApplyFile' 'Pass' 'No last-apply.txt yet (first run OK)'
        }
    }

    # .DEFAULT preload readable
    try {
        $dp = Get-ItemProperty 'Registry::HKEY_USERS\.DEFAULT\Keyboard Layout\Preload' -ErrorAction Stop
        $vals = @($dp.PSObject.Properties | Where-Object { $_.Name -match '^\d+$' } | ForEach-Object { $_.Value })
        $status = 'Pass'
        $detail = ".DEFAULT Preload: $($vals -join ', ')"
        if ($vals -match '0409' -or $vals -match 'd0010409') {
            $status = 'Warn'
            $detail += ' - contains US/login ghosts; enable Fix .DEFAULT + Admin'
        }
        Add-Check 'DefaultPreload' $status $detail
    } catch {
        Add-Check 'DefaultPreload' 'Warn' "Cannot read .DEFAULT Preload: $($_.Exception.Message)"
    }

    # Default ghost KLID for current primary language
    try {
        $langs = @(Get-WinUserLanguageList)
        if ($langs.Count -gt 0) {
            $tag = $langs[0].LanguageTag
            $def = Get-WinKBLangDefaultKeyboardLayoutId -LanguageTag $tag
            $name = Get-WinKBLangLayoutName -KeyboardLayoutId $def
            Add-Check 'GhostDefaultMap' 'Pass' "Primary $tag default keyboard=$def ($name) - used by ghost cycle"
        } else {
            Add-Check 'GhostDefaultMap' 'Warn' 'No languages in list - ghost cycle needs a primary language'
        }
    } catch {
        Add-Check 'GhostDefaultMap' 'Warn' "Could not resolve ghost default: $($_.Exception.Message)"
    }

    # Input processes
    $ti = Get-Process -Name 'TextInputHost' -ErrorAction SilentlyContinue
    $ct = Get-Process -Name 'ctfmon' -ErrorAction SilentlyContinue
    Add-Check 'InputProcesses' 'Pass' "TextInputHost=$(if($ti){'running'}else{'not running'}) ctfmon=$(if($ct){'running'}else{'not running'})"

    # Input indicator
    try {
        $vis = Get-WinKBLangInputIndicatorVisible
        Add-Check 'InputIndicator' $(if ($vis) { 'Warn' } else { 'Pass' }) $(
            if ($vis) { 'Input indicator set visible (tray language badge may show)' }
            else { 'Input indicator set hidden' }
        )
    } catch {
        Add-Check 'InputIndicator' 'Warn' $_.Exception.Message
    }

    # Temp folder for UAC helper scripts
    try {
        $tf = Join-Path $env:TEMP ('wkl-preflight-{0}.tmp' -f [guid]::NewGuid().ToString('N'))
        'x' | Set-Content $tf -ErrorAction Stop
        Remove-Item $tf -Force -ErrorAction SilentlyContinue
        Add-Check 'TempWrite' 'Pass' "TEMP writable: $env:TEMP"
    } catch {
        Add-Check 'TempWrite' 'Warn' "TEMP not writable - elevated .DEFAULT helper may fail: $($_.Exception.Message)"
    }

    # Not SYSTEM
    try {
        $who = [Security.Principal.WindowsIdentity]::GetCurrent().Name
        if ($who -match 'SYSTEM$') {
            Add-Check 'UserContext' 'Fail' "Running as $who - use an interactive user session"
        } else {
            Add-Check 'UserContext' 'Pass' "User=$who"
        }
    } catch {
        Add-Check 'UserContext' 'Warn' $_.Exception.Message
    }

    $blocking = @($checks | Where-Object { $_.Status -eq 'Fail' })
    return [pscustomobject]@{
        Checks   = $checks
        CanRun   = ($blocking.Count -eq 0)
        IsAdmin  = $isAdmin
        Blocking = $blocking
        Build    = $build
    }
}
