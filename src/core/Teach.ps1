function Get-WbtTeachText {
    param(
        [Parameter(Mandatory)]$Entry,
        [hashtable]$Strings = @{}
    )
    $key = $Entry.TeachKey
    if (-not $key) { $key = $Entry.Type }
    $name = $Entry.Name
    $loc = $Entry.Location
    $cmd = $Entry.Command

    $map = @{
        Run = @"
How to disable: Run key

This app is registered in the registry Run key so Windows starts it at logon.

Location: $loc
Value name: $name
Command: $cmd

Manual steps:
1. Press Win+R, type regedit, Enter
2. Go to: $loc
3. Right-click the value named "$name" -> Delete
   (or use Task Manager -> Startup apps if it appears there)

WinBootTruth can remove it for you (Disable) and keep a backup under backups\ and disabled-state.json.
"@
        RunOnce = @"
How to disable: RunOnce

RunOnce entries run once then usually remove themselves. Location: $loc
If it keeps coming back, something re-creates it (installer/updater).
"@
        StartupFolder = @"
How to disable: Startup folder

Windows runs everything in the Startup folder at logon.

Folder: $loc
Item: $name

Manual: open the folder (Win+R -> shell:startup or shell:common startup) and delete/move the shortcut.
WinBootTruth Disable moves it into the tool backups\ folder so you can Enable later.
"@
        ScheduledTask = @"
How to disable: Scheduled Task

Many apps hide here instead of Startup apps.

Task: $loc
Action: $cmd

Manual:
1. Win+R -> taskschd.msc
2. Find the task path/name above
3. Right-click -> Disable

Or PowerShell (Admin if needed):
Disable-ScheduledTask -TaskName '$($Entry.Meta.TaskName)' -TaskPath '$($Entry.Meta.TaskPath)'
"@
        Service = @"
How to disable: Windows Service

Automatic services start at boot (before or with logon).

Service location: $loc
Path: $cmd

WARNING: Disabling the wrong service can break Windows, networking, audio, etc.
Only disable third-party junk you recognize.

Manual:
1. Win+R -> services.msc
2. Find the service -> Properties -> Startup type: Disabled
3. Stop the service if running

Prefer Admin for this action in WinBootTruth.
"@
        Winlogon = @"
How to disable: Winlogon (advanced / risky)

Userinit/Shell are core logon pieces. Do NOT delete normal values
(userinit.exe, explorer.exe) or you may brick the desktop logon.

Location: $loc
Value: $name = $cmd

Only remove unknown EXTRA programs appended with commas.
Prefer a restore point + offline registry edit if unsure.
WinBootTruth will not auto-disable these.
"@
        ExplorerRun = @"
How to disable: Explorer Run policy key

Similar to Run keys but under Explorer/Policies.
Location: $loc
"@
        Load = @"
How to disable: HKCU Load value

Legacy autostart via:
HKCU\Software\Microsoft\Windows NT\CurrentVersion\Windows -> Load

Clear or remove the Load value in regedit.
"@
        AppInit = @"
How to disable: AppInit_DLLs

DLLs injected into processes - often malware/old software.
Location: $loc
Value: AppInit_DLLs

Also check LoadAppInit_DLLs = 0 under the same key.
Requires Admin. Research before removing.
"@
        IFEO = @"
How to disable: Image File Execution Options (Debugger)

A Debugger value under IFEO forces another program to launch when the target starts.
Often malware or old shims.

Location: $loc
Remove the Debugger value in regedit (Admin).
"@
        ActiveSetup = @"
How to disable: Active Setup

Runs once per user profile for installed components.
Location: $loc
StubPath: $cmd

Usually leave Microsoft entries alone. Removing third-party stubs needs Admin + care.
"@
        WmiConsumer = @"
How to disable: WMI Event Consumer

Permanent WMI subscriptions can re-launch programs on events.
Namespace: root\subscription
Name: $name
Command: $cmd

Manual: use wbemtest / PowerShell to remove CommandLineEventConsumer + binding.
This is advanced; search "remove WMI event consumer" or use Autoruns (Sysinternals).
"@
        LogonScript = @"
How to disable: User logon script (UserInitMprLogonScript)

Environment value that runs a script at logon.
Location: $loc
"@
        UwpStartup = @"
How to disable: UWP / Store app startup task

Modern apps register StartupTasks in package registry state.
You can also: Settings -> Apps -> Startup (Windows 11).

Registry state path: $loc
"@
        PolicyRun = @"
How to disable: Policy Run key

Group Policy or software wrote a forced Run entry.
Location: $loc
May be re-applied by domain GPO on next refresh.
"@
    }

    if ($map.ContainsKey($key)) { return $map[$key].Trim() }
    return @"
How to disable: $key

Name: $name
Type: $($Entry.Type)
Location: $loc
Command: $cmd

WinBootTruth has no safe one-click handler for this type.
Use the location above (regedit / taskschd / services.msc) or Sysinternals Autoruns for a second opinion.
"@.Trim()
}
