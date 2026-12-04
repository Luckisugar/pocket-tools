function New-WinKBLangPlan {
    param(
        [ValidateSet('Single', 'Multi', 'HotkeysOnly', 'Restore', 'WindowsDefault')]
        [string]$Mode,
        [string[]]$LanguageTags,
        [string[]]$InputMethodTips,
        [string[]]$PreloadIds,
        [bool]$DisableHotkeys = $true,
        [bool]$ClearSubstitutes = $true,
        [bool]$FixDefault = $true,
        [bool]$HideIndicator = $false,
        [bool]$PurgeTray = $true,
        [string]$RestorePath = $null
    )
    return [hashtable]@{
        Mode              = $Mode
        LanguageTags      = @($LanguageTags)
        InputMethodTips   = @($InputMethodTips | ForEach-Object { $_.ToLowerInvariant() })
        PreloadIds        = @($PreloadIds | ForEach-Object { $_.ToUpperInvariant().PadLeft(8, '0') })
        DisableHotkeys    = $DisableHotkeys
        ClearSubstitutes  = $ClearSubstitutes
        FixDefault        = $FixDefault
        HideIndicator     = $HideIndicator
        PurgeTray         = $PurgeTray
        RestorePath       = $RestorePath
    }
}

function New-WinKBLangPlanFromSingle {
    param(
        [string]$LanguageTag,
        [string]$KeyboardLayoutId,
        [bool]$DisableHotkeys = $true,
        [bool]$ClearSubstitutes = $true,
        [bool]$FixDefault = $true,
        [bool]$HideIndicator = $false,
        [bool]$PurgeTray = $true
    )
    $tip = New-WinKBLangInputMethodTip -LanguageTag $LanguageTag -KeyboardLayoutId $KeyboardLayoutId
    $klid = $KeyboardLayoutId.ToUpperInvariant().PadLeft(8, '0')
    New-WinKBLangPlan -Mode Single -LanguageTags @($LanguageTag) -InputMethodTips @($tip) `
        -PreloadIds @($klid) -DisableHotkeys $DisableHotkeys -ClearSubstitutes $ClearSubstitutes `
        -FixDefault $FixDefault -HideIndicator $HideIndicator -PurgeTray $PurgeTray
}

function New-WinKBLangPlanFromMulti {
    param(
        [string]$PrimaryLanguageTag,
        [string[]]$KeyboardLayoutIds,
        [bool]$DisableHotkeys = $false,
        [bool]$ClearSubstitutes = $true,
        [bool]$FixDefault = $true,
        [bool]$HideIndicator = $false,
        [bool]$PurgeTray = $true
    )
    $klids = @($KeyboardLayoutIds | ForEach-Object { $_.ToUpperInvariant().PadLeft(8, '0') } | Select-Object -Unique)
    $tips = @($klids | ForEach-Object {
            New-WinKBLangInputMethodTip -LanguageTag $PrimaryLanguageTag -KeyboardLayoutId $_
        })
    New-WinKBLangPlan -Mode Multi -LanguageTags @($PrimaryLanguageTag) -InputMethodTips $tips `
        -PreloadIds $klids -DisableHotkeys $DisableHotkeys -ClearSubstitutes $ClearSubstitutes `
        -FixDefault $FixDefault -HideIndicator $HideIndicator -PurgeTray $PurgeTray
}

function Format-WinKBLangPlanPreview {
    param([hashtable]$Plan)
    $sb = New-Object System.Text.StringBuilder
    [void]$sb.AppendLine("Mode: $($Plan.Mode)")
    if ($Plan.Mode -eq 'Restore') {
        [void]$sb.AppendLine("Restore from: $($Plan.RestorePath)")
        return $sb.ToString()
    }
    if ($Plan.Mode -eq 'WindowsDefault') {
        try {
            $d = Get-WinKBLangDetectedSystemDefault
            [void]$sb.AppendLine("Auto-detect: $($d.Summary)")
            foreach ($n in $d.DetectionNotes) { [void]$sb.AppendLine("  $n") }
        } catch {
            [void]$sb.AppendLine('Auto-detect: (will run on Apply)')
        }
        [void]$sb.AppendLine('Will soft-reset: language list, preload, substitutes, hotkeys, indicator.')
        [void]$sb.AppendLine('Will NOT force login (.DEFAULT) without a separate confirmation.')
        return $sb.ToString()
    }
    if ($Plan.Mode -ne 'HotkeysOnly') {
        [void]$sb.AppendLine("Languages: $($Plan.LanguageTags -join ', ')")
        [void]$sb.AppendLine("InputMethodTips:")
        foreach ($t in $Plan.InputMethodTips) {
            $parts = Split-WinKBLangInputMethodTip $t
            $name = if ($parts) { Get-WinKBLangLayoutName $parts.Klid } else { '?' }
            [void]$sb.AppendLine("  - $t ($name)")
        }
        [void]$sb.AppendLine("Preload order: $($Plan.PreloadIds -join ', ')")
    }
    [void]$sb.AppendLine("Disable hotkeys: $($Plan.DisableHotkeys)")
    [void]$sb.AppendLine("Clear Substitutes: $($Plan.ClearSubstitutes)")
    [void]$sb.AppendLine("Fix .DEFAULT Preload: $($Plan.FixDefault) (may need Admin)")
    [void]$sb.AppendLine("Hide input indicator (cosmetic): $($Plan.HideIndicator)")
    [void]$sb.AppendLine("Purge tray (ghost cycle): $($Plan.PurgeTray)")
    if ($Plan.LanguageTags -and $Plan.LanguageTags.Count -gt 0) {
        $tag = $Plan.LanguageTags[0]
        $def = Get-WinKBLangDefaultKeyboardLayoutId -LanguageTag $tag
        [void]$sb.AppendLine("Ghost default for ${tag}: $def ($((Get-WinKBLangLayoutName $def)))")
    }
    return $sb.ToString()
}

function Set-WinKBLangUserPreload {
    param([string[]]$LayoutIds)
    $path = 'HKCU:\Keyboard Layout\Preload'
    if (-not (Test-Path $path)) { New-Item -Path $path -Force | Out-Null }
    $item = Get-Item $path
    foreach ($n in @($item.GetValueNames())) {
        Remove-ItemProperty -Path $path -Name $n -Force -ErrorAction SilentlyContinue
    }
    $i = 1
    foreach ($id in $LayoutIds) {
        $val = $id.ToUpperInvariant().PadLeft(8, '0')
        New-ItemProperty -Path $path -Name "$i" -Value $val -PropertyType String -Force | Out-Null
        $i++
    }
}

function Clear-WinKBLangUserSubstitutes {
    $path = 'HKCU:\Keyboard Layout\Substitutes'
    if (-not (Test-Path $path)) { return }
    $item = Get-Item $path
    foreach ($n in @($item.GetValueNames())) {
        Remove-ItemProperty -Path $path -Name $n -Force -ErrorAction SilentlyContinue
    }
}

function Set-WinKBLangHotkeysDisabled {
    param([bool]$Disabled)
    $path = 'HKCU:\Keyboard Layout\Toggle'
    if (-not (Test-Path $path)) { New-Item -Path $path -Force | Out-Null }
    $v = if ($Disabled) { '3' } else { '1' }
    # 3 = not assigned; 1 = Left Alt + Shift (common default)
    Set-ItemProperty -Path $path -Name 'Language Hotkey' -Value $v -Type String -Force
    Set-ItemProperty -Path $path -Name 'Layout Hotkey' -Value $v -Type String -Force
    Set-ItemProperty -Path $path -Name 'Hotkey' -Value $v -Type String -Force
}

function Set-WinKBLangLanguageListFromTips {
    param(
        [string[]]$LanguageTags,
        [string[]]$InputMethodTips
    )
    # One primary language tag owns all tips (e.g. en-US + foreign keyboards).
    $primary = $LanguageTags | Select-Object -First 1
    if (-not $primary) { throw 'No language tag in plan.' }

    $list = New-WinUserLanguageList $primary
    $list[0].InputMethodTips.Clear()
    foreach ($tip in $InputMethodTips) {
        $list[0].InputMethodTips.Add($tip) | Out-Null
    }

    $warnVar = $null
    Set-WinUserLanguageList -LanguageList $list -Force -WarningVariable warnVar -WarningAction SilentlyContinue
    $warnings = @()
    foreach ($w in @($warnVar)) {
        if ($null -ne $w) {
            if ($w -is [System.Management.Automation.WarningRecord]) {
                $warnings += [string]$w.Message
            } else {
                $warnings += [string]$w
            }
        }
    }
    return [pscustomobject]@{ Warnings = $warnings }
}

function Confirm-WinKBLangKeyboardRegistry {
    <#
      Windows often rewrites Preload back to 00000409 after Set-WinUserLanguageList.
      Re-stamp Preload (and clear Substitutes) AFTER language-list operations.
    #>
    param(
        [string[]]$PreloadIds,
        [bool]$ClearSubstitutes = $true
    )
    if ($PreloadIds -and $PreloadIds.Count -gt 0) {
        Set-WinKBLangUserPreload -LayoutIds $PreloadIds
    }
    if ($ClearSubstitutes) {
        Clear-WinKBLangUserSubstitutes
    }
}

function Invoke-WinKBLangGhostLayoutCycle {
    <#
      General tray ghost fix (not US-only):
      Windows often leaves the language's DEFAULT keyboard as a phantom switcher entry.
      Manual fix people use: re-add that default layout, then remove it.
      We do the same for whatever language is primary:
        en-US -> temporarily cycle US (00000409)
        pt-PT -> temporarily cycle Portuguese Portugal (00000816)
        etc.
      If the plan already keeps that default layout, the cycle is skipped.
    #>
    param(
        [string[]]$LanguageTags,
        [string[]]$InputMethodTips,
        [string[]]$PreloadIds,
        [bool]$ClearSubstitutes = $true
    )

    $notes = New-Object System.Collections.Generic.List[string]
    $warnings = New-Object System.Collections.Generic.List[string]

    $primary = $LanguageTags | Select-Object -First 1
    if (-not $primary) {
        $notes.Add('Ghost cycle skipped: no language tag.') | Out-Null
        return [pscustomobject]@{ Notes = @($notes); Warnings = @($warnings); Ran = $false }
    }

    $finalTips = @($InputMethodTips | ForEach-Object { $_.ToLowerInvariant() } | Select-Object -Unique)
    if ($finalTips.Count -eq 0) {
        $notes.Add('Ghost cycle skipped: no final input method tips.') | Out-Null
        return [pscustomobject]@{ Notes = @($notes); Warnings = @($warnings); Ran = $false }
    }

    $defaultKlid = (Get-WinKBLangDefaultKeyboardLayoutId -LanguageTag $primary).ToUpperInvariant().PadLeft(8, '0')
    $ghostTip = (New-WinKBLangInputMethodTip -LanguageTag $primary -KeyboardLayoutId $defaultKlid).ToLowerInvariant()
    $ghostName = Get-WinKBLangLayoutName -KeyboardLayoutId $defaultKlid

    # If the user intentionally keeps the language default layout, do not strip it.
    $wantsDefault = $false
    foreach ($t in $finalTips) {
        $parts = Split-WinKBLangInputMethodTip $t
        if ($parts -and $parts.Klid -eq $defaultKlid) { $wantsDefault = $true; break }
    }
    foreach ($p in @($PreloadIds)) {
        if (([string]$p).ToUpperInvariant().PadLeft(8, '0') -eq $defaultKlid) { $wantsDefault = $true }
    }
    if ($wantsDefault) {
        $notes.Add("Ghost cycle skipped: plan keeps default layout for ${primary} ($ghostName / $defaultKlid).") | Out-Null
        return [pscustomobject]@{ Notes = @($notes); Warnings = @($warnings); Ran = $false }
    }

    try {
        # Step 1: temporarily add language default (Settings -> Add keyboard -> that default)
        $withGhost = @($finalTips + $ghostTip | Select-Object -Unique)
        $r1 = Set-WinKBLangLanguageListFromTips -LanguageTags $LanguageTags -InputMethodTips $withGhost
        foreach ($w in $r1.Warnings) { $warnings.Add($w) | Out-Null }
        $notes.Add("Ghost cycle step 1/2: temporarily added default layout for ${primary}: $ghostTip ($ghostName).") | Out-Null
        Start-Sleep -Milliseconds 600

        # Step 2: remove default again - leave only desired tips
        $r2 = Set-WinKBLangLanguageListFromTips -LanguageTags $LanguageTags -InputMethodTips $finalTips
        foreach ($w in $r2.Warnings) { $warnings.Add($w) | Out-Null }
        $notes.Add("Ghost cycle step 2/2: removed default layout again ($ghostName). Tray ghost should drop.") | Out-Null
        Start-Sleep -Milliseconds 400

        Confirm-WinKBLangKeyboardRegistry -PreloadIds $PreloadIds -ClearSubstitutes $ClearSubstitutes
        $notes.Add('Ghost cycle: re-stamped Preload after add/remove.') | Out-Null

        return [pscustomobject]@{ Notes = @($notes); Warnings = @($warnings); Ran = $true }
    } catch {
        $notes.Add("Ghost cycle failed: $($_.Exception.Message)") | Out-Null
        try {
            $null = Set-WinKBLangLanguageListFromTips -LanguageTags $LanguageTags -InputMethodTips $finalTips
            Confirm-WinKBLangKeyboardRegistry -PreloadIds $PreloadIds -ClearSubstitutes $ClearSubstitutes
            $notes.Add('Ghost cycle recovery: forced final tips after error.') | Out-Null
        } catch {
            $notes.Add("Ghost cycle recovery failed: $($_.Exception.Message)") | Out-Null
        }
        return [pscustomobject]@{ Notes = @($notes); Warnings = @($warnings); Ran = $false }
    }
}

function Invoke-WinKBLangDefaultPreloadElevated {
    param([string[]]$LayoutIds)
    $ids = (@($LayoutIds | ForEach-Object { $_.ToUpperInvariant().PadLeft(8, '0') }) -join ',')
    $script = @"
`$ErrorActionPreference = 'Stop'
`$ids = '$ids'.Split(',') | Where-Object { `$_ }
`$p = 'Registry::HKEY_USERS\.DEFAULT\Keyboard Layout\Preload'
if (-not (Test-Path `$p)) { New-Item -Path `$p -Force | Out-Null }
`$item = Get-Item `$p
foreach (`$n in @(`$item.GetValueNames())) { Remove-ItemProperty -Path `$p -Name `$n -Force -ErrorAction SilentlyContinue }
`$i = 1
foreach (`$id in `$ids) {
  New-ItemProperty -Path `$p -Name "`$i" -Value `$id -PropertyType String -Force | Out-Null
  `$i++
}
`$s = 'Registry::HKEY_USERS\.DEFAULT\Keyboard Layout\Substitutes'
if (Test-Path `$s) {
  `$si = Get-Item `$s
  foreach (`$n in @(`$si.GetValueNames())) { Remove-ItemProperty -Path `$s -Name `$n -Force -ErrorAction SilentlyContinue }
}
"@
    $tmp = Join-Path $env:TEMP ("WinKBLang-default-{0}.ps1" -f [guid]::NewGuid().ToString('N'))
    Set-Content -LiteralPath $tmp -Value $script -Encoding UTF8
    try {
        $p = Start-Process -FilePath 'powershell.exe' -ArgumentList @(
            '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', $tmp
        ) -Verb RunAs -Wait -PassThru -WindowStyle Hidden
        return [pscustomobject]@{ ExitCode = $p.ExitCode; Success = ($p.ExitCode -eq 0) }
    } catch {
        return [pscustomobject]@{ ExitCode = -1; Success = $false; Error = $_.Exception.Message }
    } finally {
        Remove-Item -LiteralPath $tmp -Force -ErrorAction SilentlyContinue
    }
}

function Invoke-WinKBLangApply {
    param(
        [hashtable]$Plan,
        [string]$Root
    )
    $log = New-Object System.Collections.Generic.List[string]
    $diagBefore = Get-WinKBLangDiagnose

    if ($Plan.Mode -eq 'WindowsDefault') {
        $res = Invoke-WinKBLangWindowsDefaults -Root $Root
        $merged = New-Object System.Collections.Generic.List[string]
        foreach ($line in @($res.Log)) { if ($null -ne $line) { $merged.Add([string]$line) | Out-Null } }
        foreach ($line in @($res.Ok)) { if ($null -ne $line) { $merged.Add("OK: $line") | Out-Null } }
        foreach ($line in @($res.SoftFailures)) { if ($null -ne $line) { $merged.Add("Note: $line") | Out-Null } }
        return [pscustomobject]@{
            Success          = [bool]$res.Success
            BackupPath       = $res.BackupPath
            Log              = [string[]]$merged.ToArray()
            Error            = $null
            Health           = $res.Health
            HeavyPending     = @($res.HeavyPending)
            Detected         = $res.Detected
            Plan             = $res.Plan
            IsWindowsDefault = $true
            NothingChanged   = (-not $res.Success -or (@($res.Ok).Count -eq 0))
        }
    }

    $backupPath = Save-WinKBLangBackup -Root $Root -Diag $diagBefore
    $log.Add("Backup: $backupPath") | Out-Null

    try {
        if ($Plan.Mode -eq 'Restore') {
            if (-not $Plan.RestorePath -or -not (Test-Path -LiteralPath $Plan.RestorePath)) {
                throw "Backup not found: $($Plan.RestorePath)"
            }
            $b = Read-WinKBLangBackup -Path $Plan.RestorePath
            $tips = @()
            $tags = @()
            $preload = @()
            foreach ($lang in $b.Languages) {
                $tags += $lang.LanguageTag
                foreach ($t in $lang.InputMethodTips) { $tips += [string]$t }
            }
            if ($b.PreloadUser) {
                $preload = @($b.PreloadUser.PSObject.Properties | Sort-Object { [int]$_.Name } | ForEach-Object { [string]$_.Value })
            }
            if ($tags.Count -and $tips.Count) {
                $lr = Set-WinKBLangLanguageListFromTips -LanguageTags $tags -InputMethodTips $tips
                $log.Add('Restored language list.') | Out-Null
                foreach ($w in $lr.Warnings) { $log.Add("WARNING: $w") | Out-Null }
            }
            if ($preload.Count) {
                Confirm-WinKBLangKeyboardRegistry -PreloadIds $preload -ClearSubstitutes $true
                $log.Add('Restored HKCU Preload (post language-list re-stamp).') | Out-Null
            }
            if ($b.Toggle) {
                $path = 'HKCU:\Keyboard Layout\Toggle'
                if (-not (Test-Path $path)) { New-Item $path -Force | Out-Null }
                foreach ($prop in $b.Toggle.PSObject.Properties) {
                    Set-ItemProperty -Path $path -Name $prop.Name -Value ([string]$prop.Value) -Type String -Force
                }
                $log.Add('Restored hotkey toggle values.') | Out-Null
            }
        }
        else {
            if ($Plan.Mode -ne 'HotkeysOnly') {
                $lr = Set-WinKBLangLanguageListFromTips -LanguageTags $Plan.LanguageTags -InputMethodTips $Plan.InputMethodTips
                $log.Add('Set WinUserLanguageList.') | Out-Null
                foreach ($w in $lr.Warnings) {
                    $log.Add("WARNING: $w") | Out-Null
                }
                # Re-stamp AFTER language list (Windows often forces Preload=00000409)
                Confirm-WinKBLangKeyboardRegistry -PreloadIds $Plan.PreloadIds -ClearSubstitutes ([bool]$Plan.ClearSubstitutes)
                $log.Add('Set HKCU Preload + substitutes (post language-list re-stamp).') | Out-Null
            } elseif ($Plan.ClearSubstitutes) {
                Clear-WinKBLangUserSubstitutes
                $log.Add('Cleared HKCU Substitutes.') | Out-Null
            }

            Set-WinKBLangHotkeysDisabled -Disabled ([bool]$Plan.DisableHotkeys)
            $log.Add("Hotkeys disabled=$([bool]$Plan.DisableHotkeys)") | Out-Null

            if ($Plan.FixDefault -and $Plan.Mode -ne 'HotkeysOnly') {
                if (Get-WinKBLangIsAdmin) {
                    # already admin - write directly
                    $p = 'Registry::HKEY_USERS\.DEFAULT\Keyboard Layout\Preload'
                    if (-not (Test-Path $p)) { New-Item -Path $p -Force | Out-Null }
                    $item = Get-Item $p
                    foreach ($n in @($item.GetValueNames())) {
                        Remove-ItemProperty -Path $p -Name $n -Force -ErrorAction SilentlyContinue
                    }
                    $i = 1
                    foreach ($id in $Plan.PreloadIds) {
                        New-ItemProperty -Path $p -Name "$i" -Value $id -PropertyType String -Force | Out-Null
                        $i++
                    }
                    $s = 'Registry::HKEY_USERS\.DEFAULT\Keyboard Layout\Substitutes'
                    if (Test-Path $s) {
                        $si = Get-Item $s
                        foreach ($n in @($si.GetValueNames())) {
                            Remove-ItemProperty -Path $s -Name $n -Force -ErrorAction SilentlyContinue
                        }
                    }
                    $log.Add('Updated .DEFAULT Preload (already admin).') | Out-Null
                } else {
                    $log.Add('Requesting Admin for .DEFAULT Preload...') | Out-Null
                    $r = Invoke-WinKBLangDefaultPreloadElevated -LayoutIds $Plan.PreloadIds
                    if ($r.Success) {
                        $log.Add('.DEFAULT Preload updated via UAC.') | Out-Null
                    } else {
                        $log.Add("WARNING: .DEFAULT update failed or UAC cancelled. User settings still applied. $($r.Error)") | Out-Null
                    }
                }
            }
        }

        # Soft refresh first, then single ghost cycle (language default add/remove)
        $refresh = Invoke-WinKBLangSoftRefresh -PreloadIds $Plan.PreloadIds -ClearSubstitutes ([bool]$Plan.ClearSubstitutes) -SkipLanguageReapply:($Plan.Mode -eq 'HotkeysOnly')
        foreach ($n in $refresh.Notes) { $log.Add("Refresh: $n") | Out-Null }
        foreach ($w in $refresh.Warnings) { $log.Add("WARNING: $w") | Out-Null }

        if ($Plan.Mode -ne 'HotkeysOnly' -and $Plan.PreloadIds -and $Plan.PreloadIds.Count -gt 0) {
            Start-Sleep -Milliseconds 400
            Confirm-WinKBLangKeyboardRegistry -PreloadIds $Plan.PreloadIds -ClearSubstitutes ([bool]$Plan.ClearSubstitutes)
            $log.Add('Preload re-stamp after soft refresh.') | Out-Null
        }

        $doPurge = $true
        if ($Plan.ContainsKey('PurgeTray')) { $doPurge = [bool]$Plan.PurgeTray }
        if ($doPurge -and $Plan.Mode -ne 'HotkeysOnly' -and $Plan.Mode -ne 'Restore' -and $Plan.InputMethodTips.Count -gt 0) {
            $ghost = Invoke-WinKBLangGhostLayoutCycle `
                -LanguageTags $Plan.LanguageTags `
                -InputMethodTips $Plan.InputMethodTips `
                -PreloadIds $Plan.PreloadIds `
                -ClearSubstitutes ([bool]$Plan.ClearSubstitutes)
            foreach ($n in $ghost.Notes) { $log.Add($n) | Out-Null }
            foreach ($w in $ghost.Warnings) { $log.Add("WARNING: $w") | Out-Null }
        } elseif (-not $doPurge) {
            $log.Add('Purge tray skipped (option off).') | Out-Null
        }

        if ($Plan.ContainsKey('HideIndicator') -and $Plan.HideIndicator) {
            Set-WinKBLangInputIndicatorHidden -Hidden $true
            $log.Add('Hid input indicator (COSMETIC only - keyboards unchanged).') | Out-Null
        }

        # Verify .DEFAULT if requested
        if ($Plan.FixDefault -and $Plan.Mode -ne 'HotkeysOnly' -and $Plan.PreloadIds.Count -gt 0) {
            $dv = Test-WinKBLangDefaultPreloadMatch -WantPreloadIds $Plan.PreloadIds
            if ($dv.Match) { $log.Add("VERIFY .DEFAULT: $($dv.Detail)") | Out-Null }
            else {
                $log.Add("VERIFY .DEFAULT FAILED: $($dv.Detail)") | Out-Null
                $log.Add('Suggestion: click [Admin] Run as Admin, then Apply again with Fix .DEFAULT checked.') | Out-Null
            }
        }

        # Tray/API health
        $health = Test-WinKBLangTrayHealth -Plan $Plan
        $log.Add($health.Summary) | Out-Null
        if (-not $health.Healthy) {
            $log.Add('  Try: Purge tray (or Apply again as Admin if login ghosts).') | Out-Null
        }

        # Persist last-apply for this tool folder
        if ($Plan.Mode -ne 'Restore') {
            $null = Save-WinKBLangLastApply -Root $Root -Plan $Plan
            $log.Add('Wrote last-apply.txt in tool folder.') | Out-Null
        }

        $log.Add('Apply finished.') | Out-Null

        return [pscustomobject]@{
            Success    = $true
            BackupPath = $backupPath
            Log        = @($log)
            Error      = $null
            Warnings   = @($refresh.Warnings)
            Health     = $health
        }
    } catch {
        $log.Add("ERROR: $($_.Exception.Message)") | Out-Null
        return [pscustomobject]@{
            Success    = $false
            BackupPath = $backupPath
            Log        = @($log)
            Error      = $_.Exception.Message
        }
    }
}

function Test-WinKBLangPlanMatches {
    param([hashtable]$Plan)
    $diag = Get-WinKBLangDiagnose
    $cmpRoot = $null
    # ad-hoc compare tips + preload
    $liveTips = @($diag.InputMethodTips | ForEach-Object { $_.ToLowerInvariant() } | Sort-Object -Unique)
    $wantTips = @($Plan.InputMethodTips | ForEach-Object { $_.ToLowerInvariant() } | Sort-Object -Unique)
    $tipsOk = ($Plan.Mode -eq 'HotkeysOnly') -or (($liveTips -join '|') -eq ($wantTips -join '|'))
    $livePre = @($diag.PreloadUserOrdered | ForEach-Object { $_.ToUpperInvariant() })
    $wantPre = @($Plan.PreloadIds | ForEach-Object { $_.ToUpperInvariant() })
    $preOk = ($Plan.Mode -eq 'HotkeysOnly') -or (($livePre -join '|') -eq ($wantPre -join '|'))
    $hkOk = (-not $Plan.DisableHotkeys) -or $diag.HotkeysDisabled
    return [pscustomobject]@{
        TipsMatch    = $tipsOk
        PreloadMatch = $preOk
        HotkeysMatch = $hkOk
        AllMatch     = ($tipsOk -and $preOk -and $hkOk)
        Diag         = $diag
    }
}
