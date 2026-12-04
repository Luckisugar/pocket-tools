function Get-WinKBLangCtfKeyboardLayouts {
    # CTF SortOrder often still lists layouts the tray can show
    $found = New-Object System.Collections.Generic.List[string]
    $base = 'HKCU:\Software\Microsoft\CTF\SortOrder\AssemblyItem'
    if (-not (Test-Path $base)) { return @() }
    try {
        Get-ChildItem $base -ErrorAction SilentlyContinue | ForEach-Object {
            Get-ChildItem $_.PSPath -Recurse -ErrorAction SilentlyContinue | ForEach-Object {
                try {
                    $kl = (Get-ItemProperty $_.PSPath -ErrorAction SilentlyContinue).KeyboardLayout
                    if ($null -ne $kl) {
                        # DWORD often 0xKKKKLLLL -> layout in high word-ish; store hex
                        $found.Add(('{0:X8}' -f [uint32]$kl)) | Out-Null
                    }
                } catch { }
            }
        }
    } catch { }
    return @($found | Select-Object -Unique)
}

function Get-WinKBLangInputIndicatorVisible {
    $show = $true
    try {
        $im = Get-ItemProperty 'HKCU:\Control Panel\Input Method' -ErrorAction SilentlyContinue
        if ($im -and ($im.'Show Status' -eq '0')) { $show = $false }
    } catch { }
    try {
        $lb = Get-ItemProperty 'HKCU:\Software\Microsoft\CTF\LangBar' -ErrorAction SilentlyContinue
        if ($lb -and ($lb.ShowStatus -eq 3)) { $show = $false }
    } catch { }
    return $show
}

function Set-WinKBLangInputIndicatorHidden {
    param([bool]$Hidden)
    $pathIm = 'HKCU:\Control Panel\Input Method'
    if (-not (Test-Path $pathIm)) { New-Item $pathIm -Force | Out-Null }
    Set-ItemProperty -Path $pathIm -Name 'Show Status' -Value ($(if ($Hidden) { '0' } else { '1' })) -Type String -Force

    $pathLb = 'HKCU:\Software\Microsoft\CTF\LangBar'
    if (-not (Test-Path $pathLb)) { New-Item $pathLb -Force | Out-Null }
    # 3 = hidden, 0/4 = shown variants
    Set-ItemProperty -Path $pathLb -Name 'ShowStatus' -Value ($(if ($Hidden) { 3 } else { 4 })) -Type DWord -Force
}

function Test-WinKBLangDefaultPreloadMatch {
    param([string[]]$WantPreloadIds)
    $want = @($WantPreloadIds | ForEach-Object { $_.ToUpperInvariant().PadLeft(8, '0') })
    $map = Get-WinKBLangRegistryValues 'Registry::HKEY_USERS\.DEFAULT\Keyboard Layout\Preload'
    $live = @()
    foreach ($k in ($map.Keys | Sort-Object { try { [int]$_ } catch { 0 } })) {
        $live += ([string]$map[$k]).ToUpperInvariant().PadLeft(8, '0')
    }
    $ok = (($live -join '|') -eq ($want -join '|'))
    return [pscustomobject]@{
        Match = $ok
        Live  = $live
        Want  = $want
        Detail = if ($ok) {
            "Login (.DEFAULT) Preload matches: $($live -join ', ')"
        } else {
            "Login (.DEFAULT) Preload MISMATCH live=[$($live -join ', ')] want=[$($want -join ', ')]"
        }
    }
}

function Test-WinKBLangTrayHealth {
    <#
      Best-effort tray/switcher health. Win11 can still lie in the UI; we report API + CTF signals.
    #>
    param(
        [hashtable]$Plan = $null,
        $Diag = $null
    )
    if (-not $Diag) { $Diag = Get-WinKBLangDiagnose }
    $issues = New-Object System.Collections.Generic.List[string]
    $okBits = New-Object System.Collections.Generic.List[string]

    $tipCount = @($Diag.InputMethodTips).Count
    $preCount = @($Diag.PreloadUserOrdered).Count

    if ($Plan -and $Plan.Mode -ne 'HotkeysOnly') {
        $wantTips = @($Plan.InputMethodTips | ForEach-Object { $_.ToLowerInvariant() } | Sort-Object -Unique)
        $liveTips = @($Diag.InputMethodTips | ForEach-Object { $_.ToLowerInvariant() } | Sort-Object -Unique)
        if (($wantTips -join '|') -eq ($liveTips -join '|')) {
            $okBits.Add('Language list tips match plan.') | Out-Null
        } else {
            $issues.Add("Tips mismatch live=[$($liveTips -join ', ')] want=[$($wantTips -join ', ')]") | Out-Null
        }
        $wantPre = @($Plan.PreloadIds | ForEach-Object { $_.ToUpperInvariant().PadLeft(8, '0') })
        $livePre = @($Diag.PreloadUserOrdered | ForEach-Object { $_.ToUpperInvariant().PadLeft(8, '0') })
        if (($wantPre -join '|') -eq ($livePre -join '|')) {
            $okBits.Add('HKCU Preload matches plan.') | Out-Null
        } else {
            $issues.Add("Preload mismatch live=[$($livePre -join ', ')] want=[$($wantPre -join ', ')]") | Out-Null
        }
        if ($Plan.FixDefault) {
            $d = Test-WinKBLangDefaultPreloadMatch -WantPreloadIds $Plan.PreloadIds
            if ($d.Match) { $okBits.Add($d.Detail) | Out-Null }
            else { $issues.Add($d.Detail) | Out-Null }
        }
    } else {
        if ($tipCount -le 1 -and $preCount -le 1) {
            $okBits.Add("Single tip ($tipCount) and Preload entry ($preCount).") | Out-Null
        } elseif ($tipCount -gt 1) {
            $issues.Add("Multiple input method tips ($tipCount): tray switcher will show.") | Out-Null
        }
    }

    if ($tipCount -gt 1) {
        $issues.Add('More than one InputMethodTip - ENG tray switcher expected.') | Out-Null
    }

    $ind = Get-WinKBLangInputIndicatorVisible
    if ($ind -and $tipCount -le 1 -and $preCount -le 1) {
        $issues.Add('Input indicator still set visible with a single layout (optional: hide indicator).') | Out-Null
    } elseif (-not $ind) {
        $okBits.Add('Input indicator set to hidden.') | Out-Null
    }

    $ctf = @(Get-WinKBLangCtfKeyboardLayouts)
    if ($ctf.Count -gt 2) {
        $issues.Add("CTF SortOrder lists many keyboard entries ($($ctf.Count)) - tray may still multi-show.") | Out-Null
    }

    $healthy = ($issues.Count -eq 0)
    # One short line for humans (details only if unhealthy)
    if ($healthy) {
        $summary = 'Health: OK'
    } else {
        $short = @()
        if ($tipCount -gt 1) { $short += "$tipCount keyboards (tray will switch)" }
        foreach ($i in $issues) {
            if ($i -match 'DEFAULT') { $short += 'login ghosts'; break }
        }
        if ($ind -and $tipCount -le 1) { $short += 'badge still on' }
        if ($short.Count -eq 0) { $short = @($issues | Select-Object -First 2) }
        $summary = 'Health: ' + ($short -join '; ')
    }

    return [pscustomobject]@{
        Healthy     = $healthy
        Summary     = $summary
        Issues      = @($issues)
        Ok          = @($okBits)
        TipCount    = $tipCount
        PreloadCount= $preCount
        IndicatorVisible = $ind
        CtfLayouts  = $ctf
        Diag        = $Diag
    }
}
