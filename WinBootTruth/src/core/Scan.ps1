function Get-WbtStartupApprovedMap {
    param([string]$RegPath)
    $map = @{}
    if (-not (Test-Path -LiteralPath $RegPath)) { return $map }
    try {
        $props = Get-ItemProperty -LiteralPath $RegPath -ErrorAction Stop
        foreach ($p in $props.PSObject.Properties) {
            if ($p.Name -in @('PSPath', 'PSParentPath', 'PSChildName', 'PSDrive', 'PSProvider')) { continue }
            $bytes = $p.Value
            if ($bytes -is [byte[]] -and $bytes.Length -ge 4) {
                # 02 = enabled, 03 = disabled (Task Manager convention)
                $flag = $bytes[0]
                $map[$p.Name] = if ($flag -eq 3) { 'No' } else { 'Yes' }
            }
        }
    } catch {}
    return $map
}

function Add-WbtRunKeyEntries {
    param(
        [System.Collections.Generic.List[object]]$List,
        [string]$RegPath,
        [string]$HiveLabel,
        [string]$TypeLabel = 'Run',
        [bool]$NeedsAdmin = $false,
        [hashtable]$ApprovedMap = $null
    )
    if (-not (Test-Path -LiteralPath $RegPath)) { return }
    try {
        $item = Get-Item -LiteralPath $RegPath -ErrorAction Stop
        foreach ($vn in $item.GetValueNames()) {
            $data = $item.GetValue($vn)
            if ($null -eq $data) { continue }
            $cmd = [string]$data
            $img = Get-WbtImagePathFromCommand -Command $cmd
            $pub = Get-WbtFilePublisher -Path $img
            $enabled = 'Yes'
            if ($ApprovedMap -and $ApprovedMap.ContainsKey($vn)) {
                $enabled = $ApprovedMap[$vn]
            }
            $isSys = Test-WbtIsSystemEntry -Publisher $pub -ImagePath $img -Command $cmd -Name $vn -Type $TypeLabel
            $List.Add((New-WbtEntry `
                        -Name $vn `
                        -Type $TypeLabel `
                        -Command $cmd `
                        -ImagePath $img `
                        -Publisher $pub `
                        -Location $RegPath `
                        -Enabled $enabled `
                        -IsSystem $isSys `
                        -CanDisable $true `
                        -NeedsAdmin $NeedsAdmin `
                        -TeachKey 'Run' `
                        -Meta @{ Hive = $HiveLabel; ValueName = $vn; RegPath = $RegPath; Kind = 'Run' }))
        }
    } catch {}
}

function Add-WbtStartupFolderEntries {
    param([System.Collections.Generic.List[object]]$List)
    $folders = @(
        [pscustomobject]@{ Path = [Environment]::GetFolderPath('Startup'); Label = 'User Startup folder'; NeedsAdmin = $false },
        [pscustomobject]@{ Path = [Environment]::GetFolderPath('CommonStartup'); Label = 'Common Startup folder'; NeedsAdmin = $true }
    )
    foreach ($f in $folders) {
        if (-not $f.Path -or -not (Test-Path -LiteralPath $f.Path)) { continue }
        Get-ChildItem -LiteralPath $f.Path -Force -ErrorAction SilentlyContinue | ForEach-Object {
            if ($_.Name -eq 'desktop.ini') { return }
            $cmd = $_.FullName
            $img = $cmd
            $target = ''
            if ($_.Extension -match '\.lnk$') {
                try {
                    $sh = New-Object -ComObject WScript.Shell
                    $lnk = $sh.CreateShortcut($_.FullName)
                    $target = $lnk.TargetPath
                    $args = $lnk.Arguments
                    if ($target) {
                        $cmd = if ($args) { "`"$target`" $args" } else { $target }
                        $img = $target
                    }
                } catch {}
            }
            $pub = Get-WbtFilePublisher -Path $img
            $isSys = Test-WbtIsSystemEntry -Publisher $pub -ImagePath $img -Command $cmd -Name $_.BaseName -Type 'StartupFolder'
            $List.Add((New-WbtEntry `
                        -Name $_.BaseName `
                        -Type 'StartupFolder' `
                        -Command $cmd `
                        -ImagePath $img `
                        -Publisher $pub `
                        -Location $f.Path `
                        -Enabled 'Yes' `
                        -IsSystem $isSys `
                        -CanDisable $true `
                        -NeedsAdmin $f.NeedsAdmin `
                        -TeachKey 'StartupFolder' `
                        -Meta @{ FilePath = $_.FullName; Kind = 'StartupFolder' }))
        }
    }
}

function Add-WbtScheduledTaskEntries {
    param([System.Collections.Generic.List[object]]$List)
    try {
        $tasks = Get-ScheduledTask -ErrorAction Stop
    } catch {
        return
    }
    foreach ($t in $tasks) {
        try {
            $info = $null
            try { $info = Get-ScheduledTaskInfo -TaskName $t.TaskName -TaskPath $t.TaskPath -ErrorAction SilentlyContinue } catch {}

            $triggers = @($t.Triggers)
            $isLogonBoot = $false
            foreach ($tr in $triggers) {
                $tt = $tr.CimClass.CimClassName
                if ($tt -match 'Logon|Boot|SessionState') { $isLogonBoot = $true; break }
                # Some COM wrappers expose TriggerType
                if ($tr.PSObject.Properties['Enabled'] -and $tr.Enabled -eq $false) { continue }
            }
            # Also include tasks with no explicit trigger type match but AtLogon settings via settings
            if (-not $isLogonBoot -and $triggers.Count -gt 0) {
                foreach ($tr in $triggers) {
                    $s = "$($tr)"
                    if ($s -match 'AtLogon|AtStartup|SessionStateChange|BootTrigger|LogonTrigger') { $isLogonBoot = $true; break }
                }
            }
            # Fallback: include Ready/Running tasks under \Microsoft that are known user-facing is still noise
            # Only keep logon/boot related; skip pure calendar tasks
            if (-not $isLogonBoot) {
                # Check Settings.DisallowStartIfOnBatteries etc - use XML parse light
                try {
                    $xml = [xml]$t.Xml
                    $tts = $xml.Task.Triggers
                    if ($tts) {
                        $xmlText = $tts.OuterXml
                        if ($xmlText -match 'LogonTrigger|BootTrigger|SessionStateChangeTrigger') {
                            $isLogonBoot = $true
                        }
                    }
                } catch {}
            }
            if (-not $isLogonBoot) { continue }

            $actions = @($t.Actions)
            $cmdParts = @()
            $img = ''
            foreach ($a in $actions) {
                if ($a.Execute) {
                    $ex = $a.Execute
                    $ar = $a.Arguments
                    $line = if ($ar) { "`"$ex`" $ar" } else { $ex }
                    $cmdParts += $line
                    if (-not $img) { $img = Get-WbtImagePathFromCommand -Command $ex }
                }
            }
            $cmd = $cmdParts -join ' | '
            $pub = Get-WbtFilePublisher -Path $img
            $enabled = if ($t.State -eq 'Disabled') { 'No' } else { 'Yes' }
            $fullPath = ($t.TaskPath.TrimEnd('\') + '\' + $t.TaskName)
            $isSys = $false
            if ($t.TaskPath -match '\\Microsoft\\') { $isSys = $true }
            elseif (Test-WbtIsSystemEntry -Publisher $pub -ImagePath $img -Command $cmd -Name $t.TaskName -Type 'ScheduledTask') { $isSys = $true }

            $List.Add((New-WbtEntry `
                        -Name $t.TaskName `
                        -Type 'ScheduledTask' `
                        -Command $cmd `
                        -ImagePath $img `
                        -Publisher $pub `
                        -Location $fullPath `
                        -Enabled $enabled `
                        -IsSystem $isSys `
                        -CanDisable $true `
                        -NeedsAdmin ($t.TaskPath -match '\\Microsoft\\' -or $t.Principal.UserId -match 'SYSTEM|LOCAL SERVICE|NETWORK SERVICE') `
                        -TeachKey 'ScheduledTask' `
                        -Meta @{ TaskName = $t.TaskName; TaskPath = $t.TaskPath; Kind = 'ScheduledTask'; State = [string]$t.State }))
        } catch {}
    }
}

function Add-WbtServiceEntries {
    param([System.Collections.Generic.List[object]]$List)
    try {
        $svcs = Get-CimInstance -ClassName Win32_Service -ErrorAction Stop |
            Where-Object { $_.StartMode -in @('Auto', 'Automatic') -or $_.DelayedAutoStart }
    } catch {
        try {
            $svcs = Get-Service | Where-Object { $_.StartType -in @('Automatic', 'AutomaticDelayedStart') }
            foreach ($s in $svcs) {
                $List.Add((New-WbtEntry `
                            -Name $s.Name `
                            -Type 'Service' `
                            -Command $s.DisplayName `
                            -Location "Service: $($s.Name)" `
                            -Enabled $(if ($s.StartType -eq 'Disabled') { 'No' } else { 'Yes' }) `
                            -IsSystem $true `
                            -CanDisable $true `
                            -NeedsAdmin $true `
                            -TeachKey 'Service' `
                            -Meta @{ ServiceName = $s.Name; Kind = 'Service' }))
            }
            return
        } catch { return }
    }
    foreach ($s in $svcs) {
        $img = ''
        if ($s.PathName) {
            $img = Get-WbtImagePathFromCommand -Command $s.PathName
        }
        $pub = Get-WbtFilePublisher -Path $img
        $isSys = Test-WbtIsSystemEntry -Publisher $pub -ImagePath $img -Command $s.PathName -Name $s.Name -Type 'Service'
        if (-not $isSys -and $img -match '(?i)\\Windows\\') { $isSys = $true }
        # Third-party services under Program Files stay non-system
        if ($img -match '(?i)\\Program Files' -and $pub -notmatch '(?i)^Microsoft') { $isSys = $false }

        $enabled = if ($s.StartMode -eq 'Disabled') { 'No' } else { 'Yes' }
        $List.Add((New-WbtEntry `
                    -Name $(if ($s.DisplayName) { $s.DisplayName } else { $s.Name }) `
                    -Type 'Service' `
                    -Command $s.PathName `
                    -ImagePath $img `
                    -Publisher $pub `
                    -Location "Service: $($s.Name)" `
                    -Enabled $enabled `
                    -IsSystem $isSys `
                    -CanDisable $true `
                    -NeedsAdmin $true `
                    -TeachKey 'Service' `
                    -Meta @{ ServiceName = $s.Name; StartMode = $s.StartMode; Kind = 'Service' }))
    }
}

function Add-WbtWinlogonEntries {
    param([System.Collections.Generic.List[object]]$List)
    $path = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Winlogon'
    if (-not (Test-Path -LiteralPath $path)) { return }
    foreach ($vn in @('Userinit', 'Shell', 'VmApplet')) {
        try {
            $item = Get-Item -LiteralPath $path
            $data = $item.GetValue($vn)
            if (-not $data) { continue }
            $cmd = [string]$data
            $img = Get-WbtImagePathFromCommand -Command ($cmd -split ',')[0]
            $pub = Get-WbtFilePublisher -Path $img
            $List.Add((New-WbtEntry `
                        -Name $vn `
                        -Type 'Winlogon' `
                        -Command $cmd `
                        -ImagePath $img `
                        -Publisher $pub `
                        -Location $path `
                        -Enabled 'Yes' `
                        -IsSystem $true `
                        -CanDisable $false `
                        -NeedsAdmin $true `
                        -TeachKey 'Winlogon' `
                        -Meta @{ ValueName = $vn; RegPath = $path; Kind = 'Winlogon' }))
        } catch {}
    }
}

function Add-WbtExplorerRunEntries {
    param([System.Collections.Generic.List[object]]$List)
    $keys = @(
        @{ Path = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Explorer\Run'; Admin = $true },
        @{ Path = 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Explorer\Run'; Admin = $false },
        @{ Path = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\Run'; Admin = $true },
        @{ Path = 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\Run'; Admin = $false }
    )
    foreach ($k in $keys) {
        Add-WbtRunKeyEntries -List $List -RegPath $k.Path -HiveLabel 'ExplorerRun' -TypeLabel 'ExplorerRun' -NeedsAdmin $k.Admin
    }
}

function Add-WbtLoadKeyEntries {
    param([System.Collections.Generic.List[object]]$List)
    $path = 'HKCU:\Software\Microsoft\Windows NT\CurrentVersion\Windows'
    if (-not (Test-Path -LiteralPath $path)) { return }
    try {
        $item = Get-Item -LiteralPath $path
        $load = $item.GetValue('Load')
        if ($load) {
            $cmd = [string]$load
            $img = Get-WbtImagePathFromCommand -Command $cmd
            $pub = Get-WbtFilePublisher -Path $img
            $isSys = Test-WbtIsSystemEntry -Publisher $pub -ImagePath $img -Command $cmd -Name 'Load' -Type 'Load'
            $List.Add((New-WbtEntry `
                        -Name 'Load' `
                        -Type 'Load' `
                        -Command $cmd `
                        -ImagePath $img `
                        -Publisher $pub `
                        -Location $path `
                        -Enabled 'Yes' `
                        -IsSystem $isSys `
                        -CanDisable $true `
                        -NeedsAdmin $false `
                        -TeachKey 'Load' `
                        -Meta @{ ValueName = 'Load'; RegPath = $path; Kind = 'Load' }))
        }
    } catch {}
}

function Add-WbtAppInitEntries {
    param([System.Collections.Generic.List[object]]$List)
    $paths = @(
        'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Windows',
        'HKLM:\SOFTWARE\Wow6432Node\Microsoft\Windows NT\CurrentVersion\Windows'
    )
    foreach ($path in $paths) {
        if (-not (Test-Path -LiteralPath $path)) { continue }
        try {
            $item = Get-Item -LiteralPath $path
            $dlls = $item.GetValue('AppInit_DLLs')
            if ($dlls -and "$dlls".Trim()) {
                $List.Add((New-WbtEntry `
                            -Name 'AppInit_DLLs' `
                            -Type 'AppInit' `
                            -Command [string]$dlls `
                            -Location $path `
                            -Enabled 'Yes' `
                            -IsSystem $false `
                            -CanDisable $false `
                            -NeedsAdmin $true `
                            -TeachKey 'AppInit' `
                            -Meta @{ RegPath = $path; Kind = 'AppInit' }))
            }
        } catch {}
    }
}

function Add-WbtIfeoDebuggerEntries {
    param([System.Collections.Generic.List[object]]$List)
    $root = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Image File Execution Options'
    if (-not (Test-Path -LiteralPath $root)) { return }
    Get-ChildItem -LiteralPath $root -ErrorAction SilentlyContinue | ForEach-Object {
        try {
            $dbg = (Get-ItemProperty -LiteralPath $_.PSPath -ErrorAction SilentlyContinue).Debugger
            if ($dbg) {
                $img = Get-WbtImagePathFromCommand -Command $dbg
                $pub = Get-WbtFilePublisher -Path $img
                $List.Add((New-WbtEntry `
                            -Name $_.PSChildName `
                            -Type 'IFEO' `
                            -Command [string]$dbg `
                            -ImagePath $img `
                            -Publisher $pub `
                            -Location $_.PSPath `
                            -Enabled 'Yes' `
                            -IsSystem $false `
                            -CanDisable $true `
                            -NeedsAdmin $true `
                            -TeachKey 'IFEO' `
                            -Meta @{ RegPath = $_.PSPath; ValueName = 'Debugger'; Kind = 'IFEO' }))
            }
        } catch {}
    }
}

function Add-WbtActiveSetupEntries {
    param([System.Collections.Generic.List[object]]$List)
    $roots = @(
        'HKLM:\SOFTWARE\Microsoft\Active Setup\Installed Components',
        'HKLM:\SOFTWARE\Wow6432Node\Microsoft\Active Setup\Installed Components'
    )
    foreach ($root in $roots) {
        if (-not (Test-Path -LiteralPath $root)) { continue }
        Get-ChildItem -LiteralPath $root -ErrorAction SilentlyContinue | ForEach-Object {
            try {
                $p = Get-ItemProperty -LiteralPath $_.PSPath -ErrorAction SilentlyContinue
                $stub = $p.StubPath
                if (-not $stub) { return }
                $img = Get-WbtImagePathFromCommand -Command $stub
                $pub = Get-WbtFilePublisher -Path $img
                $name = if ($p.PSObject.Properties[''] -and $p.'') { [string]$p.'' } else { $_.PSChildName }
                # default value is often the component name
                try {
                    $def = (Get-Item -LiteralPath $_.PSPath).GetValue('')
                    if ($def) { $name = [string]$def }
                } catch {}
                $isSys = Test-WbtIsSystemEntry -Publisher $pub -ImagePath $img -Command $stub -Name $name -Type 'ActiveSetup'
                $List.Add((New-WbtEntry `
                            -Name $name `
                            -Type 'ActiveSetup' `
                            -Command [string]$stub `
                            -ImagePath $img `
                            -Publisher $pub `
                            -Location $_.PSPath `
                            -Enabled 'Yes' `
                            -IsSystem $isSys `
                            -CanDisable $false `
                            -NeedsAdmin $true `
                            -TeachKey 'ActiveSetup' `
                            -Meta @{ RegPath = $_.PSPath; Kind = 'ActiveSetup' }))
            } catch {}
        }
    }
}

function Add-WbtWmiConsumerEntries {
    param([System.Collections.Generic.List[object]]$List)
    try {
        $consumers = Get-CimInstance -Namespace root\subscription -ClassName CommandLineEventConsumer -ErrorAction Stop
        foreach ($c in $consumers) {
            $cmd = $c.CommandLineTemplate
            if (-not $cmd) { $cmd = $c.ExecutablePath }
            $img = Get-WbtImagePathFromCommand -Command $cmd
            $pub = Get-WbtFilePublisher -Path $img
            $List.Add((New-WbtEntry `
                        -Name $c.Name `
                        -Type 'WmiConsumer' `
                        -Command [string]$cmd `
                        -ImagePath $img `
                        -Publisher $pub `
                        -Location 'root\subscription\CommandLineEventConsumer' `
                        -Enabled 'Yes' `
                        -IsSystem $false `
                        -CanDisable $false `
                        -NeedsAdmin $true `
                        -TeachKey 'WmiConsumer' `
                        -Meta @{ Kind = 'WmiConsumer'; ConsumerName = $c.Name }))
        }
    } catch {}
}

function Add-WbtLogonScriptEntries {
    param([System.Collections.Generic.List[object]]$List)
    $path = 'HKCU:\Environment'
    # Userinit scripts via UserInitMprLogonScript
    try {
        $envKey = 'HKCU:\Environment'
        if (Test-Path $envKey) {
            $v = (Get-ItemProperty -LiteralPath $envKey -ErrorAction SilentlyContinue).UserInitMprLogonScript
            if ($v) {
                $List.Add((New-WbtEntry `
                            -Name 'UserInitMprLogonScript' `
                            -Type 'LogonScript' `
                            -Command [string]$v `
                            -Location $envKey `
                            -Enabled 'Yes' `
                            -IsSystem $false `
                            -CanDisable $true `
                            -NeedsAdmin $false `
                            -TeachKey 'LogonScript' `
                            -Meta @{ RegPath = $envKey; ValueName = 'UserInitMprLogonScript'; Kind = 'LogonScript' }))
            }
        }
    } catch {}
}

function Add-WbtUwpStartupEntries {
    param([System.Collections.Generic.List[object]]$List)
    # Package-registered startup tasks via registry
    $roots = @(
        'HKCU:\SOFTWARE\Classes\Local Settings\Software\Microsoft\Windows\CurrentVersion\AppModel\SystemAppData'
    )
    foreach ($root in $roots) {
        if (-not (Test-Path -LiteralPath $root)) { continue }
        Get-ChildItem -LiteralPath $root -ErrorAction SilentlyContinue | ForEach-Object {
            $startup = Join-Path $_.PSPath 'StartupTasks'
            # PSPath is provider path; use FullName style
            $startupPath = Join-Path $_.PSPath.Replace('Microsoft.PowerShell.Core\Registry::', '') 'StartupTasks'
            # Simpler: child StartupTasks
            $st = Join-Path $_.PSPath 'StartupTasks'
            if (-not (Test-Path -LiteralPath $st)) { return }
            Get-ChildItem -LiteralPath $st -ErrorAction SilentlyContinue | ForEach-Object {
                try {
                    $props = Get-ItemProperty -LiteralPath $_.PSPath -ErrorAction SilentlyContinue
                    $state = $props.State
                    # State 0=disabled, 1/2 enabled-ish
                    $enabled = if ("$state" -eq '0') { 'No' } else { 'Yes' }
                    $pkg = $_.PSParentPath
                    $name = $_.PSChildName
                    $List.Add((New-WbtEntry `
                                -Name $name `
                                -Type 'UwpStartup' `
                                -Command $pkg `
                                -Location $_.PSPath `
                                -Enabled $enabled `
                                -IsSystem ($pkg -match 'Microsoft\.|Windows\.') `
                                -CanDisable $true `
                                -NeedsAdmin $false `
                                -TeachKey 'UwpStartup' `
                                -Meta @{ RegPath = $_.PSPath; Kind = 'UwpStartup'; State = $state }))
                } catch {}
            }
        }
    }
}

function Invoke-WbtScan {
    param(
        [scriptblock]$OnProgress = $null
    )
    $list = New-Object System.Collections.Generic.List[object]

    function Progress([string]$msg) {
        if ($OnProgress) { & $OnProgress $msg }
    }

    Progress 'Scanning Run keys...'
    $hkcuApproved = Get-WbtStartupApprovedMap 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run'
    $hklmApproved = Get-WbtStartupApprovedMap 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run'
    $hkcuApproved32 = Get-WbtStartupApprovedMap 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run32'
    $hklmApproved32 = Get-WbtStartupApprovedMap 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run32'

    Add-WbtRunKeyEntries -List $list -RegPath 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Run' -HiveLabel 'HKCU' -TypeLabel 'Run' -NeedsAdmin $false -ApprovedMap $hkcuApproved
    Add-WbtRunKeyEntries -List $list -RegPath 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\RunOnce' -HiveLabel 'HKCU' -TypeLabel 'RunOnce' -NeedsAdmin $false
    Add-WbtRunKeyEntries -List $list -RegPath 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Run' -HiveLabel 'HKLM' -TypeLabel 'Run' -NeedsAdmin $true -ApprovedMap $hklmApproved
    Add-WbtRunKeyEntries -List $list -RegPath 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\RunOnce' -HiveLabel 'HKLM' -TypeLabel 'RunOnce' -NeedsAdmin $true
    Add-WbtRunKeyEntries -List $list -RegPath 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Run' -HiveLabel 'HKLM32' -TypeLabel 'Run' -NeedsAdmin $true -ApprovedMap $hklmApproved32
    Add-WbtRunKeyEntries -List $list -RegPath 'HKCU:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Run' -HiveLabel 'HKCU32' -TypeLabel 'Run' -NeedsAdmin $false -ApprovedMap $hkcuApproved32
    Add-WbtRunKeyEntries -List $list -RegPath 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Explorer\Run' -HiveLabel 'HKLM-Policy' -TypeLabel 'PolicyRun' -NeedsAdmin $true
    Add-WbtRunKeyEntries -List $list -RegPath 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Explorer\Run' -HiveLabel 'HKCU-Policy' -TypeLabel 'PolicyRun' -NeedsAdmin $false

    Progress 'Scanning Startup folders...'
    Add-WbtStartupFolderEntries -List $list

    Progress 'Scanning scheduled tasks (logon/boot)...'
    Add-WbtScheduledTaskEntries -List $list

    Progress 'Scanning automatic services...'
    Add-WbtServiceEntries -List $list

    Progress 'Scanning Winlogon / Explorer / Load...'
    Add-WbtWinlogonEntries -List $list
    Add-WbtExplorerRunEntries -List $list
    Add-WbtLoadKeyEntries -List $list

    Progress 'Scanning AppInit / IFEO / Active Setup...'
    Add-WbtAppInitEntries -List $list
    Add-WbtIfeoDebuggerEntries -List $list
    Add-WbtActiveSetupEntries -List $list

    Progress 'Scanning WMI consumers / logon scripts / UWP...'
    Add-WbtWmiConsumerEntries -List $list
    Add-WbtLogonScriptEntries -List $list
    Add-WbtUwpStartupEntries -List $list

    Progress 'Enriching process status...'
    $withRun = Update-WbtRunningStatus -Entries $list.ToArray()
    return $withRun
}
