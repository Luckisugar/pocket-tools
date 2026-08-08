function Test-WbtIsAdmin {
    try {
        $id = [Security.Principal.WindowsIdentity]::GetCurrent()
        $p = New-Object Security.Principal.WindowsPrincipal($id)
        return $p.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
    } catch {
        return $false
    }
}

function Invoke-WbtPreflight {
    param([Parameter(Mandatory)]$Paths)

    $checks = New-Object System.Collections.Generic.List[object]

    $osOk = ($env:OS -eq 'Windows_NT')
    $osDetail = [System.Environment]::OSVersion.VersionString
    try {
        $cv = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' -ErrorAction SilentlyContinue
        if ($cv) {
            $osDetail = "Windows $($cv.DisplayVersion) build $($cv.CurrentBuild).$($cv.UBR) ($($cv.ProductName))"
        }
    } catch {}
    $checks.Add([pscustomobject]@{
            Name = 'OS'; Status = $(if ($osOk) { 'Pass' } else { 'Fail' }); Detail = $osDetail
        })

    $psVer = $PSVersionTable.PSVersion.ToString()
    $psOk = $PSVersionTable.PSVersion.Major -ge 5
    $checks.Add([pscustomobject]@{
            Name = 'PowerShell'; Status = $(if ($psOk) { 'Pass' } else { 'Fail' }); Detail = "v$psVer"
        })

    $writeOk = $true
    $writeDetail = "Tool folder writable: $($Paths.Root)"
    try {
        $probe = Join-Path $Paths.Backups ("preflight-{0}.tmp" -f [guid]::NewGuid().ToString('N'))
        'ok' | Set-Content -LiteralPath $probe -Encoding UTF8
        Remove-Item -LiteralPath $probe -Force -ErrorAction SilentlyContinue
    } catch {
        $writeOk = $false
        $writeDetail = "Cannot write under tool folder: $($_.Exception.Message)"
    }
    $checks.Add([pscustomobject]@{
            Name = 'Write access'; Status = $(if ($writeOk) { 'Pass' } else { 'Fail' }); Detail = $writeDetail
        })

    $isAdmin = Test-WbtIsAdmin
    $adminDetail = if ($isAdmin) {
        'Running elevated - full disable for HKLM / services / system tasks'
    } else {
        'Not elevated - HKCU / user tasks / Startup folder OK; system items may need Run as Administrator'
    }
    $checks.Add([pscustomobject]@{
            Name = 'Admin'; Status = $(if ($isAdmin) { 'Pass' } else { 'Warn' }); Detail = $adminDetail
        })

    $taskOk = $true
    $taskDetail = 'Get-ScheduledTask available'
    try {
        $null = Get-Command Get-ScheduledTask -ErrorAction Stop
    } catch {
        $taskOk = $false
        $taskDetail = 'ScheduledTask module missing - task scan limited'
    }
    $checks.Add([pscustomobject]@{
            Name = 'ScheduledTask API'; Status = $(if ($taskOk) { 'Pass' } else { 'Warn' }); Detail = $taskDetail
        })

    $svcOk = $true
    $svcDetail = 'Service CIM query OK'
    try {
        $null = Get-CimInstance -ClassName Win32_Service -Filter "Name='Themes'" -ErrorAction Stop
    } catch {
        $svcOk = $false
        $svcDetail = "Service query failed: $($_.Exception.Message)"
    }
    $checks.Add([pscustomobject]@{
            Name = 'Services API'; Status = $(if ($svcOk) { 'Pass' } else { 'Warn' }); Detail = $svcDetail
        })

    $fails = @($checks | Where-Object { $_.Status -eq 'Fail' })
    [pscustomobject]@{
        Checks  = $checks
        CanRun  = ($fails.Count -eq 0)
        IsAdmin = $isAdmin
    }
}
