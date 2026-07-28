# Tweak implementations. ASCII-only comments. Each returns @{ Ok; Detail }

function Set-WFReg {
    param(
        [Parameter(Mandatory)][string]$Path,
        [Parameter(Mandatory)][string]$Name,
        $Value,
        [string]$Type = 'DWord'
    )
    if (-not (Test-Path -LiteralPath $Path)) {
        New-Item -Path $Path -Force | Out-Null
    }
    switch ($Type) {
        'String' { New-ItemProperty -LiteralPath $Path -Name $Name -Value $Value -PropertyType String -Force | Out-Null }
        'DWord'  { New-ItemProperty -LiteralPath $Path -Name $Name -Value ([int]$Value) -PropertyType DWord -Force | Out-Null }
        default  { New-ItemProperty -LiteralPath $Path -Name $Name -Value $Value -PropertyType $Type -Force | Out-Null }
    }
}

function Invoke-WinFormatRestorePoint {
    try {
        $desc = 'WinFormat ' + (Get-Date -Format 'yyyy-MM-dd HH:mm')
        # Enable system restore on C: if needed
        try { Enable-ComputerRestore -Drive "$($env:SystemDrive)\" -ErrorAction SilentlyContinue } catch {}
        Checkpoint-Computer -Description $desc -RestorePointType 'MODIFY_SETTINGS' -ErrorAction Stop
        return @{ Ok = $true; Detail = $desc }
    } catch {
        # Fallback COM API
        try {
            $r = Get-CimInstance -Namespace root/default -ClassName SystemRestore -ErrorAction SilentlyContinue
            [void]$r
            $sr = (Get-WmiObject -List SystemRestore -Namespace root\default -ErrorAction Stop)
            $null = $sr.CreateRestorePoint('WinFormat', 12, 100)
            return @{ Ok = $true; Detail = 'COM restore point created' }
        } catch {
            return @{ Ok = $false; Detail = $_.Exception.Message }
        }
    }
}

function Invoke-WinFormatTweak {
    param(
        [Parameter(Mandatory)][string]$Id,
        [scriptblock]$OnLog = $null
    )

    try {
        switch ($Id) {
            'restore_point' {
                return (Invoke-WinFormatRestorePoint)
            }

            'disable_telemetry' {
                Set-WFReg 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection' 'AllowTelemetry' 0
                Set-WFReg 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\DataCollection' 'AllowTelemetry' 0
                return @{ Ok = $true; Detail = 'Telemetry limited' }
            }
            'disable_cortana' {
                Set-WFReg 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Search' 'AllowCortana' 0
                return @{ Ok = $true; Detail = 'Cortana policy off' }
            }
            'disable_consumer_features' {
                Set-WFReg 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\CloudContent' 'DisableWindowsConsumerFeatures' 1
                return @{ Ok = $true; Detail = 'Consumer features off' }
            }
            'disable_delivery_optimization' {
                Set-WFReg 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\DeliveryOptimization\Config' 'DODownloadMode' 0
                Set-WFReg 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\DeliveryOptimization' 'DODownloadMode' 0
                return @{ Ok = $true; Detail = 'DO off' }
            }
            'disable_store_search_recs' {
                Set-WFReg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Search' 'BingSearchEnabled' 0
                Set-WFReg 'HKCU:\Software\Policies\Microsoft\Windows\Explorer' 'DisableSearchBoxSuggestions' 1
                return @{ Ok = $true; Detail = 'Store/search recs reduced' }
            }
            'disable_start_bing' {
                Set-WFReg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Search' 'BingSearchEnabled' 0
                Set-WFReg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Search' 'CortanaConsent' 0
                Set-WFReg 'HKCU:\Software\Policies\Microsoft\Windows\Explorer' 'DisableSearchBoxSuggestions' 1
                return @{ Ok = $true; Detail = 'Start Bing off' }
            }
            'disable_start_recs' {
                Set-WFReg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' 'Start_IrisRecommendations' 0
                Set-WFReg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' 'Start_AccountNotifications' 0
                Set-WFReg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager' 'SystemPaneSuggestionsEnabled' 0
                Set-WFReg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager' 'SubscribedContent-338388Enabled' 0
                Set-WFReg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager' 'SubscribedContent-338389Enabled' 0
                Set-WFReg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager' 'SubscribedContent-353694Enabled' 0
                Set-WFReg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager' 'SubscribedContent-353696Enabled' 0
                return @{ Ok = $true; Detail = 'Start recommendations off' }
            }
            'remove_widgets' {
                Set-WFReg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' 'TaskbarDa' 0
                Set-WFReg 'HKLM:\SOFTWARE\Policies\Microsoft\Dsh' 'AllowNewsAndInterests' 0
                return @{ Ok = $true; Detail = 'Widgets off' }
            }
            'block_adobe_urls' {
                $hosts = Join-Path $env:SystemRoot 'System32\drivers\etc\hosts'
                $block = @(
                    '0.0.0.0 adobe.com',
                    '0.0.0.0 www.adobe.com',
                    '0.0.0.0 adobeireg.com',
                    '0.0.0.0 ic.adobeireg.com',
                    '0.0.0.0 genuine.adobe.com',
                    '0.0.0.0 prod.adobegenuine.com',
                    '0.0.0.0 assets.adobedtm.com',
                    '0.0.0.0 lmlicenses.wip4.adobe.com',
                    '0.0.0.0 na1r.services.adobe.com',
                    '0.0.0.0 hlrcv.stage.adobe.com'
                )
                $cur = @()
                if (Test-Path -LiteralPath $hosts) {
                    $cur = Get-Content -LiteralPath $hosts -ErrorAction SilentlyContinue
                }
                $added = 0
                foreach ($line in $block) {
                    $hit = $false
                    foreach ($c in $cur) {
                        if ($c -match [regex]::Escape(($line -split '\s+')[-1])) { $hit = $true; break }
                    }
                    if (-not $hit) {
                        Add-Content -LiteralPath $hosts -Value $line -Encoding ASCII
                        $added++
                    }
                }
                return @{ Ok = $true; Detail = "hosts +$added Adobe blocks" }
            }
            'debloat_brave' {
                # Policy-style Brave defaults where possible; user profile may still need first-run
                $paths = @(
                    'HKLM:\SOFTWARE\Policies\BraveSoftware\Brave',
                    'HKCU:\Software\Policies\BraveSoftware\Brave'
                )
                foreach ($bp in $paths) {
                    Set-WFReg $bp 'BraveRewardsDisabled' 1
                    Set-WFReg $bp 'BraveWalletDisabled' 1
                    Set-WFReg $bp 'BraveVPNDisabled' 1
                    Set-WFReg $bp 'TorDisabled' 1
                    Set-WFReg $bp 'PasswordManagerEnabled' 0
                }
                return @{ Ok = $true; Detail = 'Brave policy debloat applied (best-effort)' }
            }
            'dns_adguard' {
                $dns = @('94.140.14.14', '94.140.15.15')
                $adapters = Get-NetAdapter -ErrorAction SilentlyContinue | Where-Object { $_.Status -eq 'Up' }
                $n = 0
                foreach ($a in $adapters) {
                    try {
                        Set-DnsClientServerAddress -InterfaceIndex $a.ifIndex -ServerAddresses $dns -ErrorAction Stop
                        $n++
                    } catch {}
                }
                return @{ Ok = ($n -gt 0); Detail = "AdGuard DNS on $n adapter(s)" }
            }
            'disable_launch_tracking' {
                Set-WFReg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' 'Start_TrackProgs' 0
                Set-WFReg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' 'Start_TrackDocs' 0
                return @{ Ok = $true; Detail = 'Launch tracking off' }
            }
            'disable_feedback_welcome' {
                Set-WFReg 'HKCU:\Software\Microsoft\Siuf\Rules' 'NumberOfSIUFInPeriod' 0
                Set-WFReg 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\CloudContent' 'DisableSoftLanding' 1
                Set-WFReg 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\CloudContent' 'DisableWindowsSpotlightFeatures' 1
                Set-WFReg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager' 'SubscribedContent-310093Enabled' 0
                return @{ Ok = $true; Detail = 'Feedback/welcome reduced' }
            }
            'disable_app_launch_tracking' {
                Set-WFReg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' 'Start_TrackProgs' 0
                return @{ Ok = $true; Detail = 'App launch tracking off' }
            }
            'disable_tailored_experiences' {
                Set-WFReg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Privacy' 'TailoredExperiencesWithDiagnosticDataEnabled' 0
                Set-WFReg 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\CloudContent' 'DisableTailoredExperiencesWithDiagnosticData' 1
                Set-WFReg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\AdvertisingInfo' 'Enabled' 0
                return @{ Ok = $true; Detail = 'Tailored experiences off' }
            }
            'hide_task_view' {
                Set-WFReg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' 'ShowTaskViewButton' 0
                return @{ Ok = $true; Detail = 'Task View hidden' }
            }
            'hide_copilot' {
                Set-WFReg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' 'ShowCopilotButton' 0
                Set-WFReg 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsCopilot' 'TurnOffWindowsCopilot' 1
                return @{ Ok = $true; Detail = 'Copilot button/policy off' }
            }
            'search_icon_only' {
                # 0 = hide, 1 = icon only, 2 = box, 3 = auto
                Set-WFReg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Search' 'SearchboxTaskbarMode' 1
                return @{ Ok = $true; Detail = 'Search icon only' }
            }
            'disable_peek' {
                Set-WFReg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' 'DisablePreviewDesktop' 1
                return @{ Ok = $true; Detail = 'Peek off' }
            }
            'disable_aero_shake' {
                Set-WFReg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' 'DisallowShaking' 1
                return @{ Ok = $true; Detail = 'Aero Shake off' }
            }
            'explorer_this_pc' {
                # 1 = This PC
                Set-WFReg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' 'LaunchTo' 1
                return @{ Ok = $true; Detail = 'Explorer -> This PC' }
            }
            'disable_quick_access_recent' {
                Set-WFReg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer' 'ShowRecent' 0
                Set-WFReg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer' 'ShowFrequent' 0
                return @{ Ok = $true; Detail = 'Quick Access recent off' }
            }
            'explorer_compact' {
                Set-WFReg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' 'UseCompactMode' 1
                return @{ Ok = $true; Detail = 'Compact view on' }
            }
            'disable_explorer_home_gallery' {
                # Hide Gallery / Home pins via known folders + policy where possible
                Set-WFReg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer' 'HubMode' 1
                Set-WFReg 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer' 'HubMode' 1
                # Gallery CLSID hide
                $gallery = 'HKCU:\Software\Classes\CLSID\{e88865ea-0e1c-4e20-9aa6-edcd0212c87c}'
                Set-WFReg $gallery 'System.IsPinnedToNameSpaceTree' 0
                $home = 'HKCU:\Software\Classes\CLSID\{f874310e-b6b7-47dc-bc84-b9e6b38f5903}'
                Set-WFReg $home 'System.IsPinnedToNameSpaceTree' 0
                return @{ Ok = $true; Detail = 'Home/Gallery pinned off (best-effort)' }
            }
            'disable_folder_discovery' {
                Set-WFReg 'HKCU:\Software\Classes\Local Settings\Software\Microsoft\Windows\Shell\Bags\AllFolders\Shell' 'FolderType' 'NotSpecified' 'String'
                return @{ Ok = $true; Detail = 'Folder discovery reduced' }
            }
            'show_extensions_hidden' {
                Set-WFReg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' 'HideFileExt' 0
                Set-WFReg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' 'Hidden' 1
                Set-WFReg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' 'ShowSuperHidden' 0
                return @{ Ok = $true; Detail = 'Extensions + hidden files shown' }
            }
            'classic_context_menu' {
                $p = 'HKCU:\Software\Classes\CLSID\{86ca1aa0-34aa-4e8b-a509-50c905bae2a2}\InprocServer32'
                if (-not (Test-Path -LiteralPath $p)) { New-Item -Path $p -Force | Out-Null }
                Set-ItemProperty -LiteralPath $p -Name '(default)' -Value '' -Force
                return @{ Ok = $true; Detail = 'Classic context menu (restart Explorer)' }
            }
            'end_task_right_click' {
                Set-WFReg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced\TaskbarDeveloperSettings' 'TaskbarEndTask' 1
                return @{ Ok = $true; Detail = 'End Task enabled' }
            }
            'dark_mode' {
                Set-WFReg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize' 'AppsUseLightTheme' 0
                Set-WFReg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize' 'SystemUsesLightTheme' 0
                return @{ Ok = $true; Detail = 'Dark mode on' }
            }
            'disable_sticky_keys' {
                Set-WFReg 'HKCU:\Control Panel\Accessibility\StickyKeys' 'Flags' '506' 'String'
                Set-WFReg 'HKCU:\Control Panel\Accessibility\Keyboard Response' 'Flags' '122' 'String'
                Set-WFReg 'HKCU:\Control Panel\Accessibility\ToggleKeys' 'Flags' '58' 'String'
                return @{ Ok = $true; Detail = 'Sticky Keys popup off' }
            }
            'disable_mouse_accel' {
                # MouseSpeed / Thresholds 0 = no acceleration
                Set-WFReg 'HKCU:\Control Panel\Mouse' 'MouseSpeed' '0' 'String'
                Set-WFReg 'HKCU:\Control Panel\Mouse' 'MouseThreshold1' '0' 'String'
                Set-WFReg 'HKCU:\Control Panel\Mouse' 'MouseThreshold2' '0' 'String'
                return @{ Ok = $true; Detail = 'Mouse acceleration off (sign out may be needed)' }
            }
            'disable_bitlocker' {
                try {
                    $vols = Get-BitLockerVolume -ErrorAction Stop | Where-Object { $_.ProtectionStatus -eq 'On' }
                    if (-not $vols) { return @{ Ok = $true; Detail = 'BitLocker not active' } }
                    foreach ($v in $vols) {
                        Disable-BitLocker -MountPoint $v.MountPoint -ErrorAction SilentlyContinue | Out-Null
                    }
                    return @{ Ok = $true; Detail = 'BitLocker disable requested (decryption may continue)' }
                } catch {
                    return @{ Ok = $false; Detail = $_.Exception.Message }
                }
            }
            'disable_hibernation' {
                & powercfg.exe /hibernate off 2>$null | Out-Null
                return @{ Ok = $true; Detail = 'Hibernation off' }
            }
            'disable_reserved_storage' {
                try {
                    & DISM.exe /Online /Set-ReservedStorageState /State:Disabled 2>&1 | Out-Null
                    return @{ Ok = $true; Detail = 'Reserved storage disabled' }
                } catch {
                    return @{ Ok = $false; Detail = $_.Exception.Message }
                }
            }
            'disable_teredo' {
                & netsh.exe interface teredo set state disabled 2>$null | Out-Null
                return @{ Ok = $true; Detail = 'Teredo disabled' }
            }
            'disable_game_mode' {
                Set-WFReg 'HKCU:\Software\Microsoft\GameBar' 'AutoGameModeEnabled' 0
                Set-WFReg 'HKCU:\Software\Microsoft\GameBar' 'AllowAutoGameMode' 0
                return @{ Ok = $true; Detail = 'Game Mode off' }
            }
            'disable_game_enhancements' {
                Set-WFReg 'HKCU:\System\GameConfigStore' 'GameDVR_DXGIHonorFSEWindowsCompatible' 1
                Set-WFReg 'HKCU:\System\GameConfigStore' 'GameDVR_FSEBehavior' 2
                Set-WFReg 'HKCU:\System\GameConfigStore' 'GameDVR_FSEBehaviorMode' 2
                Set-WFReg 'HKCU:\System\GameConfigStore' 'GameDVR_HonorUserFSEBehaviorMode' 1
                return @{ Ok = $true; Detail = 'Game enhancements reduced' }
            }
            'disable_xbox_overlay' {
                Set-WFReg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\GameDVR' 'AppCaptureEnabled' 0
                Set-WFReg 'HKCU:\System\GameConfigStore' 'GameDVR_Enabled' 0
                Set-WFReg 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\GameDVR' 'AllowGameDVR' 0
                return @{ Ok = $true; Detail = 'Xbox overlay / GameDVR off' }
            }
            'disable_windows_ai' {
                Set-WFReg 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsCopilot' 'TurnOffWindowsCopilot' 1
                Set-WFReg 'HKCU:\Software\Policies\Microsoft\Windows\WindowsCopilot' 'TurnOffWindowsCopilot' 1
                Set-WFReg 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsAI' 'DisableAIDataAnalysis' 1
                Set-WFReg 'HKCU:\Software\Policies\Microsoft\Windows\WindowsAI' 'DisableAIDataAnalysis' 1
                return @{ Ok = $true; Detail = 'Windows AI / Copilot policies on' }
            }
            'services_manual_safe' {
                $svc = @(
                    'DiagTrack', 'dmwappushservice', 'SysMain', 'WSearch',
                    'XblAuthManager', 'XblGameSave', 'XboxGipSvc', 'XboxNetApiSvc',
                    'MapsBroker', 'lfsvc', 'SharedAccess', 'RemoteRegistry',
                    'RemoteAccess', 'WbioSrvc', 'WMPNetworkSvc', 'WerSvc'
                )
                $ok = 0; $fail = 0
                foreach ($s in $svc) {
                    try {
                        $svcObj = Get-Service -Name $s -ErrorAction Stop
                        if ($svcObj.StartType -ne 'Disabled') {
                            Set-Service -Name $s -StartupType Manual -ErrorAction Stop
                        }
                        if ($svcObj.Status -eq 'Running') {
                            Stop-Service -Name $s -Force -ErrorAction SilentlyContinue
                        }
                        $ok++
                    } catch { $fail++ }
                }
                return @{ Ok = $true; Detail = "Services manual: $ok ok, $fail skip" }
            }
            'ultimate_performance' {
                # Duplicate Ultimate Performance scheme if missing
                $out = & powercfg.exe -duplicatescheme e9a42b02-d5df-448d-aa00-03f14749eb61 2>&1 | Out-String
                $guid = $null
                if ($out -match '([0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12})') {
                    $guid = $Matches[1]
                } else {
                    # already exists - find it
                    $list = & powercfg.exe /list 2>&1 | Out-String
                    if ($list -match 'Ultimate Performance.*?([0-9a-fA-F-]{36})' -or $list -match '([0-9a-fA-F-]{36}).*Ultimate') {
                        $guid = $Matches[1]
                    }
                    # brute: look for known ultimate
                    foreach ($line in ($list -split "`n")) {
                        if ($line -match 'Ultimate' -and $line -match '([0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12})') {
                            $guid = $Matches[1]
                        }
                    }
                }
                if ($guid) {
                    & powercfg.exe /setactive $guid 2>$null | Out-Null
                    # Prefer max performance on AC
                    & powercfg.exe /change monitor-timeout-ac 0 2>$null | Out-Null
                    & powercfg.exe /change disk-timeout-ac 0 2>$null | Out-Null
                    & powercfg.exe /change standby-timeout-ac 0 2>$null | Out-Null
                    & powercfg.exe /change hibernate-timeout-ac 0 2>$null | Out-Null
                    return @{ Ok = $true; Detail = "Ultimate Performance active ($guid)" }
                }
                # Fallback: High performance
                & powercfg.exe /setactive 8c5e7fda-e8bf-4a96-9a85-a6e23a8c635c 2>$null | Out-Null
                return @{ Ok = $true; Detail = 'Ultimate not found; High performance set' }
            }
            'enable_hags' {
                Set-WFReg 'HKLM:\SYSTEM\CurrentControlSet\Control\GraphicsDrivers' 'HwSchMode' 2
                return @{ Ok = $true; Detail = 'HAGS enabled (reboot to apply)' }
            }
            'disable_gamedvr' {
                Set-WFReg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\GameDVR' 'AppCaptureEnabled' 0
                Set-WFReg 'HKCU:\System\GameConfigStore' 'GameDVR_Enabled' 0
                Set-WFReg 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\GameDVR' 'AllowGameDVR' 0
                return @{ Ok = $true; Detail = 'GameDVR off' }
            }
            'nvidia_max_perf' {
                # Best-effort: power management via NV profile is not fully scriptable without nvidia-smi/inspector
                Set-WFReg 'HKLM:\SYSTEM\CurrentControlSet\Control\GraphicsDrivers' 'PlatformSupportMiracast' 0
                $nvsmi = @(
                    "${env:ProgramFiles}\NVIDIA Corporation\NVSMI\nvidia-smi.exe",
                    "${env:ProgramFiles(x86)}\NVIDIA Corporation\NVSMI\nvidia-smi.exe"
                ) | Where-Object { Test-Path $_ } | Select-Object -First 1
                if ($nvsmi) {
                    & $nvsmi -pm 1 2>$null | Out-Null
                    return @{ Ok = $true; Detail = 'nvidia-smi persistence / best-effort max perf' }
                }
                return @{ Ok = $true; Detail = 'NVIDIA App not scripted; set Prefer Max Performance in NVIDIA App manually if needed' }
            }
            'disable_wifi_sense' {
                Set-WFReg 'HKLM:\SOFTWARE\Microsoft\WcmSvc\wifinetworkmanager\config' 'AutoConnectAllowedOEM' 0
                Set-WFReg 'HKLM:\SOFTWARE\Microsoft\PolicyManager\default\WiFi\AllowWiFiHotSpotReporting' 'value' 0
                Set-WFReg 'HKLM:\SOFTWARE\Microsoft\PolicyManager\default\WiFi\AllowAutoConnectToWiFiSenseHotspots' 'value' 0
                return @{ Ok = $true; Detail = 'Wi-Fi Sense / hotspot junk off' }
            }
            'block_promoted_store_apps' {
                Set-WFReg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager' 'SilentInstalledAppsEnabled' 0
                Set-WFReg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager' 'PreInstalledAppsEnabled' 0
                Set-WFReg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager' 'OemPreInstalledAppsEnabled' 0
                Set-WFReg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager' 'SoftLandingEnabled' 0
                return @{ Ok = $true; Detail = 'Promoted Store auto-install blocked' }
            }
            'remove_edge' {
                return (Remove-WinFormatEdge)
            }
            'remove_onedrive' {
                return (Remove-WinFormatOneDrive)
            }
            'remove_ms_bloat' {
                return (Remove-WinFormatMsBloat)
            }
            'remove_xbox' {
                return (Remove-WinFormatXbox)
            }
            'remove_games' {
                return (Remove-WinFormatGames)
            }
            'keyboard_lock' {
                return (Invoke-WinFormatKeyboardLock)
            }
            'disable_suggestion_toasts' {
                Set-WFReg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\PushNotifications' 'ToastEnabled' 1
                Set-WFReg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager' 'SoftLandingEnabled' 0
                Set-WFReg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\UserProfileEngagement' 'ScoobeSystemSettingEnabled' 0
                Set-WFReg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' 'ShowSyncProviderNotifications' 0
                return @{ Ok = $true; Detail = 'Suggestion noise reduced' }
            }
            'sync_clock' {
                try {
                    Set-Service W32Time -StartupType Automatic -ErrorAction SilentlyContinue
                    Start-Service W32Time -ErrorAction SilentlyContinue
                    & w32tm.exe /resync /force 2>$null | Out-Null
                    return @{ Ok = $true; Detail = 'Clock resync requested' }
                } catch {
                    return @{ Ok = $false; Detail = $_.Exception.Message }
                }
            }
            'disable_storage_sense' {
                Set-WFReg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\StorageSense\Parameters\StoragePolicy' '01' 0
                Set-WFReg 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\StorageSense' 'AllowStorageSenseGlobal' 0
                return @{ Ok = $true; Detail = 'Storage Sense off' }
            }
            'gentle_update_restarts' {
                Set-WFReg 'HKLM:\SOFTWARE\Microsoft\WindowsUpdate\UX\Settings' 'UxOption' 1
                Set-WFReg 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU' 'NoAutoRebootWithLoggedOnUsers' 1
                Set-WFReg 'HKLM:\SOFTWARE\Microsoft\WindowsUpdate\UX\Settings' 'IsExpedited' 0
                return @{ Ok = $true; Detail = 'Update restarts gentler' }
            }
            'windows_update_then_rescan' {
                return (Invoke-WinFormatUpdateAndRescan)
            }
            default {
                return @{ Ok = $false; Detail = "Unknown tweak id: $Id" }
            }
        }
    } catch {
        return @{ Ok = $false; Detail = $_.Exception.Message }
    }
}

function Remove-WinFormatAppxPatterns {
    param([string[]]$Patterns, [string[]]$KeepContains)

    $removed = 0
    $skipped = 0
    $pkgs = @()
    try { $pkgs += Get-AppxPackage -AllUsers -ErrorAction SilentlyContinue } catch {
        $pkgs += Get-AppxPackage -ErrorAction SilentlyContinue
    }
    foreach ($pkg in $pkgs) {
        $name = $pkg.Name
        $keep = $false
        foreach ($k in $KeepContains) {
            if ($name -like "$k*") { $keep = $true; break }
        }
        if ($keep) { $skipped++; continue }
        $match = $false
        foreach ($pat in $Patterns) {
            if ($name -like $pat) { $match = $true; break }
        }
        if (-not $match) { continue }
        try {
            Remove-AppxPackage -Package $pkg.PackageFullName -ErrorAction Stop
            $removed++
        } catch {
            try {
                Remove-AppxPackage -Package $pkg.PackageFullName -AllUsers -ErrorAction Stop
                $removed++
            } catch { $skipped++ }
        }
    }
    return @{ Removed = $removed; Skipped = $skipped }
}

function Remove-WinFormatMsBloat {
    $keep = Get-WinFormatMsKeepList
    $patterns = Get-WinFormatMsRemovePatterns
    $r = Remove-WinFormatAppxPatterns -Patterns $patterns -KeepContains $keep
    return @{ Ok = $true; Detail = "MS bloat removed=$($r.Removed) skipped=$($r.Skipped)" }
}

function Remove-WinFormatXbox {
    $patterns = @(
        'Microsoft.Xbox*',
        'Microsoft.GamingApp',
        'Microsoft.XboxGameOverlay',
        'Microsoft.XboxGamingOverlay',
        'Microsoft.XboxIdentityProvider',
        'Microsoft.XboxSpeechToTextOverlay',
        'Microsoft.Xbox.TCUI'
    )
    $r = Remove-WinFormatAppxPatterns -Patterns $patterns -KeepContains @('Microsoft.WindowsStore')
    foreach ($s in @('XblAuthManager','XblGameSave','XboxGipSvc','XboxNetApiSvc')) {
        try { Set-Service $s -StartupType Disabled -ErrorAction SilentlyContinue; Stop-Service $s -Force -ErrorAction SilentlyContinue } catch {}
    }
    return @{ Ok = $true; Detail = "Xbox removed=$($r.Removed)" }
}

function Remove-WinFormatGames {
    $patterns = @(
        'Microsoft.MicrosoftSolitaireCollection',
        'Microsoft.MicrosoftMahjong',
        'Microsoft.MicrosoftMinesweeper',
        'Microsoft.XboxApp',
        'king.com.*',
        'CandyCrush*',
        'BubbleWitch*',
        'Disney*',
        'MarchofEmpires*',
        'Royal Revolt*',
        'FarmVille*',
        'MinecraftUWP',
        'Microsoft.GamingApp'
    )
    $r = Remove-WinFormatAppxPatterns -Patterns $patterns -KeepContains @('Microsoft.WindowsStore','Microsoft.WindowsCalculator')
    return @{ Ok = $true; Detail = "Games removed=$($r.Removed)" }
}

function Remove-WinFormatOneDrive {
    try {
        $od = @(
            "$env:SystemRoot\System32\OneDriveSetup.exe",
            "$env:SystemRoot\SysWOW64\OneDriveSetup.exe"
        ) | Where-Object { Test-Path $_ } | Select-Object -First 1
        Get-Process OneDrive -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
        if ($od) { & $od /uninstall 2>$null | Out-Null }
        Set-WFReg 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\OneDrive' 'DisableFileSyncNGSC' 1
        return @{ Ok = $true; Detail = 'OneDrive uninstall requested' }
    } catch {
        return @{ Ok = $false; Detail = $_.Exception.Message }
    }
}

function Remove-WinFormatEdge {
    # Dangerous: attempt installer-based remove; keep WebView2
    try {
        $setup = Get-ChildItem -Path "${env:ProgramFiles(x86)}\Microsoft\Edge\Application" -Filter 'setup.exe' -Recurse -ErrorAction SilentlyContinue |
            Select-Object -First 1
        if (-not $setup) {
            $setup = Get-ChildItem -Path "$env:ProgramFiles\Microsoft\Edge\Application" -Filter 'setup.exe' -Recurse -ErrorAction SilentlyContinue |
                Select-Object -First 1
        }
        if ($setup) {
            & $setup.FullName --uninstall --system-level --verbose-logging --force-uninstall 2>$null | Out-Null
            return @{ Ok = $true; Detail = 'Edge uninstall invoked (WebView2 kept if separate)' }
        }
        return @{ Ok = $false; Detail = 'Edge setup.exe not found' }
    } catch {
        return @{ Ok = $false; Detail = $_.Exception.Message }
    }
}

function Invoke-WinFormatKeyboardLock {
    # en-US + pt-BR, kill extra preloads, disable language hotkeys
    try {
        $langs = New-WinUserLanguageList -Language 'en-US'
        $langs.Add('pt-BR')
        # Prefer Brazilian layout on en-US tip if available
        try {
            $langs[0].InputMethodTips.Clear()
            $langs[0].InputMethodTips.Add('0409:00000409') | Out-Null
        } catch {}
        try {
            if ($langs.Count -gt 1) {
                $langs[1].InputMethodTips.Clear()
                $langs[1].InputMethodTips.Add('0416:00000416') | Out-Null
            }
        } catch {}
        Set-WinUserLanguageList -LanguageList $langs -Force

        # Preload cleanup - keep 00000409 and 00000416
        $preload = 'HKCU:\Keyboard Layout\Preload'
        if (Test-Path $preload) {
            $props = Get-ItemProperty -Path $preload
            foreach ($p in $props.PSObject.Properties) {
                if ($p.Name -match '^\d+$') {
                    Remove-ItemProperty -Path $preload -Name $p.Name -ErrorAction SilentlyContinue
                }
            }
        } else {
            New-Item -Path $preload -Force | Out-Null
        }
        Set-WFReg $preload '1' '00000409' 'String'
        Set-WFReg $preload '2' '00000416' 'String'

        # Disable language hotkeys (Layout Hotkey)
        $toggle = 'HKCU:\Keyboard Layout\Toggle'
        Set-WFReg $toggle 'Hotkey' '3' 'String'
        Set-WFReg $toggle 'Language Hotkey' '3' 'String'
        Set-WFReg $toggle 'Layout Hotkey' '3' 'String'

        return @{ Ok = $true; Detail = 'Keyboard locked en-US + pt-BR; hotkeys off' }
    } catch {
        return @{ Ok = $false; Detail = $_.Exception.Message }
    }
}

function Invoke-WinFormatUpdateAndRescan {
    try {
        # Trigger update scan (best-effort, non-blocking long install)
        try {
            $session = New-Object -ComObject Microsoft.Update.Session
            $searcher = $session.CreateUpdateSearcher()
            $null = $searcher.Search("IsInstalled=0 and Type='Software'")
        } catch {}
        try {
            Start-Process 'UsoClient.exe' -ArgumentList 'StartScan' -WindowStyle Hidden -ErrorAction SilentlyContinue
        } catch {}

        # Re-scan bloat that often returns
        $r = Remove-WinFormatMsBloat
        $g = Remove-WinFormatGames
        return @{ Ok = $true; Detail = "Update scan started; rescan: $($r.Detail); $($g.Detail)" }
    } catch {
        return @{ Ok = $false; Detail = $_.Exception.Message }
    }
}

function Restart-WinFormatExplorer {
    try {
        Get-Process explorer -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
        Start-Sleep -Milliseconds 800
        Start-Process explorer.exe
        return $true
    } catch { return $false }
}
