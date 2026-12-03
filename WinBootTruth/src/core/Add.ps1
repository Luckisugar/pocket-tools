function Add-WbtStartupApp {
    param(
        [Parameter(Mandatory)]$Paths,
        [Parameter(Mandatory)][string]$ExePath,
        [string]$DisplayName = '',
        [ValidateSet('HkcuRun', 'StartupFolder')]
        [string]$Method = 'HkcuRun',
        [string]$Arguments = ''
    )

    if (-not (Test-Path -LiteralPath $ExePath -PathType Leaf)) {
        return [pscustomobject]@{ Ok = $false; Detail = "File not found: $ExePath" }
    }

    $exe = (Resolve-Path -LiteralPath $ExePath).Path
    if (-not $DisplayName) {
        $DisplayName = [System.IO.Path]::GetFileNameWithoutExtension($exe)
    }
    # sanitize registry value name
    $safeName = ($DisplayName -replace '[\\/:*?"<>|]', '_').Trim()
    if (-not $safeName) { $safeName = 'CustomApp' }

    $cmd = if ($Arguments) { "`"$exe`" $Arguments" } else { "`"$exe`"" }

    try {
        if ($Method -eq 'HkcuRun') {
            $regPath = 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Run'
            if (-not (Test-Path -LiteralPath $regPath)) {
                New-Item -Path $regPath -Force | Out-Null
            }
            Set-ItemProperty -LiteralPath $regPath -Name $safeName -Value $cmd -Force -ErrorAction Stop
            $snap = New-WbtBackupSnapshot -Paths $Paths -Label "add_$safeName"
            [pscustomobject]@{
                Action = 'Add'; Method = $Method; Name = $safeName; Command = $cmd
                At = (Get-Date).ToString('o')
            } | ConvertTo-Json | Set-Content (Join-Path $snap 'entry.json') -Encoding UTF8
            return [pscustomobject]@{
                Ok = $true
                Detail = "Added HKCU Run: $safeName -> $cmd"
            }
        }

        # Startup folder .lnk
        $folder = [Environment]::GetFolderPath('Startup')
        if (-not $folder) {
            return [pscustomobject]@{ Ok = $false; Detail = 'User Startup folder not found' }
        }
        $lnkPath = Join-Path $folder "$safeName.lnk"
        $sh = New-Object -ComObject WScript.Shell
        $sc = $sh.CreateShortcut($lnkPath)
        $sc.TargetPath = $exe
        if ($Arguments) { $sc.Arguments = $Arguments }
        $sc.WorkingDirectory = [System.IO.Path]::GetDirectoryName($exe)
        $sc.WindowStyle = 1
        $sc.Description = "Added by WinBootTruth"
        $sc.Save()
        $snap = New-WbtBackupSnapshot -Paths $Paths -Label "add_lnk_$safeName"
        [pscustomobject]@{
            Action = 'Add'; Method = $Method; Name = $safeName; Lnk = $lnkPath
            At = (Get-Date).ToString('o')
        } | ConvertTo-Json | Set-Content (Join-Path $snap 'entry.json') -Encoding UTF8
        return [pscustomobject]@{
            Ok = $true
            Detail = "Added Startup folder shortcut: $lnkPath"
        }
    } catch {
        return [pscustomobject]@{ Ok = $false; Detail = $_.Exception.Message }
    }
}
