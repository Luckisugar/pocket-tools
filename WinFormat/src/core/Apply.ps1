function Invoke-WinFormatApply {
    param(
        [Parameter(Mandatory)][string]$Root,
        [string[]]$AppIds = @(),
        [string[]]$TweakIds = @(),
        [scriptblock]$OnLog = $null,
        [scriptblock]$OnProgress = $null,
        [bool]$SkipAlreadyDone = $true
    )

    $apps = Get-WinFormatAppCatalog
    $appMap = @{}
    foreach ($a in $apps) { $appMap[$a.Id] = $a }

    $results = New-Object System.Collections.Generic.List[object]
    $logPath = Join-Path (Join-Path $Root 'logs') ("apply-{0:yyyyMMdd-HHmmss}.log" -f (Get-Date))

    function L([string]$msg) {
        if ($OnLog) { & $OnLog $msg }
        Add-Content -LiteralPath $logPath -Value ("[{0}] {1}" -f (Get-Date -Format 'HH:mm:ss'), $msg) -Encoding UTF8
    }

    L '=== WinFormat Apply start ==='
    L ("Apps: {0} | Tweaks: {1} | SkipAlreadyDone={2}" -f $AppIds.Count, $TweakIds.Count, $SkipAlreadyDone)

    $script:WfWingetListCache = $null
    $wingetList = $null
    if ($SkipAlreadyDone) {
        L 'Reading current system status...'
        $wingetList = Get-WinFormatWingetListCache
    }

    $pre = @('restore_point')
    $post = @('windows_update_then_rescan')
    $midTweaks = @($TweakIds | Where-Object { $pre -notcontains $_ -and $post -notcontains $_ })

    $plan = New-Object System.Collections.Generic.List[object]
    if ($TweakIds -contains 'restore_point') {
        $plan.Add([pscustomobject]@{ Kind='tweak'; Id='restore_point' })
    }
    foreach ($aid in $AppIds) {
        $plan.Add([pscustomobject]@{ Kind='app'; Id=$aid })
    }
    foreach ($tid in $midTweaks) {
        $plan.Add([pscustomobject]@{ Kind='tweak'; Id=$tid })
    }
    if ($TweakIds -contains 'windows_update_then_rescan') {
        $plan.Add([pscustomobject]@{ Kind='tweak'; Id='windows_update_then_rescan' })
    }

    $total = $plan.Count
    $i = 0
    $skipN = 0

    foreach ($step in $plan) {
        $i++
        $sid = $step.Id
        if ($OnProgress) { & $OnProgress $i $total $sid }

        if ($step.Kind -eq 'app') {
            if (-not $appMap.ContainsKey($sid)) {
                L "App unknown: $sid"
                $results.Add([pscustomobject]@{ Kind='app'; Id=$sid; Ok=$false; Detail='Unknown app id'; Action='fail' })
                continue
            }
            $app = $appMap[$sid]
            $st = Get-WinFormatAppStatus -App $app -WingetList $wingetList

            if ($SkipAlreadyDone -and -not $st.NeedsAction) {
                L "SKIP app $sid - already installed"
                $skipN++
                $results.Add([pscustomobject]@{ Kind='app'; Id=$sid; Ok=$true; Detail='Already installed'; Action='skip' })
                continue
            }

            $r = Install-WinFormatApp -App $app -OnLog $OnLog
            $results.Add([pscustomobject]@{ Kind='app'; Id=$sid; Ok=$r.Ok; Detail=$r.Detail; Action='apply' })
            continue
        }

        $st = Get-WinFormatTweakStatus -Id $sid
        $canSkip = $SkipAlreadyDone -and ($st.State -eq 'Applied') -and ($sid -notin @('restore_point','windows_update_then_rescan','sync_clock'))

        if ($canSkip) {
            L "SKIP tweak $sid - already applied ($($st.Detail))"
            $skipN++
            $results.Add([pscustomobject]@{ Kind='tweak'; Id=$sid; Ok=$true; Detail='Already applied'; Action='skip' })
            continue
        }

        L "Tweak: $sid"
        $r = Invoke-WinFormatTweak -Id $sid -OnLog $OnLog
        $status = if ($r.Ok) { 'OK' } else { 'FAIL' }
        L "  $status - $($r.Detail)"
        $results.Add([pscustomobject]@{ Kind='tweak'; Id=$sid; Ok=$r.Ok; Detail=$r.Detail; Action='apply' })
    }

    L 'Restarting Explorer for shell changes...'
    [void](Restart-WinFormatExplorer)

    $okN = @($results | Where-Object { $_.Ok }).Count
    $failN = @($results | Where-Object { -not $_.Ok }).Count
    L "=== Done. OK=$okN FAIL=$failN SKIP=$skipN ==="
    L "Log file: $logPath"

    $summary = @(
        "time=$(Get-Date -Format o)"
        "ok=$okN"
        "fail=$failN"
        "skip=$skipN"
        "apps=$($AppIds -join ',')"
        "tweaks=$($TweakIds -join ',')"
    ) -join "`n"
    Set-Content -LiteralPath (Join-Path $Root 'last-apply.txt') -Value $summary -Encoding UTF8

    return [pscustomobject]@{
        Results   = $results
        OkCount   = $okN
        FailCount = $failN
        SkipCount = $skipN
        LogPath   = $logPath
    }
}
