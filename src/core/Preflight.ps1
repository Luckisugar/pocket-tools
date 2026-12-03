function Invoke-WeqPreflight {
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
    $ver = [System.Environment]::OSVersion.Version
    if ($ver.Major -lt 10) { $osOk = $false }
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
        $probe = Join-Path $Paths.StateDir ("preflight-{0}.tmp" -f [guid]::NewGuid().ToString('N'))
        'ok' | Set-Content -LiteralPath $probe -Encoding UTF8
        Remove-Item -LiteralPath $probe -Force -ErrorAction SilentlyContinue
    } catch {
        $writeOk = $false
        $writeDetail = "Cannot write under tool folder: $($_.Exception.Message)"
    }
    $checks.Add([pscustomobject]@{
            Name = 'Write access'; Status = $(if ($writeOk) { 'Pass' } else { 'Fail' }); Detail = $writeDetail
        })

    $isAdmin = Test-WeqIsAdmin
    $adminDetail = if ($isAdmin) {
        'Running elevated - can hook Equalizer APO config.txt'
    } else {
        'Not elevated - sliders work after a one-time hook; Install / first hook need Run as Administrator'
    }
    $checks.Add([pscustomobject]@{
            Name = 'Admin'; Status = $(if ($isAdmin) { 'Pass' } else { 'Warn' }); Detail = $adminDetail
        })

    $svcOk = $false
    $svcDetail = 'Audiosrv not found'
    try {
        $svc = Get-Service -Name 'Audiosrv' -ErrorAction Stop
        $svcOk = ($svc.Status -eq 'Running')
        $svcDetail = "Audiosrv: $($svc.Status)"
    } catch {
        $svcDetail = $_.Exception.Message
    }
    $checks.Add([pscustomobject]@{
            Name = 'Audio service'; Status = $(if ($svcOk) { 'Pass' } else { 'Fail' }); Detail = $svcDetail
        })

    $devs = @(Get-WeqPlaybackDevices)
    $devOk = $devs.Count -gt 0
    $devDetail = if ($devOk) { "$($devs.Count) playback device(s): " + (($devs | Select-Object -ExpandProperty Name) -join ', ') } else { 'No active playback devices' }
    $checks.Add([pscustomobject]@{
            Name = 'Playback devices'; Status = $(if ($devOk) { 'Pass' } else { 'Warn' }); Detail = $devDetail
        })

    $apo = Find-WeqEqualizerApo
    if ($apo.Found) {
        $checks.Add([pscustomobject]@{
                Name = 'Equalizer APO'; Status = 'Pass'; Detail = "Installed: $($apo.InstallDir)"
            })
        $hooked = Test-WeqHooked -Paths $Paths -Apo $apo
        $checks.Add([pscustomobject]@{
                Name   = 'APO hook'
                Status = $(if ($hooked) { 'Pass' } else { 'Warn' })
                Detail = $(if ($hooked) { "config.txt includes $($Paths.EqFile)" } else { 'Not hooked yet - Apply will add Include: WinEQ (needs admin once)' })
            })
    } else {
        $checks.Add([pscustomobject]@{
                Name = 'Equalizer APO'; Status = 'Warn'; Detail = 'Not installed. Windows has no built-in system EQ. Use Install engine (official SourceForge).'
            })
        $checks.Add([pscustomobject]@{
                Name = 'APO hook'; Status = 'Warn'; Detail = 'Skipped - engine missing'
            })
    }

    $fails = @($checks | Where-Object { $_.Status -eq 'Fail' })
    [pscustomobject]@{
        Checks  = $checks
        CanRun  = ($fails.Count -eq 0)
        IsAdmin = $isAdmin
        Apo     = $apo
        Hooked  = $(if ($apo.Found) { Test-WeqHooked -Paths $Paths -Apo $apo } else { $false })
    }
}
