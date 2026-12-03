function Invoke-KeyPopPreflight {
    param($Strings)
    $checks = @()

    $os = [Environment]::OSVersion.Version
    if ($os.Major -ge 10) {
        $win = "Windows {0}.{1} build {2}" -f $os.Major, $os.Minor, $os.Build
        $checks += [pscustomobject]@{ Name = 'Windows'; Level = 'Pass'; Detail = $win }
    } else {
        $checks += [pscustomobject]@{ Name = 'Windows'; Level = 'Fail'; Detail = [string]$Strings.PfOsOld }
    }

    if ($PSVersionTable.PSVersion.Major -ge 5) {
        $ps = "Windows PowerShell {0}" -f $PSVersionTable.PSVersion
        $checks += [pscustomobject]@{ Name = 'PowerShell'; Level = 'Pass'; Detail = $ps }
    } else {
        $checks += [pscustomobject]@{ Name = 'PowerShell'; Level = 'Fail'; Detail = [string]$Strings.PfPsOld }
    }

    if ('System.Windows.Forms.Form' -as [type]) {
        $checks += [pscustomobject]@{ Name = 'WinForms'; Level = 'Pass'; Detail = [string]$Strings.PfWinForms }
    } else {
        $checks += [pscustomobject]@{ Name = 'WinForms'; Level = 'Fail'; Detail = [string]$Strings.PfWinFormsFail }
    }

    $hookOk = $false
    try {
        $null = [KeyPop.Native]::GetAsyncKeyState(0x41)
        $hookOk = $true
    } catch { }
    if ($hookOk) {
        $checks += [pscustomobject]@{ Name = 'KeyRead'; Level = 'Pass'; Detail = [string]$Strings.PfKeyRead }
    } else {
        $checks += [pscustomobject]@{ Name = 'KeyRead'; Level = 'Fail'; Detail = [string]$Strings.PfKeyReadFail }
    }

    if ([Environment]::UserInteractive) {
        $checks += [pscustomobject]@{ Name = 'Session'; Level = 'Pass'; Detail = [string]$Strings.PfSession }
    } else {
        $checks += [pscustomobject]@{ Name = 'Session'; Level = 'Fail'; Detail = [string]$Strings.PfSessionFail }
    }

    $checks += [pscustomobject]@{ Name = 'Admin'; Level = 'Pass'; Detail = [string]$Strings.PfAdmin }
    $checks += [pscustomobject]@{ Name = 'Secrets'; Level = 'Warn'; Detail = [string]$Strings.PfSecrets }
    $checks += [pscustomobject]@{ Name = 'KeyLog'; Level = 'Warn'; Detail = [string]$Strings.PfKeyLog }
    $checks += [pscustomobject]@{ Name = 'Fullscreen'; Level = 'Warn'; Detail = [string]$Strings.PfFullscreen }

    $fail = @($checks | Where-Object { $_.Level -eq 'Fail' }).Count
    $warn = @($checks | Where-Object { $_.Level -eq 'Warn' }).Count
    $can = ($fail -eq 0)
    if ($can -and $warn -eq 0) {
        $summary = $Strings.PfOk -f @($checks).Count
    } elseif ($can) {
        $summary = $Strings.PfWarn -f @($checks).Count, $warn
    } else {
        $summary = $Strings.PfFail -f $fail
    }

    [pscustomobject]@{
        CanRun  = $can
        Summary = [string]$summary
        Checks  = @($checks)
    }
}
