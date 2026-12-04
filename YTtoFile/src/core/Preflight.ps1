function Invoke-YtToFilePreflight {
    param(
        [Parameter(Mandatory)]$Paths,
        [switch]$Quiet
    )

    $checks = New-Object System.Collections.Generic.List[object]

    # OS
    $osOk = $true
    $osDetail = [System.Environment]::OSVersion.VersionString
    try {
        if (-not ($env:OS -eq 'Windows_NT')) {
            $osOk = $false
            $osDetail = 'Windows only'
        }
    } catch {}
    $checks.Add([pscustomobject]@{
            Name = 'OS'; Status = $(if ($osOk) { 'Pass' } else { 'Fail' }); Detail = $osDetail
        })

    # PowerShell
    $psVer = $PSVersionTable.PSVersion.ToString()
    $psOk = $PSVersionTable.PSVersion.Major -ge 5
    $checks.Add([pscustomobject]@{
            Name = 'PowerShell'; Status = $(if ($psOk) { 'Pass' } else { 'Fail' }); Detail = "v$psVer"
        })

    # Write access to tool folder
    $writeOk = $true
    $writeDetail = "Tool folder writable: $($Paths.Root)"
    try {
        $probe = Join-Path $Paths.Temp ("preflight-{0}.tmp" -f [guid]::NewGuid().ToString('N'))
        'ok' | Set-Content -LiteralPath $probe -Encoding UTF8
        Remove-Item -LiteralPath $probe -Force -ErrorAction SilentlyContinue
    } catch {
        $writeOk = $false
        $writeDetail = "Cannot write under tool folder: $($_.Exception.Message)"
    }
    $checks.Add([pscustomobject]@{
            Name = 'Write access'; Status = $(if ($writeOk) { 'Pass' } else { 'Fail' }); Detail = $writeDetail
        })

    # Network (soft)
    $netOk = $true
    $netDetail = 'Outbound HTTPS looks reachable'
    try {
        $r = Invoke-WebRequest -Uri 'https://github.com' -Method Head -UseBasicParsing -TimeoutSec 8
        if ($r.StatusCode -ge 400) { $netOk = $false; $netDetail = "GitHub HEAD status $($r.StatusCode)" }
    } catch {
        $netOk = $false
        $netDetail = "Network check failed: $($_.Exception.Message)"
    }
    $checks.Add([pscustomobject]@{
            Name = 'Network'; Status = $(if ($netOk) { 'Pass' } else { 'Warn' }); Detail = $netDetail
        })

    # yt-dlp (must run --version)
    $yt = Resolve-YtDlpPath -Paths $Paths
    if ($yt) {
        $ver = ''
        $ytRun = $false
        try {
            $ver = (& $yt --version 2>$null | Select-Object -First 1)
            if ($ver) { $ytRun = $true }
        } catch {}
        if ($ytRun) {
            $checks.Add([pscustomobject]@{
                    Name = 'yt-dlp'; Status = 'Pass'; Detail = "$ver @ $yt"
                })
        } else {
            $checks.Add([pscustomobject]@{
                    Name = 'yt-dlp'; Status = 'Fail'; Detail = "Found but failed to run: $yt"
                })
        }
    } else {
        $checks.Add([pscustomobject]@{
                Name = 'yt-dlp'; Status = 'Fail'; Detail = 'Missing. Tools -> Install / repair all deps (vendor\).'
            })
    }

    # ffmpeg (must run -version; needed for MP3 extract + MP4 merge)
    $ff = Resolve-FfmpegPath -Paths $Paths
    if ($ff) {
        $ffVer = ''
        $ffRun = $false
        try {
            $line = & $ff -version 2>$null | Select-Object -First 1
            if ($line) { $ffVer = $line; $ffRun = $true }
        } catch {}
        if ($ffRun) {
            $checks.Add([pscustomobject]@{
                    Name = 'ffmpeg'; Status = 'Pass'; Detail = "$ffVer @ $ff"
                })
        } else {
            $checks.Add([pscustomobject]@{
                    Name = 'ffmpeg'; Status = 'Fail'; Detail = "Found but failed to run: $ff"
                })
        }
    } else {
        $checks.Add([pscustomobject]@{
                Name = 'ffmpeg'; Status = 'Fail'; Detail = 'Missing (needed for MP3 / merge). Tools -> Install / repair all deps.'
            })
    }

    # Deno - yt-dlp EJS / YouTube JS (Warn not Fail: downloads often still work)
    $deno = Resolve-DenoPath -Paths $Paths
    if ($deno) {
        $denoVer = ''
        $denoRun = $false
        try {
            $denoVer = (& $deno --version 2>$null | Select-Object -First 1)
            if ($denoVer) { $denoRun = $true }
        } catch {}
        if ($denoRun) {
            $checks.Add([pscustomobject]@{
                    Name = 'Deno (JS runtime)'; Status = 'Pass'; Detail = "$denoVer @ $deno"
                })
        } else {
            $checks.Add([pscustomobject]@{
                    Name = 'Deno (JS runtime)'; Status = 'Warn'; Detail = "Found but failed to run: $deno"
                })
        }
    } else {
        $checks.Add([pscustomobject]@{
                Name = 'Deno (JS runtime)'
                Status = 'Warn'
                Detail = 'Missing. yt-dlp may skip some YouTube formats. Tools -> Install Deno.'
            })
    }

    # Output folder (create if missing - soft)
    $outOk = $true
    $outDetail = $Paths.Output
    try {
        if (-not (Test-Path -LiteralPath $Paths.Output)) {
            New-Item -ItemType Directory -Path $Paths.Output -Force | Out-Null
        }
        if (-not (Test-Path -LiteralPath $Paths.Output)) {
            $outOk = $false
            $outDetail = "Cannot create: $($Paths.Output)"
        }
    } catch {
        $outOk = $false
        $outDetail = $_.Exception.Message
    }
    $checks.Add([pscustomobject]@{
            Name = 'Output folder'; Status = $(if ($outOk) { 'Pass' } else { 'Fail' }); Detail = $outDetail
        })

    $canRun = -not ($checks | Where-Object { $_.Status -eq 'Fail' })
    $summary = if ($canRun) {
        $warns = @($checks | Where-Object { $_.Status -eq 'Warn' }).Count
        if ($warns -gt 0) { "Ready with $warns warning(s)." } else { 'Ready.' }
    } else {
        $fails = @($checks | Where-Object { $_.Status -eq 'Fail' }).Count
        "Not ready - $fails check(s) failed. Install deps or fix issues."
    }

    return [pscustomobject]@{
        CanRun  = [bool]$canRun
        Summary = $summary
        Checks  = $checks
    }
}
