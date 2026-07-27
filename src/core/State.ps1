function Get-WinKBLangStatePath {
    param([string]$Root)
    Join-Path $Root 'last-apply.txt'
}

function Save-WinKBLangLastApply {
    param(
        [string]$Root,
        [hashtable]$Plan
    )
    $path = Get-WinKBLangStatePath -Root $Root
    $tips = @($Plan.InputMethodTips) -join ','
    $preload = @($Plan.PreloadIds) -join ','
    $langs = @($Plan.LanguageTags) -join ','
    $lines = @(
        'WinKBLang-LastApply=1'
        "Timestamp=$((Get-Date).ToString('o'))"
        "Mode=$($Plan.Mode)"
        "LanguageTags=$langs"
        "InputMethodTips=$tips"
        "Preload=$preload"
        "HotkeysDisabled=$($Plan.DisableHotkeys)"
        "ClearSubstitutes=$($Plan.ClearSubstitutes)"
        "FixDefault=$($Plan.FixDefault)"
    )
    Set-Content -LiteralPath $path -Value $lines -Encoding UTF8
    return $path
}

function Read-WinKBLangLastApply {
    param([string]$Root)
    $path = Get-WinKBLangStatePath -Root $Root
    if (-not (Test-Path -LiteralPath $path)) { return $null }
    $map = @{}
    Get-Content -LiteralPath $path -ErrorAction SilentlyContinue | ForEach-Object {
        if ($_ -match '^\s*([^#=]+)=(.*)$') {
            $map[$Matches[1].Trim()] = $Matches[2].Trim()
        }
    }
    if (-not $map.ContainsKey('WinKBLang-LastApply')) { return $null }
    return [pscustomobject]@{
        Path              = $path
        Timestamp         = $map['Timestamp']
        Mode              = $map['Mode']
        LanguageTags      = @(($map['LanguageTags'] -split ',') | Where-Object { $_ })
        InputMethodTips   = @(($map['InputMethodTips'] -split ',') | Where-Object { $_ } | ForEach-Object { $_.ToLowerInvariant() })
        Preload           = @(($map['Preload'] -split ',') | Where-Object { $_ } | ForEach-Object { $_.ToUpperInvariant() })
        HotkeysDisabled   = ($map['HotkeysDisabled'] -eq 'True' -or $map['HotkeysDisabled'] -eq 'true')
        ClearSubstitutes  = ($map['ClearSubstitutes'] -eq 'True' -or $map['ClearSubstitutes'] -eq 'true')
        FixDefault        = ($map['FixDefault'] -eq 'True' -or $map['FixDefault'] -eq 'true')
        Raw               = $map
    }
}

function Get-WinKBLangLastBootTime {
    # Detectable via OS last boot time (WMI/CIM).
    try {
        return [datetime](Get-CimInstance -ClassName Win32_OperatingSystem -ErrorAction Stop).LastBootUpTime
    } catch {
        try {
            $w = Get-WmiObject -Class Win32_OperatingSystem -ErrorAction Stop
            return [System.Management.ManagementDateTimeConverter]::ToDateTime($w.LastBootUpTime)
        } catch {
            return $null
        }
    }
}

function Get-WinKBLangRebootInfoSinceApply {
    param([string]$ApplyTimestamp)
    $boot = Get-WinKBLangLastBootTime
    $applyDt = $null
    if ($ApplyTimestamp) {
        try { $applyDt = [datetime]::Parse($ApplyTimestamp, $null, [System.Globalization.DateTimeStyles]::RoundtripKind) } catch {
            try { $applyDt = [datetime]$ApplyTimestamp } catch { $applyDt = $null }
        }
    }

    if (-not $boot -or -not $applyDt) {
        return [pscustomobject]@{
            Known            = $false
            RebootedSinceApply = $null
            LastBoot         = $boot
            ApplyTime        = $applyDt
            StatusPhrase     = 'Did you restart the machine??'
            Detail           = 'Could not compare boot time to last apply.'
        }
    }

    # Boot after apply (with 30s slack for clock/file write race) => rebooted since apply
    $rebooted = $boot -gt $applyDt.AddSeconds(-30)
    if ($rebooted) {
        $phrase = "PC rebooted since apply (boot $($boot.ToString('g')))."
    } else {
        $phrase = "No reboot detected since apply (last boot $($boot.ToString('g'))). Did you restart the machine??"
    }
    return [pscustomobject]@{
        Known              = $true
        RebootedSinceApply = $rebooted
        LastBoot           = $boot
        ApplyTime          = $applyDt
        StatusPhrase       = $phrase
        Detail             = $phrase
    }
}

function Compare-WinKBLangLastApply {
    param(
        [string]$Root,
        $Diag
    )
    $last = Read-WinKBLangLastApply -Root $Root
    if (-not $last) {
        return [pscustomobject]@{
            Status     = 'None'
            Message    = 'No prior apply in this folder (last-apply.txt missing).'
            Last       = $null
            Diffs      = @()
            RebootInfo = $null
        }
    }

    $reboot = Get-WinKBLangRebootInfoSinceApply -ApplyTimestamp $last.Timestamp

    $diffs = New-Object System.Collections.Generic.List[string]
    $liveTips = @($Diag.InputMethodTips | ForEach-Object { $_.ToLowerInvariant() } | Sort-Object -Unique)
    $wantTips = @($last.InputMethodTips | ForEach-Object { $_.ToLowerInvariant() } | Sort-Object -Unique)
    if (($liveTips -join '|') -ne ($wantTips -join '|')) {
        $diffs.Add("InputMethodTips live=[$($liveTips -join ', ')] want=[$($wantTips -join ', ')]") | Out-Null
    }

    # Effective Preload = apply Substitutes map (Windows often stores 00000409 + substitute)
    $livePreRaw = @($Diag.PreloadUserOrdered | ForEach-Object { $_.ToUpperInvariant().PadLeft(8, '0') })
    $livePre = @($livePreRaw | ForEach-Object {
            $key = $_
            $mapped = $null
            if ($Diag.SubstitutesUser) {
                foreach ($sk in @($Diag.SubstitutesUser.Keys)) {
                    if ([string]$sk -eq $key -or ([string]$sk).ToUpperInvariant().PadLeft(8, '0') -eq $key) {
                        $mapped = [string]$Diag.SubstitutesUser[$sk]
                        break
                    }
                }
            }
            if ($mapped) { $mapped.ToUpperInvariant().PadLeft(8, '0') } else { $key }
        })
    $wantPre = @($last.Preload | ForEach-Object { $_.ToUpperInvariant().PadLeft(8, '0') })
    if (($livePre -join '|') -ne ($wantPre -join '|')) {
        $diffs.Add("Preload live=[$($livePreRaw -join ', ')] effective=[$($livePre -join ', ')] want=[$($wantPre -join ', ')]") | Out-Null
    }

    if ($last.HotkeysDisabled -and -not $Diag.HotkeysDisabled) {
        $diffs.Add('Hotkeys: last apply disabled them, but they appear enabled now.') | Out-Null
    }

    $bootShort = ''
    if ($reboot.Known -and $reboot.RebootedSinceApply) { $bootShort = ' Rebooted since.' }
    elseif ($reboot.Known -and -not $reboot.RebootedSinceApply) { $bootShort = ' No reboot yet.' }
    else { $bootShort = ' Did you restart?' }

    if ($diffs.Count -eq 0) {
        return [pscustomobject]@{
            Status     = 'Good'
            Message    = "Last apply: still good.$bootShort"
            Last       = $last
            Diffs      = @()
            RebootInfo = $reboot
        }
    }

    # One human line + short diffs
    $why = @()
    foreach ($d in $diffs) {
        if ($d -match 'InputMethodTips') { $why += 'extra keyboard' }
        elseif ($d -match 'Preload') { $why += 'preload' }
        elseif ($d -match 'Hotkeys') { $why += 'hotkeys' }
        else { $why += 'changed' }
    }
    $why = @($why | Select-Object -Unique)
    return [pscustomobject]@{
        Status     = 'Drifted'
        Message    = "Last apply: drifted ($($why -join ', ')).$bootShort"
        Last       = $last
        Diffs      = @($diffs)
        RebootInfo = $reboot
    }
}
