function Get-WinKBLangRegistryValues {
    param([string]$Path)
    $map = [ordered]@{}
    if (-not (Test-Path -LiteralPath $Path)) { return $map }
    try {
        $item = Get-Item -LiteralPath $Path
        foreach ($n in $item.GetValueNames()) {
            $map[$n] = [string]$item.GetValue($n)
        }
    } catch { }
    return $map
}

function Get-WinKBLangDiagnose {
    $langs = @()
    try {
        $langs = @(Get-WinUserLanguageList | ForEach-Object {
                [pscustomobject]@{
                    LanguageTag     = $_.LanguageTag
                    InputMethodTips = @($_.InputMethodTips | ForEach-Object { [string]$_ })
                    EnglishName     = $_.EnglishName
                }
            })
    } catch {
        $langs = @()
    }

    $allTips = @()
    foreach ($l in $langs) {
        foreach ($t in $l.InputMethodTips) { $allTips += $t }
    }

    $preloadUser = Get-WinKBLangRegistryValues 'HKCU:\Keyboard Layout\Preload'
    $substUser = Get-WinKBLangRegistryValues 'HKCU:\Keyboard Layout\Substitutes'
    $toggle = Get-WinKBLangRegistryValues 'HKCU:\Keyboard Layout\Toggle'
    $preloadDefault = Get-WinKBLangRegistryValues 'Registry::HKEY_USERS\.DEFAULT\Keyboard Layout\Preload'
    $substDefault = Get-WinKBLangRegistryValues 'Registry::HKEY_USERS\.DEFAULT\Keyboard Layout\Substitutes'

    $hotkeysDisabled = $false
    if ($toggle['Language Hotkey'] -eq '3' -and $toggle['Layout Hotkey'] -eq '3') {
        $hotkeysDisabled = $true
    }

    $preloadOrdered = @()
    foreach ($k in ($preloadUser.Keys | Sort-Object { [int]$_ })) {
        $preloadOrdered += $preloadUser[$k]
    }

    return [pscustomobject]@{
        Timestamp           = (Get-Date).ToString('o')
        Languages           = $langs
        InputMethodTips     = $allTips
        PreloadUser         = $preloadUser
        PreloadUserOrdered  = $preloadOrdered
        SubstitutesUser     = $substUser
        Toggle              = $toggle
        HotkeysDisabled     = $hotkeysDisabled
        PreloadDefault      = $preloadDefault
        SubstitutesDefault  = $substDefault
        IsAdmin             = (Get-WinKBLangIsAdmin)
    }
}

function Format-WinKBLangDiagnoseText {
    param($Diag)
    $sb = New-Object System.Text.StringBuilder

    # Compact one-screen snapshot (human-readable, not a registry dump)
    $tipNames = @()
    $tipCount = 0
    if ($Diag.Languages) {
        foreach ($l in $Diag.Languages) {
            foreach ($t in @($l.InputMethodTips)) {
                $tipCount++
                $parts = Split-WinKBLangInputMethodTip ([string]$t)
                $nm = if ($parts) { Get-WinKBLangLayoutName $parts.Klid } else { $t }
                $tipNames += $nm
            }
        }
    }
    $langTags = @($Diag.Languages | ForEach-Object { $_.LanguageTag }) -join ', '
    if (-not $langTags) { $langTags = '?' }

    $preNames = @()
    foreach ($klid in @($Diag.PreloadUserOrdered)) {
        $preNames += (Get-WinKBLangLayoutName $klid)
    }

    $defLive = @()
    foreach ($k in ($Diag.PreloadDefault.Keys | Sort-Object)) {
        $defLive += [string]$Diag.PreloadDefault[$k]
    }
    $defDirty = ($defLive -join ' ') -match '0409|d001'

    $hk = if ($Diag.HotkeysDisabled) { 'off' } else { 'on' }
    $ind = try { if (Get-WinKBLangInputIndicatorVisible) { 'shown' } else { 'hidden' } } catch { '?' }

    $tray = if ($tipCount -gt 1) { "SWITCHER ON ($tipCount layouts)" } else { 'single layout' }

    [void]$sb.AppendLine('Snapshot')
    [void]$sb.AppendLine("  Language: $langTags")
    [void]$sb.AppendLine("  Keyboards: $(if ($tipNames.Count) { $tipNames -join ' + ' } else { '(none)' })")
    [void]$sb.AppendLine("  Tray: $tray")
    [void]$sb.AppendLine("  Hotkeys: $hk  |  Badge: $ind")
    if ($preNames.Count) {
        [void]$sb.AppendLine("  Preload: $($preNames -join ', ')")
    }
    if ($defDirty) {
        [void]$sb.AppendLine('  Login ghosts: YES (use Fix .DEFAULT + Admin)')
    } else {
        [void]$sb.AppendLine('  Login ghosts: no')
    }
    if ($tipCount -gt 1) {
        [void]$sb.AppendLine('  Tip: Apply or Purge tray to leave one keyboard.')
    }

    return $sb.ToString()
}
