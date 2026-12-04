function Invoke-WinFormatWingetInstall {
    param(
        [Parameter(Mandatory)][string]$PackageId,
        [string]$LogLine = ''
    )

    if ([string]::IsNullOrWhiteSpace($PackageId)) {
        return [pscustomobject]@{ Ok = $false; Code = -1; Detail = 'No package id' }
    }

    $args = @(
        'install',
        '--id', $PackageId,
        '-e',
        '--accept-package-agreements',
        '--accept-source-agreements',
        '--disable-interactivity',
        '--scope', 'machine'
    )

    $p = Start-Process -FilePath 'winget' -ArgumentList $args -Wait -PassThru -NoNewWindow `
        -RedirectStandardOutput (Join-Path $env:TEMP "winformat-winget-out-$PID.txt") `
        -RedirectStandardError  (Join-Path $env:TEMP "winformat-winget-err-$PID.txt")

    $code = $p.ExitCode
    # 0 = ok, -1978335189 / 0x8A15002B often already installed
    $already = @(-1978335189, -1978335212)
    if ($code -eq 0) {
        return [pscustomobject]@{ Ok = $true; Code = $code; Detail = 'Installed' }
    }
    if ($already -contains $code) {
        return [pscustomobject]@{ Ok = $true; Code = $code; Detail = 'Already installed' }
    }

    $errPath = Join-Path $env:TEMP "winformat-winget-err-$PID.txt"
    $detail = "exit $code"
    if (Test-Path -LiteralPath $errPath) {
        $tail = Get-Content -LiteralPath $errPath -ErrorAction SilentlyContinue | Select-Object -Last 3
        if ($tail) { $detail = ($tail -join ' ') }
    }
    return [pscustomobject]@{ Ok = $false; Code = $code; Detail = $detail }
}

function Install-WinFormatOptionalFeature {
    param([Parameter(Mandatory)][string]$FeatureName)

    try {
        $f = Get-WindowsOptionalFeature -Online -FeatureName $FeatureName -ErrorAction Stop
        if ($f.State -eq 'Enabled') {
            return [pscustomobject]@{ Ok = $true; Detail = 'Already enabled' }
        }
        $r = Enable-WindowsOptionalFeature -Online -FeatureName $FeatureName -All -NoRestart -ErrorAction Stop
        return [pscustomobject]@{ Ok = $true; Detail = "Enabled (RestartNeeded=$($r.RestartNeeded))" }
    } catch {
        # Fallback: capability style on some builds
        try {
            $cap = Get-WindowsCapability -Online | Where-Object { $_.Name -like '*WindowsMediaPlayer*' -or $_.Name -like '*Media.WindowsMediaPlayer*' } | Select-Object -First 1
            if ($cap -and $cap.State -ne 'Installed') {
                Add-WindowsCapability -Online -Name $cap.Name -ErrorAction Stop | Out-Null
                return [pscustomobject]@{ Ok = $true; Detail = "Capability $($cap.Name)" }
            }
            if ($cap -and $cap.State -eq 'Installed') {
                return [pscustomobject]@{ Ok = $true; Detail = 'Capability already installed' }
            }
        } catch {}
        return [pscustomobject]@{ Ok = $false; Detail = $_.Exception.Message }
    }
}

function Install-WinFormatApp {
    param(
        [Parameter(Mandatory)]$App,
        [scriptblock]$OnLog = $null
    )

    $name = $App.Name
    if ($OnLog) { & $OnLog "Install: $name ..." }

    switch ($App.Source) {
        'winget' {
            $ids = @($App.Winget)
            if ($App.AltWinget) { $ids += @($App.AltWinget) }
            foreach ($id in $ids) {
                if ([string]::IsNullOrWhiteSpace($id)) { continue }
                $r = Invoke-WinFormatWingetInstall -PackageId $id
                if ($r.Ok) {
                    if ($OnLog) { & $OnLog "  OK $name ($($r.Detail)) [$id]" }
                    return $r
                }
                if ($OnLog) { & $OnLog "  retry $name with next id (fail: $($r.Detail))" }
            }
            if ($OnLog) { & $OnLog "  FAIL $name" }
            return [pscustomobject]@{ Ok = $false; Detail = 'All winget ids failed' }
        }
        'optional_feature' {
            $r = Install-WinFormatOptionalFeature -FeatureName $App.Feature
            if ($OnLog) {
                if ($r.Ok) { & $OnLog "  OK $name ($($r.Detail))" }
                else { & $OnLog "  FAIL $name ($($r.Detail))" }
            }
            return $r
        }
        'manual' {
            $url = $App.Url
            if ($url) {
                try { Start-Process $url } catch {}
            }
            if ($OnLog) { & $OnLog "  MANUAL $name - opened download page (not winget)" }
            return [pscustomobject]@{ Ok = $true; Detail = 'Manual / opened URL' }
        }
        default {
            if ($OnLog) { & $OnLog "  SKIP $name (unknown source)" }
            return [pscustomobject]@{ Ok = $false; Detail = 'Unknown source' }
        }
    }
}
