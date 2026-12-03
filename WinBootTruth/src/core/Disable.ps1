function Disable-WbtEntry {
    param(
        [Parameter(Mandatory)]$Paths,
        [Parameter(Mandatory)]$Entry,
        [switch]$WhatIf
    )
    if (-not $Entry.CanDisable) {
        return [pscustomobject]@{ Ok = $false; Detail = 'This entry type cannot be auto-disabled. Use How to disable.' }
    }
    $kind = $Entry.Meta.Kind
    if (-not $kind) { $kind = $Entry.Type }

    switch ($kind) {
        'Run' { return Disable-WbtRunEntry -Paths $Paths -Entry $Entry -WhatIf:$WhatIf }
        'RunOnce' { return Disable-WbtRunEntry -Paths $Paths -Entry $Entry -WhatIf:$WhatIf }
        'PolicyRun' { return Disable-WbtRunEntry -Paths $Paths -Entry $Entry -WhatIf:$WhatIf }
        'ExplorerRun' { return Disable-WbtRunEntry -Paths $Paths -Entry $Entry -WhatIf:$WhatIf }
        'StartupFolder' { return Disable-WbtStartupFolderEntry -Paths $Paths -Entry $Entry -WhatIf:$WhatIf }
        'ScheduledTask' { return Disable-WbtTaskEntry -Paths $Paths -Entry $Entry -WhatIf:$WhatIf }
        'Service' { return Disable-WbtServiceEntry -Paths $Paths -Entry $Entry -WhatIf:$WhatIf }
        'Load' { return Disable-WbtLoadEntry -Paths $Paths -Entry $Entry -WhatIf:$WhatIf }
        'IFEO' { return Disable-WbtIfeoEntry -Paths $Paths -Entry $Entry -WhatIf:$WhatIf }
        'LogonScript' { return Disable-WbtLogonScriptEntry -Paths $Paths -Entry $Entry -WhatIf:$WhatIf }
        'UwpStartup' { return Disable-WbtUwpEntry -Paths $Paths -Entry $Entry -WhatIf:$WhatIf }
        default {
            return [pscustomobject]@{ Ok = $false; Detail = "No disable handler for $kind. See How to disable." }
        }
    }
}

function Enable-WbtEntry {
    param(
        [Parameter(Mandatory)]$Paths,
        [Parameter(Mandatory)]$Entry
    )
    $saved = Find-WbtDisabledStateItem -Paths $Paths -Id $Entry.Id
    if (-not $saved) {
        # try native re-enable without our state
        $kind = $Entry.Meta.Kind
        if ($kind -eq 'ScheduledTask') {
            try {
                Enable-ScheduledTask -TaskName $Entry.Meta.TaskName -TaskPath $Entry.Meta.TaskPath -ErrorAction Stop | Out-Null
                return [pscustomobject]@{ Ok = $true; Detail = 'Task enabled' }
            } catch {
                return [pscustomobject]@{ Ok = $false; Detail = $_.Exception.Message }
            }
        }
        if ($kind -eq 'Service') {
            try {
                Set-Service -Name $Entry.Meta.ServiceName -StartupType Automatic -ErrorAction Stop
                return [pscustomobject]@{ Ok = $true; Detail = 'Service set to Automatic' }
            } catch {
                return [pscustomobject]@{ Ok = $false; Detail = $_.Exception.Message }
            }
        }
        return [pscustomobject]@{ Ok = $false; Detail = 'No backup state for this item. Re-enable manually (How to disable).' }
    }

    switch ($saved.Kind) {
        'Run' { return Enable-WbtRunEntry -Paths $Paths -Saved $saved }
        'RunOnce' { return Enable-WbtRunEntry -Paths $Paths -Saved $saved }
        'PolicyRun' { return Enable-WbtRunEntry -Paths $Paths -Saved $saved }
        'ExplorerRun' { return Enable-WbtRunEntry -Paths $Paths -Saved $saved }
        'StartupFolder' { return Enable-WbtStartupFolderEntry -Paths $Paths -Saved $saved }
        'ScheduledTask' { return Enable-WbtTaskEntry -Paths $Paths -Saved $saved }
        'Service' { return Enable-WbtServiceEntry -Paths $Paths -Saved $saved }
        'Load' { return Enable-WbtLoadEntry -Paths $Paths -Saved $saved }
        'IFEO' { return Enable-WbtIfeoEntry -Paths $Paths -Saved $saved }
        'LogonScript' { return Enable-WbtLogonScriptEntry -Paths $Paths -Saved $saved }
        'UwpStartup' { return Enable-WbtUwpEntry -Paths $Paths -Saved $saved }
        default {
            return [pscustomobject]@{ Ok = $false; Detail = "No enable handler for $($saved.Kind)" }
        }
    }
}

function Disable-WbtRunEntry {
    param($Paths, $Entry, [switch]$WhatIf)
    $regPath = $Entry.Meta.RegPath
    $vn = $Entry.Meta.ValueName
    if (-not (Test-Path -LiteralPath $regPath)) {
        return [pscustomobject]@{ Ok = $false; Detail = "Registry path missing: $regPath" }
    }
    try {
        $item = Get-Item -LiteralPath $regPath
        $data = $item.GetValue($vn)
        if ($null -eq $data) {
            return [pscustomobject]@{ Ok = $false; Detail = "Value already gone: $vn" }
        }
        if ($WhatIf) {
            return [pscustomobject]@{ Ok = $true; Detail = "Would remove $regPath :: $vn" }
        }
        $snap = New-WbtBackupSnapshot -Paths $Paths -Label "run_$vn"
        $payload = [pscustomobject]@{
            Id = $Entry.Id; Kind = $Entry.Meta.Kind; RegPath = $regPath; ValueName = $vn
            ValueData = [string]$data; DisabledAt = (Get-Date).ToString('o')
        }
        $payload | ConvertTo-Json | Set-Content (Join-Path $snap 'entry.json') -Encoding UTF8
        Remove-ItemProperty -LiteralPath $regPath -Name $vn -Force -ErrorAction Stop
        Add-WbtDisabledStateItem -Paths $Paths -Item $payload
        return [pscustomobject]@{ Ok = $true; Detail = "Removed Run value '$vn' (backup in backups\)" }
    } catch {
        return [pscustomobject]@{ Ok = $false; Detail = $_.Exception.Message }
    }
}

function Enable-WbtRunEntry {
    param($Paths, $Saved)
    try {
        if (-not (Test-Path -LiteralPath $Saved.RegPath)) {
            New-Item -Path $Saved.RegPath -Force | Out-Null
        }
        Set-ItemProperty -LiteralPath $Saved.RegPath -Name $Saved.ValueName -Value $Saved.ValueData -Force -ErrorAction Stop
        Remove-WbtDisabledStateItem -Paths $Paths -Id $Saved.Id
        return [pscustomobject]@{ Ok = $true; Detail = "Restored Run value '$($Saved.ValueName)'" }
    } catch {
        return [pscustomobject]@{ Ok = $false; Detail = $_.Exception.Message }
    }
}

function Disable-WbtStartupFolderEntry {
    param($Paths, $Entry, [switch]$WhatIf)
    $fp = $Entry.Meta.FilePath
    if (-not (Test-Path -LiteralPath $fp)) {
        return [pscustomobject]@{ Ok = $false; Detail = "File missing: $fp" }
    }
    if ($WhatIf) {
        return [pscustomobject]@{ Ok = $true; Detail = "Would move $fp to backups" }
    }
    try {
        $snap = New-WbtBackupSnapshot -Paths $Paths -Label 'startup_folder'
        $dest = Join-Path $snap ([System.IO.Path]::GetFileName($fp))
        Move-Item -LiteralPath $fp -Destination $dest -Force -ErrorAction Stop
        $payload = [pscustomobject]@{
            Id = $Entry.Id; Kind = 'StartupFolder'; OriginalPath = $fp; BackupPath = $dest
            DisabledAt = (Get-Date).ToString('o')
        }
        $payload | ConvertTo-Json | Set-Content (Join-Path $snap 'entry.json') -Encoding UTF8
        Add-WbtDisabledStateItem -Paths $Paths -Item $payload
        return [pscustomobject]@{ Ok = $true; Detail = "Moved startup item to backups\" }
    } catch {
        return [pscustomobject]@{ Ok = $false; Detail = $_.Exception.Message }
    }
}

function Enable-WbtStartupFolderEntry {
    param($Paths, $Saved)
    try {
        if (-not (Test-Path -LiteralPath $Saved.BackupPath)) {
            return [pscustomobject]@{ Ok = $false; Detail = 'Backup file missing' }
        }
        $dir = [System.IO.Path]::GetDirectoryName($Saved.OriginalPath)
        if (-not (Test-Path -LiteralPath $dir)) {
            New-Item -ItemType Directory -Path $dir -Force | Out-Null
        }
        Move-Item -LiteralPath $Saved.BackupPath -Destination $Saved.OriginalPath -Force -ErrorAction Stop
        Remove-WbtDisabledStateItem -Paths $Paths -Id $Saved.Id
        return [pscustomobject]@{ Ok = $true; Detail = 'Restored Startup folder item' }
    } catch {
        return [pscustomobject]@{ Ok = $false; Detail = $_.Exception.Message }
    }
}

function Disable-WbtTaskEntry {
    param($Paths, $Entry, [switch]$WhatIf)
    if ($WhatIf) {
        return [pscustomobject]@{ Ok = $true; Detail = "Would disable task $($Entry.Meta.TaskPath)$($Entry.Meta.TaskName)" }
    }
    try {
        $snap = New-WbtBackupSnapshot -Paths $Paths -Label 'task'
        $payload = [pscustomobject]@{
            Id = $Entry.Id; Kind = 'ScheduledTask'
            TaskName = $Entry.Meta.TaskName; TaskPath = $Entry.Meta.TaskPath
            PrevState = $Entry.Meta.State
            DisabledAt = (Get-Date).ToString('o')
        }
        try {
            Export-ScheduledTask -TaskName $Entry.Meta.TaskName -TaskPath $Entry.Meta.TaskPath -ErrorAction SilentlyContinue |
                Set-Content (Join-Path $snap 'task.xml') -Encoding UTF8
        } catch {}
        $payload | ConvertTo-Json | Set-Content (Join-Path $snap 'entry.json') -Encoding UTF8
        Disable-ScheduledTask -TaskName $Entry.Meta.TaskName -TaskPath $Entry.Meta.TaskPath -ErrorAction Stop | Out-Null
        Add-WbtDisabledStateItem -Paths $Paths -Item $payload
        return [pscustomobject]@{ Ok = $true; Detail = "Disabled scheduled task '$($Entry.Meta.TaskName)'" }
    } catch {
        return [pscustomobject]@{ Ok = $false; Detail = $_.Exception.Message }
    }
}

function Enable-WbtTaskEntry {
    param($Paths, $Saved)
    try {
        Enable-ScheduledTask -TaskName $Saved.TaskName -TaskPath $Saved.TaskPath -ErrorAction Stop | Out-Null
        Remove-WbtDisabledStateItem -Paths $Paths -Id $Saved.Id
        return [pscustomobject]@{ Ok = $true; Detail = "Enabled task '$($Saved.TaskName)'" }
    } catch {
        return [pscustomobject]@{ Ok = $false; Detail = $_.Exception.Message }
    }
}

function Disable-WbtServiceEntry {
    param($Paths, $Entry, [switch]$WhatIf)
    $name = $Entry.Meta.ServiceName
    if ($WhatIf) {
        return [pscustomobject]@{ Ok = $true; Detail = "Would set service $name to Disabled" }
    }
    try {
        $svc = Get-CimInstance Win32_Service -Filter "Name='$name'" -ErrorAction Stop
        $prev = $svc.StartMode
        $snap = New-WbtBackupSnapshot -Paths $Paths -Label "svc_$name"
        $payload = [pscustomobject]@{
            Id = $Entry.Id; Kind = 'Service'; ServiceName = $name
            PrevStartMode = $prev; DisabledAt = (Get-Date).ToString('o')
        }
        $payload | ConvertTo-Json | Set-Content (Join-Path $snap 'entry.json') -Encoding UTF8
        Set-Service -Name $name -StartupType Disabled -ErrorAction Stop
        Add-WbtDisabledStateItem -Paths $Paths -Item $payload
        return [pscustomobject]@{ Ok = $true; Detail = "Service '$name' set to Disabled (was $prev)" }
    } catch {
        return [pscustomobject]@{ Ok = $false; Detail = $_.Exception.Message }
    }
}

function Enable-WbtServiceEntry {
    param($Paths, $Saved)
    try {
        $mode = $Saved.PrevStartMode
        $st = 'Automatic'
        if ($mode -match 'Manual') { $st = 'Manual' }
        elseif ($mode -match 'Disabled') { $st = 'Automatic' }
        Set-Service -Name $Saved.ServiceName -StartupType $st -ErrorAction Stop
        Remove-WbtDisabledStateItem -Paths $Paths -Id $Saved.Id
        return [pscustomobject]@{ Ok = $true; Detail = "Service '$($Saved.ServiceName)' set to $st" }
    } catch {
        return [pscustomobject]@{ Ok = $false; Detail = $_.Exception.Message }
    }
}

function Disable-WbtLoadEntry {
    param($Paths, $Entry, [switch]$WhatIf)
    $regPath = $Entry.Meta.RegPath
    $vn = 'Load'
    try {
        $item = Get-Item -LiteralPath $regPath
        $data = $item.GetValue($vn)
        if ($null -eq $data) {
            return [pscustomobject]@{ Ok = $false; Detail = 'Load value empty' }
        }
        if ($WhatIf) { return [pscustomobject]@{ Ok = $true; Detail = 'Would clear Load value' } }
        $snap = New-WbtBackupSnapshot -Paths $Paths -Label 'load'
        $payload = [pscustomobject]@{
            Id = $Entry.Id; Kind = 'Load'; RegPath = $regPath; ValueName = $vn
            ValueData = [string]$data; DisabledAt = (Get-Date).ToString('o')
        }
        $payload | ConvertTo-Json | Set-Content (Join-Path $snap 'entry.json') -Encoding UTF8
        Remove-ItemProperty -LiteralPath $regPath -Name $vn -Force -ErrorAction Stop
        Add-WbtDisabledStateItem -Paths $Paths -Item $payload
        return [pscustomobject]@{ Ok = $true; Detail = 'Cleared HKCU Load value' }
    } catch {
        return [pscustomobject]@{ Ok = $false; Detail = $_.Exception.Message }
    }
}

function Enable-WbtLoadEntry {
    param($Paths, $Saved)
    try {
        Set-ItemProperty -LiteralPath $Saved.RegPath -Name $Saved.ValueName -Value $Saved.ValueData -Force
        Remove-WbtDisabledStateItem -Paths $Paths -Id $Saved.Id
        return [pscustomobject]@{ Ok = $true; Detail = 'Restored Load value' }
    } catch {
        return [pscustomobject]@{ Ok = $false; Detail = $_.Exception.Message }
    }
}

function Disable-WbtIfeoEntry {
    param($Paths, $Entry, [switch]$WhatIf)
    $regPath = $Entry.Meta.RegPath
    try {
        $data = (Get-ItemProperty -LiteralPath $regPath).Debugger
        if (-not $data) { return [pscustomobject]@{ Ok = $false; Detail = 'No Debugger value' } }
        if ($WhatIf) { return [pscustomobject]@{ Ok = $true; Detail = 'Would remove IFEO Debugger' } }
        $snap = New-WbtBackupSnapshot -Paths $Paths -Label 'ifeo'
        $payload = [pscustomobject]@{
            Id = $Entry.Id; Kind = 'IFEO'; RegPath = $regPath; ValueName = 'Debugger'
            ValueData = [string]$data; DisabledAt = (Get-Date).ToString('o')
        }
        $payload | ConvertTo-Json | Set-Content (Join-Path $snap 'entry.json') -Encoding UTF8
        Remove-ItemProperty -LiteralPath $regPath -Name Debugger -Force -ErrorAction Stop
        Add-WbtDisabledStateItem -Paths $Paths -Item $payload
        return [pscustomobject]@{ Ok = $true; Detail = 'Removed IFEO Debugger (hijack cleared)' }
    } catch {
        return [pscustomobject]@{ Ok = $false; Detail = $_.Exception.Message }
    }
}

function Enable-WbtIfeoEntry {
    param($Paths, $Saved)
    try {
        Set-ItemProperty -LiteralPath $Saved.RegPath -Name Debugger -Value $Saved.ValueData -Force
        Remove-WbtDisabledStateItem -Paths $Paths -Id $Saved.Id
        return [pscustomobject]@{ Ok = $true; Detail = 'Restored IFEO Debugger' }
    } catch {
        return [pscustomobject]@{ Ok = $false; Detail = $_.Exception.Message }
    }
}

function Disable-WbtLogonScriptEntry {
    param($Paths, $Entry, [switch]$WhatIf)
    $regPath = $Entry.Meta.RegPath
    $vn = $Entry.Meta.ValueName
    try {
        $data = (Get-ItemProperty -LiteralPath $regPath).$vn
        if ($WhatIf) { return [pscustomobject]@{ Ok = $true; Detail = 'Would remove logon script env' } }
        $snap = New-WbtBackupSnapshot -Paths $Paths -Label 'logonscript'
        $payload = [pscustomobject]@{
            Id = $Entry.Id; Kind = 'LogonScript'; RegPath = $regPath; ValueName = $vn
            ValueData = [string]$data; DisabledAt = (Get-Date).ToString('o')
        }
        $payload | ConvertTo-Json | Set-Content (Join-Path $snap 'entry.json') -Encoding UTF8
        Remove-ItemProperty -LiteralPath $regPath -Name $vn -Force -ErrorAction Stop
        Add-WbtDisabledStateItem -Paths $Paths -Item $payload
        return [pscustomobject]@{ Ok = $true; Detail = 'Removed UserInitMprLogonScript' }
    } catch {
        return [pscustomobject]@{ Ok = $false; Detail = $_.Exception.Message }
    }
}

function Enable-WbtLogonScriptEntry {
    param($Paths, $Saved)
    try {
        Set-ItemProperty -LiteralPath $Saved.RegPath -Name $Saved.ValueName -Value $Saved.ValueData -Force
        Remove-WbtDisabledStateItem -Paths $Paths -Id $Saved.Id
        return [pscustomobject]@{ Ok = $true; Detail = 'Restored logon script' }
    } catch {
        return [pscustomobject]@{ Ok = $false; Detail = $_.Exception.Message }
    }
}

function Disable-WbtUwpEntry {
    param($Paths, $Entry, [switch]$WhatIf)
    $regPath = $Entry.Meta.RegPath
    try {
        $prev = (Get-ItemProperty -LiteralPath $regPath -ErrorAction Stop).State
        if ($WhatIf) { return [pscustomobject]@{ Ok = $true; Detail = 'Would set UWP StartupTasks State=0' } }
        $snap = New-WbtBackupSnapshot -Paths $Paths -Label 'uwp'
        $payload = [pscustomobject]@{
            Id = $Entry.Id; Kind = 'UwpStartup'; RegPath = $regPath
            PrevState = $prev; DisabledAt = (Get-Date).ToString('o')
        }
        $payload | ConvertTo-Json | Set-Content (Join-Path $snap 'entry.json') -Encoding UTF8
        Set-ItemProperty -LiteralPath $regPath -Name State -Value 0 -Force -ErrorAction Stop
        Add-WbtDisabledStateItem -Paths $Paths -Item $payload
        return [pscustomobject]@{ Ok = $true; Detail = 'UWP startup task disabled (State=0)' }
    } catch {
        return [pscustomobject]@{ Ok = $false; Detail = $_.Exception.Message }
    }
}

function Enable-WbtUwpEntry {
    param($Paths, $Saved)
    try {
        $st = 2
        if ($null -ne $Saved.PrevState -and [int]$Saved.PrevState -ne 0) { $st = [int]$Saved.PrevState }
        Set-ItemProperty -LiteralPath $Saved.RegPath -Name State -Value $st -Force
        Remove-WbtDisabledStateItem -Paths $Paths -Id $Saved.Id
        return [pscustomobject]@{ Ok = $true; Detail = 'UWP startup task re-enabled' }
    } catch {
        return [pscustomobject]@{ Ok = $false; Detail = $_.Exception.Message }
    }
}
