# App and tweak catalog for WinFormat.
# winget IDs are best-effort; Install module resolves failures cleanly.

function Get-WinFormatAppCatalog {
    return @(
        @{ Id='brave';         Name='Brave Browser';              Category='Browsers';       Winget='Brave.Brave'; Source='winget' }
        @{ Id='discord';       Name='Discord';                     Category='Communications'; Winget='Discord.Discord'; Source='winget' }
        @{ Id='git';           Name='Git';                         Category='Development';    Winget='Git.Git'; Source='winget' }
        @{ Id='python';        Name='Python 3';                    Category='Development';    Winget='Python.Python.3.12'; Source='winget' }
        @{ Id='vscode';        Name='VS Code';                     Category='Development';    Winget='Microsoft.VisualStudioCode'; Source='winget' }
        @{ Id='epic';          Name='Epic Games Launcher';         Category='Games';          Winget='EpicGames.EpicGamesLauncher'; Source='winget' }
        @{ Id='steam';         Name='Steam';                       Category='Games';          Winget='Valve.Steam'; Source='winget' }
        @{ Id='powershell7';   Name='PowerShell 7';                Category='Development';    Winget='Microsoft.PowerShell'; Source='winget' }
        @{ Id='dotnet8';       Name='.NET Desktop Runtime 8';      Category='Runtimes';      Winget='Microsoft.DotNet.DesktopRuntime.8'; Source='winget' }
        @{ Id='vcredist_x64';  Name='Visual C++ 2015-2022 x64';    Category='Runtimes';      Winget='Microsoft.VCRedist.2015+.x64'; Source='winget' }
        @{ Id='vcredist_x86';  Name='Visual C++ 2015-2022 x86';    Category='Runtimes';      Winget='Microsoft.VCRedist.2015+.x86'; Source='winget' }
        @{ Id='paintdotnet';   Name='Paint.NET';                    Category='Media';          Winget='dotPDN.PaintDotNet'; Source='winget' }
        @{ Id='handbrake';     Name='HandBrake';                    Category='Media';          Winget='HandBrake.HandBrake'; Source='winget' }
        @{ Id='notepadpp';     Name='Notepad++';                    Category='Utilities';      Winget='Notepad++.Notepad++'; Source='winget' }
        @{ Id='wmp_legacy';    Name='Windows Media Player Legacy';  Category='Media';          Winget=''; Source='optional_feature'; Feature='WindowsMediaPlayer' }
        @{ Id='obs';           Name='OBS Studio';                   Category='Media';          Winget='OBSProject.OBSStudio'; Source='winget' }
        @{ Id='localsend';     Name='LocalSend';                    Category='Communications'; Winget='LocalSend.LocalSend'; Source='winget' }
        @{ Id='7zip';          Name='7-Zip';                        Category='Utilities';      Winget='7zip.7zip'; Source='winget' }
        @{ Id='parsec';        Name='Parsec';                       Category='Communications'; Winget='Parsec.Parsec'; Source='winget' }
        @{ Id='mwb';           Name='Mouse Without Borders';        Category='Utilities';      Winget='Microsoft.MouseWithoutBorders'; Source='winget' }
        @{ Id='qbittorrent';   Name='qBittorrent';                  Category='Utilities';      Winget='qBittorrent.qBittorrent'; Source='winget' }
        @{ Id='revo';          Name='Revo Uninstaller';             Category='Utilities';      Winget='RevoUninstaller.RevoUninstaller'; Source='winget' }
        @{ Id='losslesscut';   Name='LosslessCut';                  Category='Media';          Winget='ch.LosslessCut'; Source='winget'; AltWinget=@('mifi.losslesscut') }
        @{ Id='ffmpeg';        Name='ffmpeg';                       Category='Media';          Winget='Gyan.FFmpeg'; Source='winget'; AltWinget=@('BtbN.FFmpeg.GPL') }
        @{ Id='nvidia_app';    Name='NVIDIA App';                   Category='Utilities';      Winget='NVIDIA.NVIDIAApp'; Source='winget'; AltWinget=@('NVIDIA.GeForceExperience') }
        @{ Id='grok_build';    Name='Grok Build';                   Category='Development';    Winget='xAI.GrokBuild'; Source='winget' }
    )
}

function Get-WinFormatTweakCatalog {
    # Risk: safe | medium | dangerous
    return @(
        @{ Id='restore_point';                 Name='Create restore point before Apply';           Category='Safety';    Risk='safe';     Mandatory=$true }
        @{ Id='disable_telemetry';              Name='Disable telemetry';                            Category='Privacy';   Risk='safe' }
        @{ Id='disable_cortana';                Name='Disable Cortana';                              Category='Privacy';   Risk='safe' }
        @{ Id='disable_consumer_features';      Name='Disable Consumer Features';                    Category='Privacy';   Risk='safe' }
        @{ Id='disable_delivery_optimization';  Name='Disable Delivery Optimization';               Category='Privacy';   Risk='safe' }
        @{ Id='disable_store_search_recs';      Name='Disable MS Store recommended search';         Category='Privacy';   Risk='safe' }
        @{ Id='disable_start_bing';             Name='Disable Start Menu Bing search';               Category='Privacy';   Risk='safe' }
        @{ Id='disable_start_recs';             Name='Disable Start Menu recommendations';           Category='Privacy';   Risk='safe' }
        @{ Id='remove_widgets';                 Name='Remove Widgets';                               Category='Privacy';   Risk='safe' }
        @{ Id='block_adobe_urls';               Name='Block Adobe URLs (hosts)';                   Category='Privacy';   Risk='medium' }
        @{ Id='debloat_brave';                  Name='Debloat Brave Browser';                        Category='Privacy';   Risk='medium' }
        @{ Id='dns_adguard';                    Name='Set DNS to AdGuard (all adapters)';           Category='Network';   Risk='medium' }
        @{ Id='disable_launch_tracking';        Name='Disable Start/search launch tracking';         Category='Privacy';   Risk='safe' }
        @{ Id='disable_feedback_welcome';       Name='Disable feedback / welcome experience';        Category='Privacy';   Risk='safe' }
        @{ Id='disable_app_launch_tracking';    Name='Disable app launch tracking';                  Category='Privacy';   Risk='safe' }
        @{ Id='disable_tailored_experiences';    Name='Disable tailored experiences';                 Category='Privacy';   Risk='safe' }
        @{ Id='hide_task_view';                 Name='Hide Task View button';                        Category='Taskbar';   Risk='safe' }
        @{ Id='hide_copilot';                   Name='Hide Copilot / Chat button';                   Category='Taskbar';   Risk='safe' }
        @{ Id='search_icon_only';               Name='Taskbar search: icon only';                    Category='Taskbar';   Risk='safe' }
        @{ Id='disable_peek';                   Name='Disable desktop peek';                         Category='Taskbar';   Risk='safe' }
        @{ Id='disable_aero_shake';             Name='Disable Aero Shake';                           Category='Taskbar';   Risk='safe' }
        @{ Id='explorer_this_pc';               Name='File Explorer opens to This PC';               Category='Explorer';  Risk='safe' }
        @{ Id='disable_quick_access_recent';    Name='Disable Quick Access recent/frequent';         Category='Explorer';  Risk='safe' }
        @{ Id='explorer_compact';               Name='Enable Explorer compact view';                 Category='Explorer';  Risk='safe' }
        @{ Id='disable_explorer_home_gallery';  Name='Disable Explorer Home + Gallery';              Category='Explorer';  Risk='safe' }
        @{ Id='disable_folder_discovery';       Name='Disable automatic folder discovery';           Category='Explorer';  Risk='safe' }
        @{ Id='show_extensions_hidden';         Name='Show file extensions + hidden files';          Category='Explorer';  Risk='safe' }
        @{ Id='classic_context_menu';           Name='Classic right-click menu (Win10 style)';      Category='Explorer';  Risk='safe' }
        @{ Id='end_task_right_click';           Name='Enable End Task on taskbar right-click';       Category='Taskbar';   Risk='safe' }
        @{ Id='dark_mode';                      Name='Enable Dark Mode';                             Category='UI';        Risk='safe' }
        @{ Id='disable_sticky_keys';            Name='Disable Sticky Keys popup';                    Category='Input';     Risk='safe' }
        @{ Id='disable_mouse_accel';            Name='Disable mouse acceleration';                   Category='Input';     Risk='safe' }
        @{ Id='disable_bitlocker';              Name='Disable BitLocker (if on)';                   Category='Power';     Risk='dangerous' }
        @{ Id='disable_hibernation';            Name='Disable hibernation';                          Category='Power';     Risk='medium' }
        @{ Id='disable_reserved_storage';       Name='Disable Reserved Storage';                     Category='Power';     Risk='medium' }
        @{ Id='disable_teredo';                 Name='Disable Teredo';                               Category='Network';   Risk='safe' }
        @{ Id='disable_game_mode';              Name='Disable Game Mode';                            Category='Gaming';    Risk='safe' }
        @{ Id='disable_game_enhancements';      Name='Disable Game enhancements';                    Category='Gaming';    Risk='safe' }
        @{ Id='disable_xbox_overlay';           Name='Disable Xbox Game Bar / overlay';              Category='Gaming';    Risk='safe' }
        @{ Id='disable_windows_ai';             Name='Disable Windows AI / Copilot policy';          Category='Privacy';   Risk='safe' }
        @{ Id='services_manual_safe';           Name='Set known-safe services to Manual';            Category='Performance'; Risk='medium' }
        @{ Id='ultimate_performance';           Name='Ultimate Performance power plan';              Category='Performance'; Risk='medium' }
        @{ Id='enable_hags';                    Name='Enable HAGS (GPU scheduling)';                Category='Gaming';    Risk='medium' }
        @{ Id='disable_gamedvr';                Name='Disable GameDVR / captures';                   Category='Gaming';    Risk='safe' }
        @{ Id='nvidia_max_perf';                Name='NVIDIA prefer max performance (best-effort)'; Category='Gaming';    Risk='medium' }
        @{ Id='disable_wifi_sense';             Name='Disable Wi-Fi Sense / hotspot junk';           Category='Network';   Risk='safe' }
        @{ Id='block_promoted_store_apps';      Name='Block auto-install promoted Store apps';       Category='Privacy';   Risk='safe' }
        @{ Id='remove_edge';                    Name='Remove Microsoft Edge (browser)';              Category='Remove';    Risk='dangerous' }
        @{ Id='remove_onedrive';                Name='Remove OneDrive';                             Category='Remove';    Risk='medium' }
        @{ Id='remove_ms_bloat';                Name='Remove MS bloat (keep Store + Calculator)';  Category='Remove';    Risk='dangerous' }
        @{ Id='remove_xbox';                    Name='Remove Xbox apps / services stack';            Category='Remove';    Risk='medium' }
        @{ Id='remove_games';                   Name='Remove preinstalled Microsoft games';         Category='Remove';    Risk='safe' }
        @{ Id='keyboard_lock';                  Name='Lock keyboard: en-US + pt-BR, no ghost cycle'; Category='Input';     Risk='medium' }
        @{ Id='disable_suggestion_toasts';      Name='Disable Windows suggestion toasts';            Category='Privacy';   Risk='safe' }
        @{ Id='sync_clock';                     Name='Sync clock from internet';                     Category='System';    Risk='safe' }
        @{ Id='disable_storage_sense';          Name='Disable Storage Sense';                        Category='System';    Risk='safe' }
        @{ Id='gentle_update_restarts';         Name='Gentler Windows Update restarts';              Category='System';    Risk='safe' }
        @{ Id='windows_update_then_rescan';     Name='Run Windows Update + re-scan for bloat';       Category='System';    Risk='medium' }
    )
}

function Get-WinFormatDefaultPreset {
    param([Parameter(Mandatory)][string]$Root)
    $path = Join-Path $Root 'presets\default.json'
    if (-not (Test-Path -LiteralPath $path)) {
        return @{ apps = @(); tweaks = @() }
    }
    $raw = Get-Content -LiteralPath $path -Raw -Encoding UTF8
    return ($raw | ConvertFrom-Json)
}

function Get-WinFormatMsKeepList {
    # Package family name prefixes / names we never remove
    return @(
        'Microsoft.WindowsStore',
        'Microsoft.StorePurchaseApp',
        'Microsoft.DesktopAppInstaller',
        'Microsoft.WindowsCalculator',
        'Microsoft.SecHealthUI',
        'Microsoft.UI.Xaml',
        'Microsoft.VCLibs',
        'Microsoft.WindowsTerminal',
        'MicrosoftWindows.Client.WebExperience' # keep if store-related; widgets removed separately
    )
}

function Get-WinFormatMsRemovePatterns {
    return @(
        'Microsoft.Bing*',
        'Microsoft.GetHelp',
        'Microsoft.Getstarted',
        'Microsoft.MicrosoftOfficeHub',
        'Microsoft.MicrosoftSolitaireCollection',
        'Microsoft.MicrosoftStickyNotes',
        'Microsoft.People',
        'Microsoft.SkypeApp',
        'Microsoft.Todos',
        'Microsoft.WindowsFeedbackHub',
        'Microsoft.WindowsMaps',
        'Microsoft.WindowsSoundRecorder',
        'Microsoft.ZuneMusic',
        'Microsoft.ZuneVideo',
        'Microsoft.YourPhone',
        'Microsoft.PowerAutomateDesktop',
        'Microsoft.OutlookForWindows',
        'Microsoft.Microsoft3DViewer',
        'Microsoft.MixedReality.Portal',
        'Microsoft.OneConnect',
        'Microsoft.Messaging',
        'Microsoft.Print3D',
        'Microsoft.Wallet',
        'microsoft.windowscommunicationsapps',
        'Microsoft.BingNews',
        'Microsoft.BingWeather',
        'Microsoft.BingSearch',
        'Clipchamp.Clipchamp',
        'MicrosoftTeams*',
        'MSTeams*',
        'Microsoft.Xbox*',
        'Microsoft.GamingApp',
        'Microsoft.XboxGameOverlay',
        'Microsoft.XboxGamingOverlay',
        'Microsoft.XboxIdentityProvider',
        'Microsoft.XboxSpeechToTextOverlay',
        'Microsoft.Xbox.TCUI',
        'king.com.*',
        'Disney*',
        'Spotify*',
        'Facebook*',
        'Instagram*',
        'TikTok*',
        'Amazon*',
        'Netflix*',
        'CandyCrush*',
        'BubbleWitch*',
        'MarchofEmpires*',
        'EclipseManager*',
        'ActiproSoftware*',
        'AdobePhotoshopExpress*',
        'Duolingo*',
        'PandoraMedia*',
        'FarmVille*',
        'Royal Revolt*',
        'Sway*',
        'Microsoft.549981C3F5F10' # Cortana
    )
}

