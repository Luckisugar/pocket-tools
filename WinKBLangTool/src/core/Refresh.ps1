function Invoke-WinKBLangSoftRefresh {
    <#
    .SYNOPSIS
      Best-effort refresh of the input language bar without reboot.
      Optionally re-stamps Preload after refresh (Windows rewrites it often).
    #>
    param(
        [string[]]$PreloadIds = @(),
        [bool]$ClearSubstitutes = $true,
        [bool]$SkipLanguageReapply = $false
    )

    $notes = New-Object System.Collections.Generic.List[string]
    $warnings = New-Object System.Collections.Generic.List[string]

    if (-not $SkipLanguageReapply) {
        try {
            $list = Get-WinUserLanguageList
            if ($list) {
                $warnVar = $null
                Set-WinUserLanguageList -LanguageList $list -Force -WarningVariable warnVar -WarningAction SilentlyContinue
                $notes.Add('Re-applied current WinUserLanguageList.') | Out-Null
                foreach ($w in @($warnVar)) {
                    if ($null -eq $w) { continue }
                    $msg = if ($w -is [System.Management.Automation.WarningRecord]) { [string]$w.Message } else { [string]$w }
                    if ($msg) {
                        $warnings.Add($msg) | Out-Null
                        $notes.Add("WARNING: $msg") | Out-Null
                    }
                }
            }
        } catch {
            $notes.Add("Language list re-apply skipped: $($_.Exception.Message)") | Out-Null
        }
    }

    # Restart modern text input host (Win11 language bar)
    foreach ($name in @('TextInputHost', 'ctfmon')) {
        try {
            $procs = Get-Process -Name $name -ErrorAction SilentlyContinue
            if ($procs) {
                $procs | Stop-Process -Force -ErrorAction SilentlyContinue
                $notes.Add("Restarted process: $name") | Out-Null
            }
        } catch {
            $notes.Add("Could not restart ${name}: $($_.Exception.Message)") | Out-Null
        }
    }

    try {
        if (-not (Get-Process -Name 'ctfmon' -ErrorAction SilentlyContinue)) {
            Start-Process -FilePath "$env:SystemRoot\System32\ctfmon.exe" -ErrorAction SilentlyContinue
            $notes.Add('Started ctfmon.exe') | Out-Null
        }
    } catch { }

    if ($PreloadIds -and $PreloadIds.Count -gt 0) {
        try {
            Confirm-WinKBLangKeyboardRegistry -PreloadIds $PreloadIds -ClearSubstitutes $ClearSubstitutes
            $notes.Add('Re-stamped Preload after soft refresh.') | Out-Null
        } catch {
            $notes.Add("Preload re-stamp skipped: $($_.Exception.Message)") | Out-Null
        }
    }

    return [pscustomobject]@{
        Success  = $true
        Notes    = @($notes)
        Warnings = @($warnings)
    }
}
