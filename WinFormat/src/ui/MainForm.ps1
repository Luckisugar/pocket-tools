function Show-WinFormatMainForm {
    param(
        [Parameter(Mandatory)][string]$Root,
        [Parameter(Mandatory)]$Paths,
        [string]$Version = '0.1.1',
        [hashtable]$Strings = @{},
        [string]$UiLanguage = 'en-US'
    )

    $script:WfS = $Strings
    $script:WfRoot = $Root
    $script:WfBusy = $false
    $script:WfCanRun = $false
    $script:WfLogCollapsed = $true
    $script:AppStatus = @{}
    $script:TweakStatus = @{}

    function S([string]$Key, [string]$Fallback) {
        if ($script:WfS -and $script:WfS.ContainsKey($Key) -and $script:WfS[$Key]) {
            return [string]$script:WfS[$Key]
        }
        return $Fallback
    }

    $bg      = [System.Drawing.Color]::FromArgb(28, 28, 32)
    $panelBg = [System.Drawing.Color]::FromArgb(40, 40, 46)
    $fg      = [System.Drawing.Color]::FromArgb(230, 230, 235)
    $muted   = [System.Drawing.Color]::FromArgb(150, 150, 160)
    $accent  = [System.Drawing.Color]::FromArgb(70, 130, 220)
    $danger  = [System.Drawing.Color]::FromArgb(200, 70, 70)
    $okColor = [System.Drawing.Color]::FromArgb(70, 160, 90)
    $warnColor = [System.Drawing.Color]::FromArgb(200, 150, 50)

    $leftW = 720
    $logW = 340

    $form = New-Object System.Windows.Forms.Form
    $form.Text = ("{0}  v{1}  [UNTESTED]" -f (S 'AppTitle' 'WinFormat'), $Version)
    $form.StartPosition = 'CenterScreen'
    $form.BackColor = $bg
    $form.ForeColor = $fg
    $form.Font = New-Object System.Drawing.Font('Segoe UI', 9)
    $form.ClientSize = New-Object System.Drawing.Size(($leftW + 24), 680)
    $form.MinimumSize = New-Object System.Drawing.Size(700, 600)

    # Very top: untested warning
    $lblUntested = New-Object System.Windows.Forms.Label
    $lblUntested.Text = 'UNTESTED - This program has NOT been fully tested. Use at your own risk.'
    $lblUntested.Font = New-Object System.Drawing.Font('Segoe UI', 9, [System.Drawing.FontStyle]::Bold)
    $lblUntested.ForeColor = [System.Drawing.Color]::White
    $lblUntested.BackColor = $danger
    $lblUntested.AutoSize = $false
    $lblUntested.TextAlign = 'MiddleCenter'
    $lblUntested.Location = New-Object System.Drawing.Point(0, 0)
    $lblUntested.Size = New-Object System.Drawing.Size(($leftW + 24), 28)
    $form.Controls.Add($lblUntested)

    # Header
    $lblTitle = New-Object System.Windows.Forms.Label
    $lblTitle.Text = (S 'AppSubtitle' 'Post-format Windows setup')
    $lblTitle.Font = New-Object System.Drawing.Font('Segoe UI', 11, [System.Drawing.FontStyle]::Bold)
    $lblTitle.AutoSize = $true
    $lblTitle.Location = New-Object System.Drawing.Point(16, 36)
    $form.Controls.Add($lblTitle)

    # Status bar
    $pnlStatus = New-Object System.Windows.Forms.Panel
    $pnlStatus.BackColor = $panelBg
    $pnlStatus.Location = New-Object System.Drawing.Point(16, 66)
    $pnlStatus.Size = New-Object System.Drawing.Size(($leftW - 8), 32)
    $form.Controls.Add($pnlStatus)

    $lblStatus = New-Object System.Windows.Forms.Label
    $lblStatus.Text = (S 'StatusReady' 'Ready')
    $lblStatus.ForeColor = $fg
    $lblStatus.AutoSize = $false
    $lblStatus.Dock = 'Fill'
    $lblStatus.TextAlign = 'MiddleLeft'
    $lblStatus.Padding = New-Object System.Windows.Forms.Padding(8, 0, 0, 0)
    $pnlStatus.Controls.Add($lblStatus)

    # Top toolbar (no Preflight button - auto on open)
    $yBtn = 108
    $btnElevate = New-Object System.Windows.Forms.Button
    $btnElevate.Text = (S 'BtnElevate' 'Restart as Admin')
    $btnElevate.Location = New-Object System.Drawing.Point(16, $yBtn)
    $btnElevate.Size = New-Object System.Drawing.Size(140, 30)
    $btnElevate.FlatStyle = 'Flat'
    $btnElevate.BackColor = $danger
    $btnElevate.ForeColor = $fg
    $btnElevate.Visible = $false
    $form.Controls.Add($btnElevate)

    $btnPreset = New-Object System.Windows.Forms.Button
    $btnPreset.Text = (S 'BtnPreset' 'Load default preset')
    $btnPreset.Location = New-Object System.Drawing.Point(164, $yBtn)
    $btnPreset.Size = New-Object System.Drawing.Size(140, 30)
    $btnPreset.FlatStyle = 'Flat'
    $btnPreset.BackColor = $panelBg
    $btnPreset.ForeColor = $fg
    $form.Controls.Add($btnPreset)

    $btnAll = New-Object System.Windows.Forms.Button
    $btnAll.Text = (S 'BtnSelectAll' 'Select all')
    $btnAll.Location = New-Object System.Drawing.Point(312, $yBtn)
    $btnAll.Size = New-Object System.Drawing.Size(90, 30)
    $btnAll.FlatStyle = 'Flat'
    $btnAll.BackColor = $panelBg
    $btnAll.ForeColor = $fg
    $form.Controls.Add($btnAll)

    $btnNone = New-Object System.Windows.Forms.Button
    $btnNone.Text = (S 'BtnSelectNone' 'Select none')
    $btnNone.Location = New-Object System.Drawing.Point(410, $yBtn)
    $btnNone.Size = New-Object System.Drawing.Size(90, 30)
    $btnNone.FlatStyle = 'Flat'
    $btnNone.BackColor = $panelBg
    $btnNone.ForeColor = $fg
    $form.Controls.Add($btnNone)

    $btnRescan = New-Object System.Windows.Forms.Button
    $btnRescan.Text = 'Rescan system'
    $btnRescan.Location = New-Object System.Drawing.Point(508, $yBtn)
    $btnRescan.Size = New-Object System.Drawing.Size(110, 30)
    $btnRescan.FlatStyle = 'Flat'
    $btnRescan.BackColor = $panelBg
    $btnRescan.ForeColor = $fg
    $form.Controls.Add($btnRescan)

    # Tabs
    $tabs = New-Object System.Windows.Forms.TabControl
    $tabs.Location = New-Object System.Drawing.Point(16, 148)
    $tabs.Size = New-Object System.Drawing.Size(($leftW - 8), 380)
    $tabs.Font = New-Object System.Drawing.Font('Segoe UI', 9)
    $form.Controls.Add($tabs)

    $tabApps = New-Object System.Windows.Forms.TabPage
    $tabApps.Text = (S 'TabApps' 'Apps')
    $tabApps.BackColor = $panelBg
    $tabApps.ForeColor = $fg
    $tabs.TabPages.Add($tabApps)

    $tabTweaks = New-Object System.Windows.Forms.TabPage
    $tabTweaks.Text = (S 'TabTweaks' 'Tweaks')
    $tabTweaks.BackColor = $panelBg
    $tabTweaks.ForeColor = $fg
    $tabs.TabPages.Add($tabTweaks)

    $clApps = New-Object System.Windows.Forms.CheckedListBox
    $clApps.Dock = 'Fill'
    $clApps.CheckOnClick = $true
    $clApps.BackColor = [System.Drawing.Color]::FromArgb(36, 36, 42)
    $clApps.ForeColor = $fg
    $clApps.BorderStyle = 'None'
    $clApps.IntegralHeight = $false
    $tabApps.Controls.Add($clApps)

    $clTweaks = New-Object System.Windows.Forms.CheckedListBox
    $clTweaks.Dock = 'Fill'
    $clTweaks.CheckOnClick = $true
    $clTweaks.BackColor = [System.Drawing.Color]::FromArgb(36, 36, 42)
    $clTweaks.ForeColor = $fg
    $clTweaks.BorderStyle = 'None'
    $clTweaks.IntegralHeight = $false
    $tabTweaks.Controls.Add($clTweaks)

    # Bottom: Apply + Show Log side by side, progress UNDER Apply
    $yApply = 540
    $btnApply = New-Object System.Windows.Forms.Button
    $btnApply.Text = (S 'BtnReview' 'Review and Apply')
    $btnApply.Location = New-Object System.Drawing.Point(16, $yApply)
    $btnApply.Size = New-Object System.Drawing.Size(200, 36)
    $btnApply.FlatStyle = 'Flat'
    $btnApply.BackColor = $accent
    $btnApply.ForeColor = [System.Drawing.Color]::White
    $btnApply.Font = New-Object System.Drawing.Font('Segoe UI', 10, [System.Drawing.FontStyle]::Bold)
    $btnApply.Enabled = $false
    $form.Controls.Add($btnApply)

    $btnLog = New-Object System.Windows.Forms.Button
    $btnLog.Text = (S 'BtnShowLog' '>> Show Log')
    $btnLog.Location = New-Object System.Drawing.Point(224, $yApply)
    $btnLog.Size = New-Object System.Drawing.Size(120, 36)
    $btnLog.FlatStyle = 'Flat'
    $btnLog.BackColor = $panelBg
    $btnLog.ForeColor = $fg
    $form.Controls.Add($btnLog)

    $progress = New-Object System.Windows.Forms.ProgressBar
    $progress.Location = New-Object System.Drawing.Point(16, ($yApply + 44))
    $progress.Size = New-Object System.Drawing.Size(($leftW - 8), 18)
    $progress.Style = 'Continuous'
    $form.Controls.Add($progress)

    # Log panel (right dock, collapsed by default)
    $pnlLog = New-Object System.Windows.Forms.Panel
    $pnlLog.BackColor = [System.Drawing.Color]::FromArgb(22, 22, 26)
    $pnlLog.Visible = $false
    $form.Controls.Add($pnlLog)

    $lblLog = New-Object System.Windows.Forms.Label
    $lblLog.Text = 'Log'
    $lblLog.ForeColor = $muted
    $lblLog.Location = New-Object System.Drawing.Point(8, 6)
    $lblLog.AutoSize = $true
    $pnlLog.Controls.Add($lblLog)

    $txtLog = New-Object System.Windows.Forms.TextBox
    $txtLog.Multiline = $true
    $txtLog.ScrollBars = 'Vertical'
    $txtLog.ReadOnly = $true
    $txtLog.BackColor = [System.Drawing.Color]::FromArgb(18, 18, 22)
    $txtLog.ForeColor = $fg
    $txtLog.BorderStyle = 'FixedSingle'
    $txtLog.Font = New-Object System.Drawing.Font('Consolas', 8.5)
    $pnlLog.Controls.Add($txtLog)

    # Catalog data
    $script:AppItems = @()
    $script:TweakItems = @()
    $appCat = Get-WinFormatAppCatalog
    $tweakCat = Get-WinFormatTweakCatalog

    foreach ($a in $appCat) {
        $label = "[----] [{0}] {1}" -f $a.Category, $a.Name
        $idx = $clApps.Items.Add($label)
        $script:AppItems += [pscustomobject]@{ Index = $idx; Id = $a.Id; Name = $a.Name; Category = $a.Category }
    }
    foreach ($t in $tweakCat) {
        $label = "[----] [{0}|{1}] {2}" -f $t.Category, $t.Risk, $t.Name
        $idx = $clTweaks.Items.Add($label)
        $script:TweakItems += [pscustomobject]@{
            Index = $idx; Id = $t.Id; Name = $t.Name; Risk = $t.Risk
            Category = $t.Category; Mandatory = [bool]$t.Mandatory
        }
    }

    function Write-UiLog([string]$msg) {
        if ([string]::IsNullOrEmpty($msg)) { return }
        $ts = Get-Date -Format 'HH:mm:ss'
        $line = "[$ts] $msg"
        try {
            if ($txtLog.IsDisposed) { return }
            if ($txtLog.InvokeRequired) {
                $txtLog.BeginInvoke([Action[string]]{
                    param($m)
                    if (-not $txtLog.IsDisposed) { $txtLog.AppendText($m + [Environment]::NewLine) }
                }, $line) | Out-Null
            } else {
                $txtLog.AppendText($line + [Environment]::NewLine)
            }
        } catch {}
    }

    function Set-Status([string]$text, [string]$level = 'info') {
        $lblStatus.Text = $text
        switch ($level) {
            'ok'   { $pnlStatus.BackColor = [System.Drawing.Color]::FromArgb(35, 55, 40); $lblStatus.ForeColor = $okColor }
            'warn' { $pnlStatus.BackColor = [System.Drawing.Color]::FromArgb(55, 50, 30); $lblStatus.ForeColor = $warnColor }
            'err'  { $pnlStatus.BackColor = [System.Drawing.Color]::FromArgb(55, 35, 35); $lblStatus.ForeColor = $danger }
            default { $pnlStatus.BackColor = $panelBg; $lblStatus.ForeColor = $fg }
        }
    }

    function Set-LogCollapsed([bool]$collapsed) {
        $script:WfLogCollapsed = $collapsed
        if ($collapsed) {
            $pnlLog.Visible = $false
            $form.ClientSize = New-Object System.Drawing.Size(($leftW + 24), $form.ClientSize.Height)
            $btnLog.Text = (S 'BtnShowLog' '>> Show Log')
        } else {
            $pnlLog.Visible = $true
            $form.ClientSize = New-Object System.Drawing.Size(($leftW + $logW + 32), $form.ClientSize.Height)
            $pnlLog.Location = New-Object System.Drawing.Point(($leftW + 16), 42)
            $pnlLog.Size = New-Object System.Drawing.Size($logW, ($form.ClientSize.Height - 58))
            $txtLog.Location = New-Object System.Drawing.Point(8, 28)
            $txtLog.Size = New-Object System.Drawing.Size(($logW - 16), ($pnlLog.Height - 36))
            $btnLog.Text = (S 'BtnHideLog' '<< Hide Log')
        }
    }

    function Format-AppLabel($item, [string]$state) {
        $tag = switch ($state) {
            'Installed' { 'OK  ' }
            'Missing'   { 'NEED' }
            default     { '??  ' }
        }
        return "[{0}] [{1}] {2}" -f $tag, $item.Category, $item.Name
    }

    function Format-TweakLabel($item, [string]$state) {
        $tag = switch ($state) {
            'Applied'   { 'OK  ' }
            'Needed'    { 'NEED' }
            'Skippable' { 'ACT ' }
            default     { '??  ' }
        }
        return "[{0}] [{1}|{2}] {3}" -f $tag, $item.Category, $item.Risk, $item.Name
    }

    function Update-ListLabelsFromScan($scan) {
        $script:AppStatus = @{}
        $script:TweakStatus = @{}
        foreach ($s in $scan.Apps) { $script:AppStatus[$s.Id] = $s }
        foreach ($s in $scan.Tweaks) { $script:TweakStatus[$s.Id] = $s }

        for ($i = 0; $i -lt $script:AppItems.Count; $i++) {
            $item = $script:AppItems[$i]
            $st = if ($script:AppStatus.ContainsKey($item.Id)) { $script:AppStatus[$item.Id].State } else { '??' }
            $checked = $clApps.GetItemChecked($i)
            $clApps.Items[$i] = (Format-AppLabel $item $st)
            $clApps.SetItemChecked($i, $checked)
        }
        for ($i = 0; $i -lt $script:TweakItems.Count; $i++) {
            $item = $script:TweakItems[$i]
            $st = if ($script:TweakStatus.ContainsKey($item.Id)) { $script:TweakStatus[$item.Id].State } else { '??' }
            $checked = $clTweaks.GetItemChecked($i)
            $clTweaks.Items[$i] = (Format-TweakLabel $item $st)
            $clTweaks.SetItemChecked($i, $checked)
        }
    }

    function Load-DefaultPreset {
        $preset = Get-WinFormatDefaultPreset -Root $Root
        $appSet = @{}
        foreach ($id in @($preset.apps)) { $appSet[[string]$id] = $true }
        $tweakSet = @{}
        foreach ($id in @($preset.tweaks)) { $tweakSet[[string]$id] = $true }

        for ($i = 0; $i -lt $script:AppItems.Count; $i++) {
            $id = $script:AppItems[$i].Id
            # Prefer checking only Missing apps after scan; if no scan yet, use preset
            $check = $appSet.ContainsKey($id)
            if ($script:AppStatus.ContainsKey($id) -and -not $script:AppStatus[$id].NeedsAction) {
                $check = $false  # already installed -> uncheck for safe apply
            }
            $clApps.SetItemChecked($i, $check)
        }
        for ($i = 0; $i -lt $script:TweakItems.Count; $i++) {
            $id = $script:TweakItems[$i].Id
            $force = $script:TweakItems[$i].Mandatory
            $check = ($force -or $tweakSet.ContainsKey($id))
            # Uncheck already-applied sticky tweaks (not restore_point)
            if ($script:TweakStatus.ContainsKey($id)) {
                $st = $script:TweakStatus[$id]
                if ($st.State -eq 'Applied' -and $id -ne 'restore_point') {
                    $check = $false
                }
            }
            $clTweaks.SetItemChecked($i, $check)
        }
        Write-UiLog 'Preset loaded (already-OK items auto-unchecked)'
    }

    function Get-SelectedAppIds {
        $ids = @()
        for ($i = 0; $i -lt $script:AppItems.Count; $i++) {
            if ($clApps.GetItemChecked($i)) { $ids += $script:AppItems[$i].Id }
        }
        return $ids
    }

    function Get-SelectedTweakIds {
        $ids = @()
        for ($i = 0; $i -lt $script:TweakItems.Count; $i++) {
            if ($clTweaks.GetItemChecked($i)) { $ids += $script:TweakItems[$i].Id }
        }
        return $ids
    }

    function Invoke-UiPreflightAndScan {
        Write-UiLog 'Preflight (gates)...'
        $r = Invoke-WinFormatPreflight -Root $Root
        $script:WfCanRun = $r.CanRun
        $btnApply.Enabled = $r.CanRun -and (-not $script:WfBusy)
        $btnElevate.Visible = -not $r.IsAdmin

        $fails = @($r.Checks | Where-Object { $_.Status -eq 'Fail' })
        $warns = @($r.Checks | Where-Object { $_.Status -eq 'Warn' })
        if ($r.CanRun -and $warns.Count -eq 0) {
            Write-UiLog ("Preflight OK - Ready ({0} checks)" -f $r.Checks.Count)
        } elseif ($r.CanRun) {
            Write-UiLog ("Preflight OK with {0} warning(s)" -f $warns.Count)
            foreach ($w in $warns) { Write-UiLog ("  [Warn] {0}: {1}" -f $w.Name, $w.Detail) }
        } else {
            Write-UiLog ("Preflight blocked - {0} fail(s)" -f $fails.Count)
            foreach ($f in $fails) { Write-UiLog ("  [Fail] {0}: {1}" -f $f.Name, $f.Detail) }
            Set-Status (S 'StatusPreflightFail' 'Preflight blocked') 'err'
        }

        # System scan (read-only)
        Set-Status 'Scanning system (read-only)...' 'warn'
        [System.Windows.Forms.Application]::DoEvents()
        $scan = Invoke-WinFormatSystemScan -OnLog { param($m) Write-UiLog $m }
        Update-ListLabelsFromScan $scan
        Load-DefaultPreset

        if ($r.CanRun) {
            Set-Status ("Scan done - apps missing: $($scan.AppsMissing) | tweaks needed: ~$($scan.TweaksNeeded)") 'ok'
        }
        return $r
    }

    # Events
    $btnElevate.Add_Click({
        if (Start-WinFormatElevated -Root $Root) { $form.Close() }
        else { Write-UiLog 'UAC elevation cancelled or failed' }
    })
    $btnPreset.Add_Click({ Load-DefaultPreset })
    $btnAll.Add_Click({
        for ($i = 0; $i -lt $clApps.Items.Count; $i++) { $clApps.SetItemChecked($i, $true) }
        for ($i = 0; $i -lt $clTweaks.Items.Count; $i++) { $clTweaks.SetItemChecked($i, $true) }
    })
    $btnNone.Add_Click({
        for ($i = 0; $i -lt $clApps.Items.Count; $i++) { $clApps.SetItemChecked($i, $false) }
        for ($i = 0; $i -lt $clTweaks.Items.Count; $i++) {
            $clTweaks.SetItemChecked($i, $false)
        }
    })
    $btnRescan.Add_Click({
        if ($script:WfBusy) { return }
        Invoke-UiPreflightAndScan | Out-Null
    })
    $btnLog.Add_Click({
        Set-LogCollapsed (-not $script:WfLogCollapsed)
    })

    $btnApply.Add_Click({
        if ($script:WfBusy) { return }
        if (-not $script:WfCanRun) {
            [System.Windows.Forms.MessageBox]::Show(
                (S 'StatusNeedAdmin' 'Admin required'),
                (S 'AppTitle' 'WinFormat'),
                'OK', 'Warning') | Out-Null
            return
        }

        $appIds = @(Get-SelectedAppIds)
        $tweakIds = @(Get-SelectedTweakIds)

        if ($appIds.Count -eq 0 -and $tweakIds.Count -eq 0) {
            [System.Windows.Forms.MessageBox]::Show('Nothing selected.', (S 'AppTitle' 'WinFormat'), 'OK', 'Information') | Out-Null
            return
        }

        $appNames = ($script:AppItems | Where-Object { $appIds -contains $_.Id } | ForEach-Object { $_.Name }) -join ', '
        $dangerTweaks = @($script:TweakItems | Where-Object { ($tweakIds -contains $_.Id) -and $_.Risk -eq 'dangerous' } | ForEach-Object { $_.Name })
        $msg = @"
This will change this PC.

Apps selected: $($appIds.Count)
Tweaks selected: $($tweakIds.Count)

Already-OK items are SKIPPED automatically.

Apps: $appNames
"@
        if ($dangerTweaks.Count -gt 0) {
            $msg += "`n`nDANGEROUS: " + ($dangerTweaks -join ', ')
        }
        $msg += "`n`nContinue?"
        $dr = [System.Windows.Forms.MessageBox]::Show($msg, (S 'ConfirmTitle' 'Confirm'), 'YesNo', 'Warning')
        if ($dr -ne [System.Windows.Forms.DialogResult]::Yes) { return }

        $script:WfBusy = $true
        $btnApply.Enabled = $false
        $btnRescan.Enabled = $false
        $btnPreset.Enabled = $false
        Set-Status (S 'StatusBusy' 'Working...') 'warn'
        if ($script:WfLogCollapsed) { Set-LogCollapsed $false }
        $progress.Value = 0
        $progress.Maximum = [Math]::Max(1, ($appIds.Count + $tweakIds.Count))
        [System.Windows.Forms.Application]::DoEvents()

        $onLog = {
            param($m)
            Write-UiLog $m
            [System.Windows.Forms.Application]::DoEvents()
        }
        $onProg = {
            param($cur, $total, $id)
            $progress.Maximum = [Math]::Max(1, $total)
            $progress.Value = [Math]::Min($cur, $progress.Maximum)
            Set-Status ("Working: $id ($cur/$total)") 'warn'
            [System.Windows.Forms.Application]::DoEvents()
        }

        try {
            $result = Invoke-WinFormatApply -Root $Root -AppIds $appIds -TweakIds $tweakIds `
                -OnLog $onLog -OnProgress $onProg -SkipAlreadyDone $true

            $done = "Apply finished.`nOK: $($result.OkCount)`nFailed: $($result.FailCount)`nSkipped (already done): $($result.SkipCount)`n`nLog:`n$($result.LogPath)"
            [System.Windows.Forms.MessageBox]::Show($done, (S 'DoneTitle' 'Done'), 'OK', 'Information') | Out-Null
            if ($result.FailCount -eq 0) {
                Set-Status ("Done - OK $($result.OkCount) / skipped $($result.SkipCount)") 'ok'
            } else {
                Set-Status 'Done with failures' 'warn'
            }

            $scan = Invoke-WinFormatSystemScan -OnLog { param($m) Write-UiLog $m }
            Update-ListLabelsFromScan $scan
        } catch {
            Write-UiLog ("ERROR: " + $_.Exception.Message)
            Set-Status 'Failed' 'err'
            [System.Windows.Forms.MessageBox]::Show($_.Exception.Message, 'WinFormat', 'OK', 'Error') | Out-Null
        } finally {
            $script:WfBusy = $false
            $btnApply.Enabled = $script:WfCanRun
            $btnRescan.Enabled = $true
            $btnPreset.Enabled = $true
            $progress.Value = $progress.Maximum
        }
    })

    $form.Add_Shown({
        Set-LogCollapsed $true
        Invoke-UiPreflightAndScan | Out-Null
    })

    [void]$form.ShowDialog()
}
