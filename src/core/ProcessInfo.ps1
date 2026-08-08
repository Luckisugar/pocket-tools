function Get-WbtProcessIndex {
    # Map normalized image path -> list of PIDs; also name -> pids
    $byPath = @{}
    $byName = @{}
    $procs = $null
    try {
        $procs = Get-CimInstance Win32_Process -ErrorAction Stop |
            Select-Object ProcessId, Name, ExecutablePath
    } catch {
        $procs = @()
        Get-Process -ErrorAction SilentlyContinue | ForEach-Object {
            $path = $null
            try { $path = $_.Path } catch { $path = $null }
            $procs += [pscustomobject]@{
                ProcessId      = $_.Id
                Name           = $_.ProcessName + '.exe'
                ExecutablePath = $path
            }
        }
    }

    foreach ($p in $procs) {
        if ($p.Name) {
            $nk = [System.IO.Path]::GetFileNameWithoutExtension($p.Name).ToLowerInvariant()
            if (-not $byName.ContainsKey($nk)) {
                $byName[$nk] = New-Object System.Collections.Generic.List[int]
            }
            $byName[$nk].Add([int]$p.ProcessId)
        }
        if ($p.ExecutablePath) {
            $k = $p.ExecutablePath.ToLowerInvariant()
            if (-not $byPath.ContainsKey($k)) {
                $byPath[$k] = New-Object System.Collections.Generic.List[int]
            }
            $byPath[$k].Add([int]$p.ProcessId)
        }
    }
    return [pscustomobject]@{ ByPath = $byPath; ByName = $byName }
}

function Update-WbtRunningStatus {
    param([object[]]$Entries)
    $idx = Get-WbtProcessIndex
    foreach ($e in $Entries) {
        $pids = New-Object System.Collections.Generic.List[int]
        $img = $e.ImagePath
        if ($img) {
            try {
                $img = [Environment]::ExpandEnvironmentVariables($img.Trim('"'))
            } catch {}
            $k = $img.ToLowerInvariant()
            if ($idx.ByPath.ContainsKey($k)) {
                foreach ($id in $idx.ByPath[$k]) { $pids.Add($id) }
            }
        }
        if ($pids.Count -eq 0 -and $img) {
            $base = [System.IO.Path]::GetFileNameWithoutExtension($img)
            if ($base) {
                $nk = $base.ToLowerInvariant()
                if ($idx.ByName.ContainsKey($nk)) {
                    foreach ($id in $idx.ByName[$nk]) { $pids.Add($id) }
                }
            }
        }
        # Steam-like: service name match for services without path match
        if ($pids.Count -eq 0 -and $e.Type -eq 'Service' -and $e.Meta.ServiceName) {
            try {
                $svc = Get-CimInstance Win32_Service -Filter "Name='$($e.Meta.ServiceName)'" -ErrorAction SilentlyContinue
                if ($svc -and $svc.ProcessId -gt 0) { $pids.Add([int]$svc.ProcessId) }
            } catch {}
        }
        $e.Pids = @($pids | Select-Object -Unique)
        $e.Running = ($e.Pids.Count -gt 0)
    }
    return $Entries
}

function Stop-WbtProcesses {
    param(
        [Parameter(Mandatory)][int[]]$ProcessIds,
        [switch]$Force
    )
    $results = New-Object System.Collections.Generic.List[object]
    foreach ($procId in ($ProcessIds | Select-Object -Unique)) {
        if ($procId -le 4) {
            $results.Add([pscustomobject]@{ Pid = $procId; Ok = $false; Detail = 'Protected system PID' })
            continue
        }
        try {
            $p = Get-Process -Id $procId -ErrorAction Stop
            if ($Force) {
                Stop-Process -Id $procId -Force -ErrorAction Stop
            } else {
                Stop-Process -Id $procId -ErrorAction Stop
            }
            $results.Add([pscustomobject]@{ Pid = $procId; Ok = $true; Detail = "Ended $($p.ProcessName)" })
        } catch {
            $results.Add([pscustomobject]@{ Pid = $procId; Ok = $false; Detail = $_.Exception.Message })
        }
    }
    return $results.ToArray()
}
