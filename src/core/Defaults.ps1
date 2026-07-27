function Get-WinKBLangDetectedSystemDefault {
    <#
      Best-effort Windows "default" language + keyboard for this PC.
      Prefers UI language override, then system locale, then current culture.
    #>
    $sources = New-Object System.Collections.Generic.List[string]
    $tag = $null

    # 1) Display language override (what Windows UI is set to)
    try {
        $ui = Get-WinUILanguageOverride -ErrorAction SilentlyContinue
        if ($ui) {
            if ($ui -is [string]) { $tag = $ui }
            elseif ($ui.Name) { $tag = [string]$ui.Name }
            elseif ($ui.LanguageTag) { $tag = [string]$ui.LanguageTag }
            if ($tag) { $sources.Add("UI override: $tag") | Out-Null }
        }
    } catch {
        $sources.Add('UI override: unavailable') | Out-Null
    }

    # 2) Current UI culture (session)
    if (-not $tag) {
        try {
            $tag = [System.Globalization.CultureInfo]::CurrentUICulture.Name
            if ($tag) { $sources.Add("Current UI culture: $tag") | Out-Null }
        } catch { }
    }

    # 3) First preferred user language (if already configured)
    if (-not $tag) {
        try {
            $ll = @(Get-WinUserLanguageList -ErrorAction SilentlyContinue)
            if ($ll.Count -gt 0 -and $ll[0].LanguageTag) {
                $tag = [string]$ll[0].LanguageTag
                $sources.Add("User language list primary: $tag") | Out-Null
            }
        } catch { }
    }

    # 4) System locale (install region - may differ from UI language)
    if (-not $tag) {
        try {
            $loc = Get-WinSystemLocale -ErrorAction SilentlyContinue
            if ($loc) {
                $tag = if ($loc.Name) { [string]$loc.Name } else { [string]$loc }
                $sources.Add("System locale: $tag") | Out-Null
            }
        } catch {
            $sources.Add('System locale: unavailable') | Out-Null
        }
    }

    if (-not $tag) { $tag = 'en-US'; $sources.Add('Fallback: en-US') | Out-Null }

    $klid = Get-WinKBLangDefaultKeyboardLayoutId -LanguageTag $tag
    $tip = New-WinKBLangInputMethodTip -LanguageTag $tag -KeyboardLayoutId $klid
    $name = Get-WinKBLangLayoutName -KeyboardLayoutId $klid

    return [pscustomobject]@{
        LanguageTag       = $tag
        KeyboardLayoutId  = $klid
        InputMethodTip    = $tip
        KeyboardName      = $name
        DetectionNotes    = @($sources)
        Summary           = "$tag + $name ($klid)"
    }
}

function Invoke-WinKBLangWindowsDefaults {
    <#
      Soft reset toward detected Windows defaults. No force.
      Returns soft notes + heavy items that need Admin/force confirmation separately.
    #>
    param(
        [string]$Root,
        [bool]$AttemptDefaultPreload = $false
    )

    $log = New-Object System.Collections.Generic.List[string]
    $softFail = New-Object System.Collections.Generic.List[string]
    $heavyPending = New-Object System.Collections.Generic.List[object]
    $ok = New-Object System.Collections.Generic.List[string]

    $detected = Get-WinKBLangDetectedSystemDefault
    $log.Add("Detected default: $($detected.Summary)") | Out-Null
    foreach ($n in $detected.DetectionNotes) { $log.Add("  $n") | Out-Null }

    $plan = New-WinKBLangPlan -Mode WindowsDefault `
        -LanguageTags @($detected.LanguageTag) `
        -InputMethodTips @($detected.InputMethodTip) `
        -PreloadIds @($detected.KeyboardLayoutId) `
        -DisableHotkeys $false `
        -ClearSubstitutes $true `
        -FixDefault $false `
        -HideIndicator $false `
        -PurgeTray $false

    $backupPath = $null
    try {
        $diagBefore = Get-WinKBLangDiagnose
        $backupPath = Save-WinKBLangBackup -Root $Root -Diag $diagBefore
        $log.Add("Backup: $backupPath") | Out-Null
    } catch {
        $softFail.Add("Backup skipped: $($_.Exception.Message)") | Out-Null
    }

    # 1) Language list -> single language + its default keyboard
    try {
        $r = Set-WinKBLangLanguageListFromTips -LanguageTags @($detected.LanguageTag) -InputMethodTips @($detected.InputMethodTip)
        foreach ($w in $r.Warnings) {
            # Display-language warnings are light - keep short
            if ($w -match 'Display Language|sign-in|sign in') {
                $log.Add("Note: $w") | Out-Null
            } else {
                $softFail.Add("Language list warning: $w") | Out-Null
            }
        }
        $ok.Add("Language list set to $($detected.InputMethodTip)") | Out-Null
    } catch {
        $softFail.Add("Could not set language list: $($_.Exception.Message)") | Out-Null
    }

    # 2) Preload
    try {
        Confirm-WinKBLangKeyboardRegistry -PreloadIds @($detected.KeyboardLayoutId) -ClearSubstitutes $true
        $ok.Add("User Preload set to $($detected.KeyboardLayoutId); Substitutes cleared") | Out-Null
    } catch {
        $softFail.Add("Could not set user Preload/Substitutes: $($_.Exception.Message)") | Out-Null
    }

    # 3) Hotkeys back to normal Windows-ish defaults (not disabled)
    try {
        Set-WinKBLangHotkeysDisabled -Disabled $false
        $ok.Add('Layout hotkeys re-enabled (Windows-style defaults)') | Out-Null
    } catch {
        $softFail.Add("Could not reset hotkeys: $($_.Exception.Message)") | Out-Null
    }

    # 4) Show input indicator again (default visible)
    try {
        Set-WinKBLangInputIndicatorHidden -Hidden $false
        $ok.Add('Input indicator set visible again') | Out-Null
    } catch {
        $softFail.Add("Could not reset input indicator: $($_.Exception.Message)") | Out-Null
    }

    # 5) Soft refresh
    try {
        $ref = Invoke-WinKBLangSoftRefresh -PreloadIds @($detected.KeyboardLayoutId) -ClearSubstitutes $true
        foreach ($n in $ref.Notes) { $log.Add("Refresh: $n") | Out-Null }
    } catch {
        $softFail.Add("Soft refresh issue: $($_.Exception.Message)") | Out-Null
    }

    # 6) Re-stamp preload after refresh
    try {
        Confirm-WinKBLangKeyboardRegistry -PreloadIds @($detected.KeyboardLayoutId) -ClearSubstitutes $true
    } catch { }

    # 7) Login-session (.DEFAULT) - never force here; queue as heavy if dirty/mismatch
    $defCheck = Test-WinKBLangDefaultPreloadMatch -WantPreloadIds @($detected.KeyboardLayoutId)
    if (-not $defCheck.Match) {
        $heavyPending.Add([pscustomobject]@{
                Id      = 'DefaultPreload'
                Title   = 'Login-session keyboard list (.DEFAULT)'
                Detail  = $defCheck.Detail
                Reason  = 'This can re-seed extra layouts after reboot/login. Fixing it needs Administrator rights.'
                Risk    = 'Changes the default logon keyboard for this machine profile. Wrong edits can confuse the login screen language bar.'
            }) | Out-Null
        $log.Add('Login preload still non-default (needs Admin if you want it forced).') | Out-Null
    } else {
        $ok.Add('Login (.DEFAULT) preload already matches default') | Out-Null
    }

    # Persist last-apply as the detected default (so drift tracking makes sense)
    try {
        $null = Save-WinKBLangLastApply -Root $Root -Plan $plan
        $log.Add('Saved last-apply as detected Windows default.') | Out-Null
    } catch {
        $softFail.Add("Could not write last-apply.txt: $($_.Exception.Message)") | Out-Null
    }

    $health = Test-WinKBLangTrayHealth -Plan $plan
    $log.Add($health.Summary) | Out-Null

    # PS 5.1: @($genericList) can throw "Argument types do not match" - use ToArray()
    return [pscustomobject]@{
        Success       = [bool]($ok.Count -gt 0)
        Detected      = $detected
        Plan          = $plan
        BackupPath    = $backupPath
        Log           = [string[]]$log.ToArray()
        Ok            = [string[]]$ok.ToArray()
        SoftFailures  = [string[]]$softFail.ToArray()
        HeavyPending  = @($heavyPending.ToArray())
        Health        = $health
    }
}

function Invoke-WinKBLangForceDefaultPreload {
    param([string[]]$LayoutIds)
    $log = New-Object System.Collections.Generic.List[string]
    try {
        if (Get-WinKBLangIsAdmin) {
            $p = 'Registry::HKEY_USERS\.DEFAULT\Keyboard Layout\Preload'
            if (-not (Test-Path $p)) { New-Item -Path $p -Force | Out-Null }
            $item = Get-Item $p
            foreach ($n in @($item.GetValueNames())) {
                Remove-ItemProperty -Path $p -Name $n -Force -ErrorAction SilentlyContinue
            }
            $i = 1
            foreach ($id in $LayoutIds) {
                $val = $id.ToUpperInvariant().PadLeft(8, '0')
                New-ItemProperty -Path $p -Name "$i" -Value $val -PropertyType String -Force | Out-Null
                $i++
            }
            $s = 'Registry::HKEY_USERS\.DEFAULT\Keyboard Layout\Substitutes'
            if (Test-Path $s) {
                $si = Get-Item $s
                foreach ($n in @($si.GetValueNames())) {
                    Remove-ItemProperty -Path $s -Name $n -Force -ErrorAction SilentlyContinue
                }
            }
            $log.Add('Forced .DEFAULT Preload (already Admin).') | Out-Null
            $ok = $true
        } else {
            $r = Invoke-WinKBLangDefaultPreloadElevated -LayoutIds $LayoutIds
            if ($r.Success) {
                $log.Add('Forced .DEFAULT Preload via UAC.') | Out-Null
                $ok = $true
            } else {
                $log.Add("Force .DEFAULT failed or UAC cancelled. $($r.Error)") | Out-Null
                $ok = $false
            }
        }
        $v = Test-WinKBLangDefaultPreloadMatch -WantPreloadIds $LayoutIds
        $log.Add($v.Detail) | Out-Null
        return [pscustomobject]@{ Success = ($ok -and $v.Match); Log = @($log); Verify = $v }
    } catch {
        $log.Add("Force .DEFAULT error: $($_.Exception.Message)") | Out-Null
        return [pscustomobject]@{ Success = $false; Log = @($log); Verify = $null }
    }
}
