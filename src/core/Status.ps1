# Read-only status: is app installed? is tweak already applied?
# Never writes registry or installs anything.

function Get-WFRegValue {
    param([string]$Path, [string]$Name)
    try {
        if (-not (Test-Path -LiteralPath $Path)) { return $null }
        return (Get-ItemProperty -LiteralPath $Path -Name $Name -ErrorAction Stop).$Name
    } catch { return $null }
}

function Test-WFPathAny {
    param([string[]]$Paths)
    foreach ($p in $Paths) {
        if ([string]::IsNullOrWhiteSpace($p)) { continue }
        if (Test-Path -LiteralPath $p) { return $true }
    }
    return $false
}

function Test-WFCommandExists {
    param([string[]]$Names)
    foreach ($n in $Names) {
        if (Get-Command $n -ErrorAction SilentlyContinue) { return $true }
    }
    return $false
}

function Get-WinFormatWingetListCache {
    if ($script:WfWingetListCache) { return $script:WfWingetListCache }
    $text = ''
    try {
        $tmp = Join-Path $env:TEMP "winformat-winget-list-$PID.txt"
        $p = Start-Process -FilePath 'winget' -ArgumentList @('list', '--accept-source-agreements', '--disable-interactivity') `
            -Wait -PassThru -NoNewWindow -RedirectStandardOutput $tmp -RedirectStandardError ($tmp + '.err')
        if (Test-Path -LiteralPath $tmp) {
            $text = Get-Content -LiteralPath $tmp -Raw -ErrorAction SilentlyContinue
        }
    } catch {
        $text = ''
    }
    if (-not $text) { $text = '' }
    $script:WfWingetListCache = $text
    return $text
}

function Test-WinFormatWingetIdPresent {
    param([string]$PackageId, [string]$ListText)
    if ([string]::IsNullOrWhiteSpace($PackageId)) { return $false }
    if ([string]::IsNullOrWhiteSpace($ListText)) { return $false }
    # winget list table contains id as a column token
    return ($ListText -match [regex]::Escape($PackageId))
}

function Get-WinFormatAppStatus {
    param($App, [string]$WingetList = $null)

    if ($null -eq $WingetList) { $WingetList = Get-WinFormatWingetListCache }

    $id = $App.Id
    $installed = $false
    $detail = ''

    # Path / command heuristics first (fast, reliable on this PC)
    switch ($id) {
        'brave' {
            $installed = Test-WFPathAny @(
                "${env:ProgramFiles}\BraveSoftware\Brave-Browser\Application\brave.exe",
                "${env:ProgramFiles(x86)}\BraveSoftware\Brave-Browser\Application\brave.exe"
            )
        }
        'discord' {
            $installed = Test-WFPathAny @(
                "$env:LOCALAPPDATA\Discord\Update.exe",
                "${env:ProgramFiles}\Discord\Discord.exe"
            )
        }
        'git' {
            $installed = (Test-WFCommandExists @('git')) -or (Test-WFPathAny @("${env:ProgramFiles}\Git\cmd\git.exe"))
        }
        'python' {
            $installed = (Test-WFCommandExists @('python', 'py')) -or (Test-WFPathAny @(
                "${env:LocalAppData}\Programs\Python\Python312\python.exe",
                "${env:LocalAppData}\Programs\Python\Python313\python.exe",
                "${env:ProgramFiles}\Python312\python.exe"
            ))
        }
        'vscode' {
            $installed = Test-WFPathAny @(
                "$env:LOCALAPPDATA\Programs\Microsoft VS Code\Code.exe",
                "${env:ProgramFiles}\Microsoft VS Code\Code.exe"
            ) -or (Test-WFCommandExists @('code'))
        }
        'epic' {
            $installed = Test-WFPathAny @(
                "${env:ProgramFiles(x86)}\Epic Games\Launcher\Portal\Binaries\Win32\EpicGamesLauncher.exe",
                "${env:ProgramFiles}\Epic Games\Launcher\Portal\Binaries\Win32\EpicGamesLauncher.exe"
            )
        }
        'steam' {
            $installed = Test-WFPathAny @(
                "${env:ProgramFiles(x86)}\Steam\steam.exe",
                "${env:ProgramFiles}\Steam\steam.exe"
            )
        }
        'powershell7' {
            $installed = Test-WFPathAny @(
                "${env:ProgramFiles}\PowerShell\7\pwsh.exe"
            ) -or (Test-WFCommandExists @('pwsh'))
        }
        'dotnet8' {
            $installed = Test-WFPathAny @(
                "${env:ProgramFiles}\dotnet\shared\Microsoft.WindowsDesktop.App"
            )
            if ($installed) {
                $dirs = Get-ChildItem "${env:ProgramFiles}\dotnet\shared\Microsoft.WindowsDesktop.App" -Directory -ErrorAction SilentlyContinue
                $installed = @($dirs | Where-Object { $_.Name -like '8.*' }).Count -gt 0
            }
        }
        'vcredist_x64' {
            $v = Get-WFRegValue 'HKLM:\SOFTWARE\Microsoft\VisualStudio\14.0\VC\Runtimes\x64' 'Installed'
            $installed = ($v -eq 1)
            if (-not $installed) {
                $installed = Test-WinFormatWingetIdPresent -PackageId 'Microsoft.VCRedist.2015+.x64' -ListText $WingetList
            }
        }
        'vcredist_x86' {
            $v = Get-WFRegValue 'HKLM:\SOFTWARE\Microsoft\VisualStudio\14.0\VC\Runtimes\x86' 'Installed'
            $installed = ($v -eq 1)
            if (-not $installed) {
                $installed = Test-WinFormatWingetIdPresent -PackageId 'Microsoft.VCRedist.2015+.x86' -ListText $WingetList
            }
        }
        'paintdotnet' {
            $installed = Test-WFPathAny @(
                "${env:ProgramFiles}\paint.net\paintdotnet.exe",
                "${env:ProgramFiles}\Paint.NET\PaintDotNet.exe"
            )
        }
        'handbrake' {
            $installed = Test-WFPathAny @(
                "${env:ProgramFiles}\HandBrake\HandBrake.exe",
                "${env:ProgramFiles}\HandBrake\HandBrakeCLI.exe"
            )
        }
        'notepadpp' {
            $installed = Test-WFPathAny @(
                "${env:ProgramFiles}\Notepad++\notepad++.exe",
                "${env:ProgramFiles(x86)}\Notepad++\notepad++.exe"
            )
        }
        'wmp_legacy' {
            try {
                $f = Get-WindowsOptionalFeature -Online -FeatureName 'WindowsMediaPlayer' -ErrorAction SilentlyContinue
                $installed = ($f -and $f.State -eq 'Enabled')
            } catch { $installed = $false }
            if (-not $installed) {
                $installed = Test-WFPathAny @("${env:ProgramFiles(x86)}\Windows Media Player\wmplayer.exe")
            }
        }
        'obs' {
            $installed = Test-WFPathAny @(
                "${env:ProgramFiles}\obs-studio\bin\64bit\obs64.exe",
                "${env:ProgramFiles}\obs-studio\bin\64bit\obs.exe"
            )
        }
        'localsend' {
            $installed = Test-WFPathAny @(
                "${env:ProgramFiles}\LocalSend\localsend_app.exe",
                "$env:LOCALAPPDATA\Programs\LocalSend\localsend_app.exe"
            ) -or (Test-WinFormatWingetIdPresent -PackageId 'LocalSend.LocalSend' -ListText $WingetList)
        }
        '7zip' {
            $installed = Test-WFPathAny @(
                "${env:ProgramFiles}\7-Zip\7z.exe",
                "${env:ProgramFiles(x86)}\7-Zip\7z.exe"
            )
        }
        'parsec' {
            $installed = Test-WFPathAny @(
                "${env:ProgramFiles}\Parsec\parsecd.exe",
                "$env:ProgramFiles\Parsec\parsecd.exe"
            )
        }
        'mwb' {
            $installed = Test-WFPathAny @(
                "${env:ProgramFiles}\Microsoft Mouse Without Borders\MouseWithoutBorders.exe",
                "${env:ProgramFiles(x86)}\Microsoft Mouse Without Borders\MouseWithoutBorders.exe"
            ) -or (Test-WinFormatWingetIdPresent -PackageId 'Microsoft.MouseWithoutBorders' -ListText $WingetList)
        }
        'qbittorrent' {
            $installed = Test-WFPathAny @(
                "${env:ProgramFiles}\qBittorrent\qbittorrent.exe",
                "${env:ProgramFiles(x86)}\qBittorrent\qbittorrent.exe"
            )
        }
        'revo' {
            $installed = Test-WFPathAny @(
                "${env:ProgramFiles}\VS Revo Group\Revo Uninstaller\RevoUnin.exe",
                "${env:ProgramFiles(x86)}\VS Revo Group\Revo Uninstaller\RevoUnin.exe"
            ) -or (Test-WinFormatWingetIdPresent -PackageId 'RevoUninstaller.RevoUninstaller' -ListText $WingetList)
        }
        'losslesscut' {
            $installed = Test-WFPathAny @(
                "${env:LOCALAPPDATA}\Programs\losslesscut\LosslessCut.exe",
                "${env:ProgramFiles}\LosslessCut\LosslessCut.exe"
            ) -or (Test-WinFormatWingetIdPresent -PackageId 'ch.LosslessCut' -ListText $WingetList)
        }
        'ffmpeg' {
            $installed = (Test-WFCommandExists @('ffmpeg')) -or (Test-WinFormatWingetIdPresent -PackageId 'Gyan.FFmpeg' -ListText $WingetList)
        }
        'nvidia_app' {
            $installed = Test-WFPathAny @(
                "${env:ProgramFiles}\NVIDIA Corporation\NVIDIA App\CEF\NVIDIA App.exe",
                "${env:ProgramFiles}\NVIDIA Corporation\NVIDIA Overlay\NVIDIA App.exe",
                "${env:LocalAppData}\Programs\NVIDIA App\NVIDIA App.exe"
            ) -or (Test-WinFormatWingetIdPresent -PackageId 'NVIDIA.NVIDIAApp' -ListText $WingetList)
        }
        'grok_build' {
            $installed = (Test-WFCommandExists @('grok')) -or (Test-WinFormatWingetIdPresent -PackageId 'xAI.GrokBuild' -ListText $WingetList) -or (
                Test-WFPathAny @("$env:LOCALAPPDATA\Programs\Grok\grok.exe", "$env:LOCALAPPDATA\grok\grok.exe")
            )
        }
        default {
            if ($App.Winget) {
                $installed = Test-WinFormatWingetIdPresent -PackageId $App.Winget -ListText $WingetList
            }
        }
    }

    # winget fallback if path miss
    if (-not $installed -and $App.Winget) {
        $installed = Test-WinFormatWingetIdPresent -PackageId $App.Winget -ListText $WingetList
    }
    if (-not $installed -and $App.AltWinget) {
        foreach ($alt in @($App.AltWinget)) {
            if (Test-WinFormatWingetIdPresent -PackageId $alt -ListText $WingetList) { $installed = $true; break }
        }
    }

    if ($installed) {
        return [pscustomobject]@{ Id = $id; State = 'Installed'; Detail = 'Already on this PC'; NeedsAction = $false }
    }
    return [pscustomobject]@{ Id = $id; State = 'Missing'; Detail = 'Not detected'; NeedsAction = $true }
}

function Test-WFRegEquals {
    param([string]$Path, [string]$Name, $Expected)
    $v = Get-WFRegValue -Path $Path -Name $Name
    if ($null -eq $v) { return $false }
    return ("$v" -eq "$Expected")
}

function Get-WinFormatTweakStatus {
    param([Parameter(Mandatory)][string]$Id)

    # Returns State: Applied | Needed | Unknown | Skippable
    # Skippable = restore_point / update always "can run" but not required

    switch ($Id) {
        'restore_point' {
            return [pscustomobject]@{ Id=$Id; State='Skippable'; Detail='Creates a new point each Apply'; NeedsAction=$true }
        }
        'windows_update_then_rescan' {
            return [pscustomobject]@{ Id=$Id; State='Skippable'; Detail='Scan/update action (not a sticky setting)'; NeedsAction=$true }
        }
        'disable_telemetry' {
            $ok = (Test-WFRegEquals 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection' 'AllowTelemetry' 0) -or
                  (Test-WFRegEquals 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\DataCollection' 'AllowTelemetry' 0)
            return [pscustomobject]@{ Id=$Id; State=$(if($ok){'Applied'}else{'Needed'}); Detail='AllowTelemetry'; NeedsAction=(-not $ok) }
        }
        'disable_cortana' {
            $ok = Test-WFRegEquals 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Search' 'AllowCortana' 0
            return [pscustomobject]@{ Id=$Id; State=$(if($ok){'Applied'}else{'Needed'}); Detail='AllowCortana'; NeedsAction=(-not $ok) }
        }
        'disable_consumer_features' {
            $ok = Test-WFRegEquals 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\CloudContent' 'DisableWindowsConsumerFeatures' 1
            return [pscustomobject]@{ Id=$Id; State=$(if($ok){'Applied'}else{'Needed'}); Detail=''; NeedsAction=(-not $ok) }
        }
        'disable_delivery_optimization' {
            $ok = (Test-WFRegEquals 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\DeliveryOptimization\Config' 'DODownloadMode' 0) -or
                  (Test-WFRegEquals 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\DeliveryOptimization' 'DODownloadMode' 0)
            return [pscustomobject]@{ Id=$Id; State=$(if($ok){'Applied'}else{'Needed'}); Detail=''; NeedsAction=(-not $ok) }
        }
        'disable_store_search_recs' {
            $ok = Test-WFRegEquals 'HKCU:\Software\Policies\Microsoft\Windows\Explorer' 'DisableSearchBoxSuggestions' 1
            return [pscustomobject]@{ Id=$Id; State=$(if($ok){'Applied'}else{'Needed'}); Detail=''; NeedsAction=(-not $ok) }
        }
        'disable_start_bing' {
            $ok = Test-WFRegEquals 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Search' 'BingSearchEnabled' 0
            return [pscustomobject]@{ Id=$Id; State=$(if($ok){'Applied'}else{'Needed'}); Detail=''; NeedsAction=(-not $ok) }
        }
        'disable_start_recs' {
            $ok = Test-WFRegEquals 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager' 'SystemPaneSuggestionsEnabled' 0
            return [pscustomobject]@{ Id=$Id; State=$(if($ok){'Applied'}else{'Needed'}); Detail=''; NeedsAction=(-not $ok) }
        }
        'remove_widgets' {
            $ok = Test-WFRegEquals 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' 'TaskbarDa' 0
            return [pscustomobject]@{ Id=$Id; State=$(if($ok){'Applied'}else{'Needed'}); Detail=''; NeedsAction=(-not $ok) }
        }
        'block_adobe_urls' {
            $hosts = Join-Path $env:SystemRoot 'System32\drivers\etc\hosts'
            $ok = $false
            if (Test-Path $hosts) {
                $t = Get-Content $hosts -Raw -ErrorAction SilentlyContinue
                $ok = ($t -match 'prod\.adobegenuine\.com' -or $t -match 'adobeireg\.com')
            }
            return [pscustomobject]@{ Id=$Id; State=$(if($ok){'Applied'}else{'Needed'}); Detail='hosts file'; NeedsAction=(-not $ok) }
        }
        'debloat_brave' {
            $ok = Test-WFRegEquals 'HKLM:\SOFTWARE\Policies\BraveSoftware\Brave' 'BraveRewardsDisabled' 1
            return [pscustomobject]@{ Id=$Id; State=$(if($ok){'Applied'}else{'Needed'}); Detail=''; NeedsAction=(-not $ok) }
        }
        'dns_adguard' {
            $ok = $false
            try {
                $dns = Get-DnsClientServerAddress -AddressFamily IPv4 -ErrorAction SilentlyContinue |
                    Where-Object { $_.ServerAddresses -contains '94.140.14.14' }
                $ok = [bool]$dns
            } catch {}
            return [pscustomobject]@{ Id=$Id; State=$(if($ok){'Applied'}else{'Needed'}); Detail='94.140.14.14'; NeedsAction=(-not $ok) }
        }
        'disable_launch_tracking' {
            $ok = Test-WFRegEquals 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' 'Start_TrackProgs' 0
            return [pscustomobject]@{ Id=$Id; State=$(if($ok){'Applied'}else{'Needed'}); Detail=''; NeedsAction=(-not $ok) }
        }
        'disable_feedback_welcome' {
            $ok = Test-WFRegEquals 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\CloudContent' 'DisableSoftLanding' 1
            return [pscustomobject]@{ Id=$Id; State=$(if($ok){'Applied'}else{'Needed'}); Detail=''; NeedsAction=(-not $ok) }
        }
        'disable_app_launch_tracking' {
            $ok = Test-WFRegEquals 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' 'Start_TrackProgs' 0
            return [pscustomobject]@{ Id=$Id; State=$(if($ok){'Applied'}else{'Needed'}); Detail=''; NeedsAction=(-not $ok) }
        }
        'disable_tailored_experiences' {
            $ok = Test-WFRegEquals 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Privacy' 'TailoredExperiencesWithDiagnosticDataEnabled' 0
            return [pscustomobject]@{ Id=$Id; State=$(if($ok){'Applied'}else{'Needed'}); Detail=''; NeedsAction=(-not $ok) }
        }
        'hide_task_view' {
            $ok = Test-WFRegEquals 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' 'ShowTaskViewButton' 0
            return [pscustomobject]@{ Id=$Id; State=$(if($ok){'Applied'}else{'Needed'}); Detail=''; NeedsAction=(-not $ok) }
        }
        'hide_copilot' {
            $ok = (Test-WFRegEquals 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' 'ShowCopilotButton' 0) -or
                  (Test-WFRegEquals 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsCopilot' 'TurnOffWindowsCopilot' 1)
            return [pscustomobject]@{ Id=$Id; State=$(if($ok){'Applied'}else{'Needed'}); Detail=''; NeedsAction=(-not $ok) }
        }
        'search_icon_only' {
            $ok = Test-WFRegEquals 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Search' 'SearchboxTaskbarMode' 1
            return [pscustomobject]@{ Id=$Id; State=$(if($ok){'Applied'}else{'Needed'}); Detail=''; NeedsAction=(-not $ok) }
        }
        'disable_peek' {
            $ok = Test-WFRegEquals 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' 'DisablePreviewDesktop' 1
            return [pscustomobject]@{ Id=$Id; State=$(if($ok){'Applied'}else{'Needed'}); Detail=''; NeedsAction=(-not $ok) }
        }
        'disable_aero_shake' {
            $ok = Test-WFRegEquals 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' 'DisallowShaking' 1
            return [pscustomobject]@{ Id=$Id; State=$(if($ok){'Applied'}else{'Needed'}); Detail=''; NeedsAction=(-not $ok) }
        }
        'explorer_this_pc' {
            $ok = Test-WFRegEquals 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' 'LaunchTo' 1
            return [pscustomobject]@{ Id=$Id; State=$(if($ok){'Applied'}else{'Needed'}); Detail=''; NeedsAction=(-not $ok) }
        }
        'disable_quick_access_recent' {
            $ok = Test-WFRegEquals 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer' 'ShowRecent' 0
            return [pscustomobject]@{ Id=$Id; State=$(if($ok){'Applied'}else{'Needed'}); Detail=''; NeedsAction=(-not $ok) }
        }
        'explorer_compact' {
            $ok = Test-WFRegEquals 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' 'UseCompactMode' 1
            return [pscustomobject]@{ Id=$Id; State=$(if($ok){'Applied'}else{'Needed'}); Detail=''; NeedsAction=(-not $ok) }
        }
        'disable_explorer_home_gallery' {
            $ok = Test-WFRegEquals 'HKCU:\Software\Classes\CLSID\{e88865ea-0e1c-4e20-9aa6-edcd0212c87c}' 'System.IsPinnedToNameSpaceTree' 0
            return [pscustomobject]@{ Id=$Id; State=$(if($ok){'Applied'}else{'Needed'}); Detail=''; NeedsAction=(-not $ok) }
        }
        'disable_folder_discovery' {
            $ok = Test-WFRegEquals 'HKCU:\Software\Classes\Local Settings\Software\Microsoft\Windows\Shell\Bags\AllFolders\Shell' 'FolderType' 'NotSpecified'
            return [pscustomobject]@{ Id=$Id; State=$(if($ok){'Applied'}else{'Needed'}); Detail=''; NeedsAction=(-not $ok) }
        }
        'show_extensions_hidden' {
            $ok = (Test-WFRegEquals 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' 'HideFileExt' 0) -and
                  (Test-WFRegEquals 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' 'Hidden' 1)
            return [pscustomobject]@{ Id=$Id; State=$(if($ok){'Applied'}else{'Needed'}); Detail=''; NeedsAction=(-not $ok) }
        }
        'classic_context_menu' {
            $ok = Test-Path 'HKCU:\Software\Classes\CLSID\{86ca1aa0-34aa-4e8b-a509-50c905bae2a2}\InprocServer32'
            return [pscustomobject]@{ Id=$Id; State=$(if($ok){'Applied'}else{'Needed'}); Detail=''; NeedsAction=(-not $ok) }
        }
        'end_task_right_click' {
            $ok = Test-WFRegEquals 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced\TaskbarDeveloperSettings' 'TaskbarEndTask' 1
            return [pscustomobject]@{ Id=$Id; State=$(if($ok){'Applied'}else{'Needed'}); Detail=''; NeedsAction=(-not $ok) }
        }
        'dark_mode' {
            $ok = (Test-WFRegEquals 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize' 'AppsUseLightTheme' 0) -and
                  (Test-WFRegEquals 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize' 'SystemUsesLightTheme' 0)
            return [pscustomobject]@{ Id=$Id; State=$(if($ok){'Applied'}else{'Needed'}); Detail=''; NeedsAction=(-not $ok) }
        }
        'disable_sticky_keys' {
            $ok = Test-WFRegEquals 'HKCU:\Control Panel\Accessibility\StickyKeys' 'Flags' '506'
            return [pscustomobject]@{ Id=$Id; State=$(if($ok){'Applied'}else{'Needed'}); Detail=''; NeedsAction=(-not $ok) }
        }
        'disable_mouse_accel' {
            $ok = Test-WFRegEquals 'HKCU:\Control Panel\Mouse' 'MouseSpeed' '0'
            return [pscustomobject]@{ Id=$Id; State=$(if($ok){'Applied'}else{'Needed'}); Detail=''; NeedsAction=(-not $ok) }
        }
        'disable_bitlocker' {
            try {
                $on = @(Get-BitLockerVolume -ErrorAction SilentlyContinue | Where-Object { $_.ProtectionStatus -eq 'On' })
                $ok = ($on.Count -eq 0)
                return [pscustomobject]@{ Id=$Id; State=$(if($ok){'Applied'}else{'Needed'}); Detail=$(if($ok){'Not protecting'}else{'BitLocker ON'}); NeedsAction=(-not $ok) }
            } catch {
                return [pscustomobject]@{ Id=$Id; State='Unknown'; Detail='Could not query BitLocker'; NeedsAction=$true }
            }
        }
        'disable_hibernation' {
            $ok = $false
            try {
                $h = Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\Power' -Name 'HibernateEnabled' -ErrorAction SilentlyContinue
                if ($null -ne $h -and $h.HibernateEnabled -eq 0) { $ok = $true }
            } catch {}
            return [pscustomobject]@{ Id=$Id; State=$(if($ok){'Applied'}else{'Needed'}); Detail=''; NeedsAction=(-not $ok) }
        }
        'disable_reserved_storage' {
            return [pscustomobject]@{ Id=$Id; State='Unknown'; Detail='Checked only during Apply'; NeedsAction=$true }
        }
        'disable_teredo' {
            $ok = $false
            try {
                $o = & netsh.exe interface teredo show state 2>$null | Out-String
                $ok = ($o -match 'offline|disabled' -or $o -match 'Type\s*:\s*disabled')
            } catch {}
            return [pscustomobject]@{ Id=$Id; State=$(if($ok){'Applied'}else{'Needed'}); Detail=''; NeedsAction=(-not $ok) }
        }
        'disable_game_mode' {
            $ok = Test-WFRegEquals 'HKCU:\Software\Microsoft\GameBar' 'AutoGameModeEnabled' 0
            return [pscustomobject]@{ Id=$Id; State=$(if($ok){'Applied'}else{'Needed'}); Detail=''; NeedsAction=(-not $ok) }
        }
        'disable_game_enhancements' {
            $ok = Test-WFRegEquals 'HKCU:\System\GameConfigStore' 'GameDVR_FSEBehaviorMode' 2
            return [pscustomobject]@{ Id=$Id; State=$(if($ok){'Applied'}else{'Needed'}); Detail=''; NeedsAction=(-not $ok) }
        }
        'disable_xbox_overlay' {
            $ok = Test-WFRegEquals 'HKCU:\Software\Microsoft\Windows\CurrentVersion\GameDVR' 'AppCaptureEnabled' 0
            return [pscustomobject]@{ Id=$Id; State=$(if($ok){'Applied'}else{'Needed'}); Detail=''; NeedsAction=(-not $ok) }
        }
        'disable_windows_ai' {
            $ok = Test-WFRegEquals 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsCopilot' 'TurnOffWindowsCopilot' 1
            return [pscustomobject]@{ Id=$Id; State=$(if($ok){'Applied'}else{'Needed'}); Detail=''; NeedsAction=(-not $ok) }
        }
        'services_manual_safe' {
            try {
                $s = Get-Service DiagTrack -ErrorAction SilentlyContinue
                $ok = ($s -and $s.StartType -match 'Manual|Disabled')
                return [pscustomobject]@{ Id=$Id; State=$(if($ok){'Applied'}else{'Needed'}); Detail='DiagTrack sample'; NeedsAction=(-not $ok) }
            } catch {
                return [pscustomobject]@{ Id=$Id; State='Unknown'; Detail=''; NeedsAction=$true }
            }
        }
        'ultimate_performance' {
            $ok = $false
            try {
                $list = & powercfg.exe /getactivescheme 2>&1 | Out-String
                $ok = ($list -match 'Ultimate Performance')
            } catch {}
            return [pscustomobject]@{ Id=$Id; State=$(if($ok){'Applied'}else{'Needed'}); Detail='active scheme'; NeedsAction=(-not $ok) }
        }
        'enable_hags' {
            $ok = Test-WFRegEquals 'HKLM:\SYSTEM\CurrentControlSet\Control\GraphicsDrivers' 'HwSchMode' 2
            return [pscustomobject]@{ Id=$Id; State=$(if($ok){'Applied'}else{'Needed'}); Detail=''; NeedsAction=(-not $ok) }
        }
        'disable_gamedvr' {
            $ok = Test-WFRegEquals 'HKCU:\System\GameConfigStore' 'GameDVR_Enabled' 0
            return [pscustomobject]@{ Id=$Id; State=$(if($ok){'Applied'}else{'Needed'}); Detail=''; NeedsAction=(-not $ok) }
        }
        'nvidia_max_perf' {
            return [pscustomobject]@{ Id=$Id; State='Unknown'; Detail='Best-effort; hard to detect'; NeedsAction=$true }
        }
        'disable_wifi_sense' {
            $ok = Test-WFRegEquals 'HKLM:\SOFTWARE\Microsoft\WcmSvc\wifinetworkmanager\config' 'AutoConnectAllowedOEM' 0
            return [pscustomobject]@{ Id=$Id; State=$(if($ok){'Applied'}else{'Needed'}); Detail=''; NeedsAction=(-not $ok) }
        }
        'block_promoted_store_apps' {
            $ok = Test-WFRegEquals 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager' 'SilentInstalledAppsEnabled' 0
            return [pscustomobject]@{ Id=$Id; State=$(if($ok){'Applied'}else{'Needed'}); Detail=''; NeedsAction=(-not $ok) }
        }
        'remove_edge' {
            $edge = Test-WFPathAny @(
                "${env:ProgramFiles(x86)}\Microsoft\Edge\Application\msedge.exe",
                "${env:ProgramFiles}\Microsoft\Edge\Application\msedge.exe"
            )
            return [pscustomobject]@{ Id=$Id; State=$(if(-not $edge){'Applied'}else{'Needed'}); Detail=$(if($edge){'Edge present'}else{'Edge not found'}); NeedsAction=$edge }
        }
        'remove_onedrive' {
            $od = Test-WFPathAny @(
                "$env:LOCALAPPDATA\Microsoft\OneDrive\OneDrive.exe",
                "${env:ProgramFiles}\Microsoft OneDrive\OneDrive.exe",
                "${env:ProgramFiles(x86)}\Microsoft OneDrive\OneDrive.exe"
            )
            return [pscustomobject]@{ Id=$Id; State=$(if(-not $od){'Applied'}else{'Needed'}); Detail=$(if($od){'OneDrive present'}else{'OneDrive not found'}); NeedsAction=$od }
        }
        'remove_ms_bloat' {
            try {
                $hit = Get-AppxPackage -Name 'Microsoft.MicrosoftSolitaireCollection' -ErrorAction SilentlyContinue
                $ok = -not [bool]$hit
                return [pscustomobject]@{ Id=$Id; State=$(if($ok){'Applied'}else{'Needed'}); Detail='sample: Solitaire'; NeedsAction=(-not $ok) }
            } catch {
                return [pscustomobject]@{ Id=$Id; State='Unknown'; Detail=''; NeedsAction=$true }
            }
        }
        'remove_xbox' {
            try {
                $hit = Get-AppxPackage -Name 'Microsoft.Xbox.TCUI' -ErrorAction SilentlyContinue
                if (-not $hit) { $hit = Get-AppxPackage -Name 'Microsoft.GamingApp' -ErrorAction SilentlyContinue }
                $ok = -not [bool]$hit
                return [pscustomobject]@{ Id=$Id; State=$(if($ok){'Applied'}else{'Needed'}); Detail=''; NeedsAction=(-not $ok) }
            } catch {
                return [pscustomobject]@{ Id=$Id; State='Unknown'; Detail=''; NeedsAction=$true }
            }
        }
        'remove_games' {
            try {
                $hit = Get-AppxPackage -Name 'Microsoft.MicrosoftSolitaireCollection' -ErrorAction SilentlyContinue
                $ok = -not [bool]$hit
                return [pscustomobject]@{ Id=$Id; State=$(if($ok){'Applied'}else{'Needed'}); Detail='Solitaire sample'; NeedsAction=(-not $ok) }
            } catch {
                return [pscustomobject]@{ Id=$Id; State='Unknown'; Detail=''; NeedsAction=$true }
            }
        }
        'keyboard_lock' {
            try {
                $list = Get-WinUserLanguageList
                $tags = @($list | ForEach-Object { $_.LanguageTag })
                $ok = ($tags -contains 'en-US') -and ($tags -contains 'pt-BR') -and ($tags.Count -le 2)
                $hot = Get-WFRegValue 'HKCU:\Keyboard Layout\Toggle' 'Language Hotkey'
                if ("$hot" -ne '3') { $ok = $false }
                return [pscustomobject]@{ Id=$Id; State=$(if($ok){'Applied'}else{'Needed'}); Detail=($tags -join ', '); NeedsAction=(-not $ok) }
            } catch {
                return [pscustomobject]@{ Id=$Id; State='Unknown'; Detail=''; NeedsAction=$true }
            }
        }
        'disable_suggestion_toasts' {
            $ok = Test-WFRegEquals 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager' 'SoftLandingEnabled' 0
            return [pscustomobject]@{ Id=$Id; State=$(if($ok){'Applied'}else{'Needed'}); Detail=''; NeedsAction=(-not $ok) }
        }
        'sync_clock' {
            return [pscustomobject]@{ Id=$Id; State='Skippable'; Detail='Action: resync now'; NeedsAction=$true }
        }
        'disable_storage_sense' {
            $ok = Test-WFRegEquals 'HKCU:\Software\Microsoft\Windows\CurrentVersion\StorageSense\Parameters\StoragePolicy' '01' 0
            return [pscustomobject]@{ Id=$Id; State=$(if($ok){'Applied'}else{'Needed'}); Detail=''; NeedsAction=(-not $ok) }
        }
        'gentle_update_restarts' {
            $ok = Test-WFRegEquals 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU' 'NoAutoRebootWithLoggedOnUsers' 1
            return [pscustomobject]@{ Id=$Id; State=$(if($ok){'Applied'}else{'Needed'}); Detail=''; NeedsAction=(-not $ok) }
        }
        default {
            return [pscustomobject]@{ Id=$Id; State='Unknown'; Detail='No detector'; NeedsAction=$true }
        }
    }
}

function Invoke-WinFormatSystemScan {
    param([scriptblock]$OnLog = $null)

    if ($OnLog) { & $OnLog 'Scanning installed apps (read-only)...' }
    $script:WfWingetListCache = $null
    $wingetList = Get-WinFormatWingetListCache

    $appResults = @()
    foreach ($a in (Get-WinFormatAppCatalog)) {
        $s = Get-WinFormatAppStatus -App $a -WingetList $wingetList
        $appResults += $s
    }

    if ($OnLog) { & $OnLog 'Scanning tweaks (read-only)...' }
    $tweakResults = @()
    foreach ($t in (Get-WinFormatTweakCatalog)) {
        $s = Get-WinFormatTweakStatus -Id $t.Id
        $tweakResults += $s
    }

    $appsOk = @($appResults | Where-Object { -not $_.NeedsAction }).Count
    $appsNeed = @($appResults | Where-Object { $_.NeedsAction }).Count
    $tweaksOk = @($tweakResults | Where-Object { $_.State -eq 'Applied' }).Count
    $tweaksNeed = @($tweakResults | Where-Object { $_.NeedsAction -and $_.State -ne 'Skippable' }).Count

    if ($OnLog) {
        & $OnLog ("Scan: apps Installed=$appsOk Missing=$appsNeed | tweaks Applied=$tweaksOk Needed~=$tweaksNeed")
    }

    return [pscustomobject]@{
        Apps = $appResults
        Tweaks = $tweakResults
        AppsInstalled = $appsOk
        AppsMissing = $appsNeed
        TweaksApplied = $tweaksOk
        TweaksNeeded = $tweaksNeed
    }
}
