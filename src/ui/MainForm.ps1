function Show-WbtMainForm {
    param(
        [Parameter(Mandatory)][string]$Root,
        [Parameter(Mandatory)]$Paths,
        [string]$Version = '0.1.0',
        [hashtable]$Strings = @{},
        [string]$UiLanguage = 'en-US'
    )

    $script:WbtS = $Strings
    $script:WbtAll = @()
    $script:WbtLogCollapsed = $true
    $script:WbtExpandedClient = $null
    $script:WbtIsAdmin = Test-WbtIsAdmin
    $script:WbtBusy = $false

    function S([string]$Key, [string]$Fallback) {
        if ($script:WbtS -and $script:WbtS.ContainsKey($Key) -and $script:WbtS[$Key]) {
            return [string]$script:WbtS[$Key]
        }
        return $Fallback
    }

    # Win11 Task Manager-ish palette
    $bg       = [System.Drawing.Color]::FromArgb(28, 28, 28)
    $panelBg  = [System.Drawing.Color]::FromArgb(37, 37, 38)
    $headerBg = [System.Drawing.Color]::FromArgb(45, 45, 48)
    $fg       = [System.Drawing.Color]::FromArgb(241, 241, 241)
    $muted    = [System.Drawing.Color]::FromArgb(160, 160, 160)
    $accent   = [System.Drawing.Color]::FromArgb(0, 120, 212)
    $danger   = [System.Drawing.Color]::FromArgb(232, 17, 35)
    $okColor  = [System.Drawing.Color]::FromArgb(16, 124, 16)
    $warnColor= [System.Drawing.Color]::FromArgb(255, 185, 0)
    $gridAlt  = [System.Drawing.Color]::FromArgb(32, 32, 32)

    $logDockW = 300
    $formW = 1100
    $formH = 700

    $form = New-Object System.Windows.Forms.Form
    $form.Text = ("{0}  v{1}" -f (S 'AppTitle' 'WinBootTruth'), $Version)
    $form.StartPosition = 'CenterScreen'
    $form.BackColor = $bg
    $form.ForeColor = $fg
    $form.Font = New-Object System.Drawing.Font('Segoe UI', 9)
    $form.ClientSize = New-Object System.Drawing.Size($formW, $formH)
    $form.MinimumSize = New-Object System.Drawing.Size(900, 560)

    function New-ToolBtn([string]$text, [int]$w) {
        $b = New-Object System.Windows.Forms.Button
        $b.Text = $text
        $b.Width = $w
        $b.Height = 30
        $b.FlatStyle = 'Flat'
        $b.FlatAppearance.BorderColor = [System.Drawing.Color]::FromArgb(70, 70, 70)
        $b.BackColor = [System.Drawing.Color]::FromArgb(50, 50, 52)
        $b.ForeColor = $fg
        $b.Margin = New-Object System.Windows.Forms.Padding(0, 0, 6, 0)
        $b.Cursor = [System.Windows.Forms.Cursors]::Hand
        return $b
    }

    # Build panels first; dock order applied at the end (Fill first, then Tops bottom-up)
    $pnlStatus = New-Object System.Windows.Forms.Panel
    $pnlStatus.Height = 32
    $pnlStatus.BackColor = $panelBg

    $lblStatus = New-Object System.Windows.Forms.Label
    $lblStatus.Dock = 'Fill'
    $lblStatus.TextAlign = 'MiddleLeft'
    $lblStatus.Padding = New-Object System.Windows.Forms.Padding(12, 0, 12, 0)
    $lblStatus.Text = (S 'StatusReady' 'Ready')
    $lblStatus.ForeColor = $fg
    $pnlStatus.Controls.Add($lblStatus)

    $pnlTool = New-Object System.Windows.Forms.Panel
    $pnlTool.Height = 48
    $pnlTool.BackColor = $headerBg
    $pnlTool.Padding = New-Object System.Windows.Forms.Padding(8, 8, 8, 8)

    $flowTool = New-Object System.Windows.Forms.FlowLayoutPanel
    $flowTool.Dock = 'Fill'
    $flowTool.WrapContents = $false
    $flowTool.BackColor = $headerBg
    $pnlTool.Controls.Add($flowTool)

    $btnRefresh = New-ToolBtn (S 'BtnRefresh' 'Refresh') 90
    $btnAdd = New-ToolBtn (S 'BtnAdd' 'Add startup...') 120
    $btnDisable = New-ToolBtn (S 'BtnDisable' 'Disable') 90
    $btnEnable = New-ToolBtn (S 'BtnEnable' 'Enable') 90
    $btnEnd = New-ToolBtn (S 'BtnEndTask' 'End task') 100
    $btnEnd.BackColor = [System.Drawing.Color]::FromArgb(90, 30, 30)
    $btnFolder = New-ToolBtn (S 'BtnOpenFolder' 'Open folder') 110
    $btnHow = New-ToolBtn (S 'BtnHowTo' 'How to disable') 120
    $btnLog = New-ToolBtn (S 'BtnShowLog' 'Show Log') 100
    $btnElevate = New-ToolBtn (S 'BtnElevate' 'Run as Administrator') 160
    if ($script:WbtIsAdmin) { $btnElevate.Enabled = $false; $btnElevate.Text = 'Admin' }

    foreach ($b in @($btnRefresh, $btnAdd, $btnDisable, $btnEnable, $btnEnd, $btnFolder, $btnHow, $btnLog, $btnElevate)) {
        $flowTool.Controls.Add($b)
    }

    $pnlFilter = New-Object System.Windows.Forms.Panel
    $pnlFilter.Height = 40
    $pnlFilter.BackColor = $panelBg
    $pnlFilter.Padding = New-Object System.Windows.Forms.Padding(10, 6, 10, 6)

    $chkSystem = New-Object System.Windows.Forms.CheckBox
    $chkSystem.Text = (S 'ChkShowSystem' 'Show Windows / Microsoft system entries')
    $chkSystem.AutoSize = $true
    $chkSystem.ForeColor = $fg
    $chkSystem.Location = New-Object System.Drawing.Point(12, 10)
    $pnlFilter.Controls.Add($chkSystem)

    $chkEnabled = New-Object System.Windows.Forms.CheckBox
    $chkEnabled.Text = (S 'ChkEnabledOnly' 'Enabled only')
    $chkEnabled.AutoSize = $true
    $chkEnabled.ForeColor = $fg
    $chkEnabled.Location = New-Object System.Drawing.Point(340, 10)
    $pnlFilter.Controls.Add($chkEnabled)

    $lblGroup = New-Object System.Windows.Forms.Label
    $lblGroup.Text = (S 'LblGroup' 'Group:')
    $lblGroup.AutoSize = $true
    $lblGroup.Location = New-Object System.Drawing.Point(470, 12)
    $lblGroup.ForeColor = $muted
    $pnlFilter.Controls.Add($lblGroup)

    $cmbGroup = New-Object System.Windows.Forms.ComboBox
    $cmbGroup.DropDownStyle = 'DropDownList'
    $cmbGroup.Width = 130
    $cmbGroup.Location = New-Object System.Drawing.Point(520, 8)
    $cmbGroup.BackColor = [System.Drawing.Color]::FromArgb(50, 50, 52)
    $cmbGroup.ForeColor = $fg
    $cmbGroup.FlatStyle = 'Flat'
    [void]$cmbGroup.Items.Add((S 'GroupNone' 'None'))
    [void]$cmbGroup.Items.Add((S 'GroupType' 'By type'))
    [void]$cmbGroup.Items.Add((S 'GroupPublisher' 'By publisher'))
    [void]$cmbGroup.Items.Add((S 'GroupRunning' 'By running'))
    $cmbGroup.SelectedIndex = 1
    $pnlFilter.Controls.Add($cmbGroup)

    $lblSearch = New-Object System.Windows.Forms.Label
    $lblSearch.Text = (S 'LblSearch' 'Search:')
    $lblSearch.AutoSize = $true
    $lblSearch.Location = New-Object System.Drawing.Point(670, 12)
    $lblSearch.ForeColor = $muted
    $pnlFilter.Controls.Add($lblSearch)

    $txtSearch = New-Object System.Windows.Forms.TextBox
    $txtSearch.Width = 200
    $txtSearch.Location = New-Object System.Drawing.Point(725, 8)
    $txtSearch.BackColor = [System.Drawing.Color]::FromArgb(50, 50, 52)
    $txtSearch.ForeColor = $fg
    $txtSearch.BorderStyle = 'FixedSingle'
    $pnlFilter.Controls.Add($txtSearch)

    $lblCount = New-Object System.Windows.Forms.Label
    $lblCount.AutoSize = $true
    $lblCount.ForeColor = $muted
    $lblCount.Location = New-Object System.Drawing.Point(940, 12)
    $lblCount.Text = ''
    $pnlFilter.Controls.Add($lblCount)

    # --- Main: list + details ---
    $pnlMain = New-Object System.Windows.Forms.Panel
    $pnlMain.BackColor = $bg
    $pnlMain.Padding = New-Object System.Windows.Forms.Padding(8)

    $pnlLogDock = New-Object System.Windows.Forms.Panel
    $pnlLogDock.Width = 0
    $pnlLogDock.BackColor = $panelBg
    $pnlLogDock.Visible = $false

    $pnlLogHeader = New-Object System.Windows.Forms.Panel
    $pnlLogHeader.Dock = 'Top'
    $pnlLogHeader.Height = 36
    $pnlLogHeader.BackColor = $headerBg
    $pnlLogDock.Controls.Add($pnlLogHeader)

    $btnPreflight = New-ToolBtn (S 'BtnPreflight' 'Run Preflight') 110
    $btnPreflight.Location = New-Object System.Drawing.Point(6, 4)
    $pnlLogHeader.Controls.Add($btnPreflight)

    $btnClearLog = New-ToolBtn (S 'BtnClearLog' 'Clear log') 90
    $btnClearLog.Location = New-Object System.Drawing.Point(122, 4)
    $pnlLogHeader.Controls.Add($btnClearLog)

    $txtLog = New-Object System.Windows.Forms.TextBox
    $txtLog.Multiline = $true
    $txtLog.ReadOnly = $true
    $txtLog.ScrollBars = 'Vertical'
    $txtLog.Dock = 'Fill'
    $txtLog.BackColor = [System.Drawing.Color]::FromArgb(20, 20, 20)
    $txtLog.ForeColor = [System.Drawing.Color]::FromArgb(200, 200, 200)
    $txtLog.Font = New-Object System.Drawing.Font('Consolas', 8.5)
    $txtLog.BorderStyle = 'None'
    $pnlLogDock.Controls.Add($txtLog)
    $txtLog.BringToFront()

    # ListView
    $lv = New-Object System.Windows.Forms.ListView
    $lv.Dock = 'Fill'
    $lv.View = 'Details'
    $lv.FullRowSelect = $true
    $lv.GridLines = $false
    $lv.MultiSelect = $false
    $lv.HideSelection = $false
    $lv.HeaderStyle = 'Nonclickable'
    $lv.BackColor = [System.Drawing.Color]::FromArgb(30, 30, 30)
    $lv.ForeColor = $fg
    $lv.BorderStyle = 'FixedSingle'
    $lv.Font = New-Object System.Drawing.Font('Segoe UI', 9)
    $lv.ShowGroups = $true
    [void]$lv.Columns.Add((S 'ColName' 'Name'), 180)
    [void]$lv.Columns.Add((S 'ColStatus' 'Startup'), 90)
    [void]$lv.Columns.Add((S 'ColRunning' 'Running'), 90)
    [void]$lv.Columns.Add((S 'ColPublisher' 'Publisher'), 140)
    [void]$lv.Columns.Add((S 'ColType' 'Type'), 110)
    [void]$lv.Columns.Add((S 'ColCommand' 'Command'), 280)
    [void]$lv.Columns.Add((S 'ColLocation' 'Location'), 220)

    # Details bottom
    $pnlDetails = New-Object System.Windows.Forms.Panel
    $pnlDetails.Dock = 'Bottom'
    $pnlDetails.Height = 140
    $pnlDetails.BackColor = $panelBg
    $pnlDetails.Padding = New-Object System.Windows.Forms.Padding(8)

    $lblDetTitle = New-Object System.Windows.Forms.Label
    $lblDetTitle.Text = (S 'LblDetails' 'Details')
    $lblDetTitle.Dock = 'Top'
    $lblDetTitle.Height = 22
    $lblDetTitle.ForeColor = $muted
    $pnlDetails.Controls.Add($lblDetTitle)

    $txtDetails = New-Object System.Windows.Forms.TextBox
    $txtDetails.Multiline = $true
    $txtDetails.ReadOnly = $true
    $txtDetails.ScrollBars = 'Vertical'
    $txtDetails.Dock = 'Fill'
    $txtDetails.BackColor = [System.Drawing.Color]::FromArgb(25, 25, 25)
    $txtDetails.ForeColor = $fg
    $txtDetails.BorderStyle = 'None'
    $txtDetails.Font = New-Object System.Drawing.Font('Consolas', 8.5)
    $pnlDetails.Controls.Add($txtDetails)
    $txtDetails.BringToFront()

    $pnlMain.Controls.Add($lv)
    $pnlMain.Controls.Add($pnlDetails)

    # Dock order: Fill first, then Right, then Top from bottom-of-stack to top-of-window
    # Visual top -> bottom: Tool, Filter, Status, Main
    $pnlMain.Dock = 'Fill'
    $form.Controls.Add($pnlMain)
    $pnlLogDock.Dock = 'Right'
    $form.Controls.Add($pnlLogDock)
    $pnlStatus.Dock = 'Top'
    $form.Controls.Add($pnlStatus)
    $pnlFilter.Dock = 'Top'
    $form.Controls.Add($pnlFilter)
    $pnlTool.Dock = 'Top'
    $form.Controls.Add($pnlTool)

    # Entry lookup by list item
    $script:WbtItemMap = @{}

    function Write-UiLog([string]$msg) {
        if ([string]::IsNullOrEmpty($msg)) { return }
        $ts = Get-Date -Format 'HH:mm:ss'
        $line = "[$ts] $msg"
        try {
            if ($txtLog -and -not $txtLog.IsDisposed) {
                $txtLog.AppendText($line + [Environment]::NewLine)
            }
        } catch {}
        try {
            Add-Content -LiteralPath $Paths.LogFile -Value $line -Encoding UTF8 -ErrorAction SilentlyContinue
        } catch {}
    }

    function Set-Status([string]$text, [string]$level = 'info') {
        $lblStatus.Text = $text
        # Keep banner quiet — never a loud green wash over the list
        switch ($level) {
            'ok'   { $pnlStatus.BackColor = $panelBg; $lblStatus.ForeColor = [System.Drawing.Color]::FromArgb(140, 220, 140) }
            'warn' { $pnlStatus.BackColor = [System.Drawing.Color]::FromArgb(48, 44, 28); $lblStatus.ForeColor = $warnColor }
            'err'  { $pnlStatus.BackColor = [System.Drawing.Color]::FromArgb(48, 32, 32); $lblStatus.ForeColor = $danger }
            default { $pnlStatus.BackColor = $panelBg; $lblStatus.ForeColor = $fg }
        }
    }

    function Set-Busy([bool]$on) {
        $script:WbtBusy = $on
        foreach ($c in @($btnRefresh, $btnAdd, $btnDisable, $btnEnable, $btnEnd, $btnFolder, $btnHow, $chkSystem, $chkEnabled, $cmbGroup, $txtSearch)) {
            try { $c.Enabled = -not $on } catch {}
        }
        $form.Cursor = if ($on) { [System.Windows.Forms.Cursors]::WaitCursor } else { [System.Windows.Forms.Cursors]::Default }
    }

    function Get-SelectedEntry {
        if ($lv.SelectedItems.Count -lt 1) { return $null }
        $tag = $lv.SelectedItems[0].Tag
        if (-not $tag) { return $null }
        return $script:WbtAll | Where-Object { $_.Id -eq [string]$tag } | Select-Object -First 1
    }

    function Update-Details {
        $e = Get-SelectedEntry
        if (-not $e) {
            $txtDetails.Text = ''
            return
        }
        $running = if ($e.Running) { "Yes ($($e.Pids -join ', '))" } else { 'No' }
        $tpl = S 'DetailsTemplate' 'Name: {0}`nType: {1}`nStartup: {2}`nRunning: {3}`nPublisher: {4}`nImage: {5}`nFolder: {6}`nLocation: {7}`nCommand: {8}`nCan auto-disable: {9}`nNeeds admin: {10}`nPIDs: {11}'
        $txtDetails.Text = ($tpl -f $e.Name, $e.Type, $e.Enabled, $running, $e.Publisher, $e.ImagePath, $e.Folder, $e.Location, $e.Command, $e.CanDisable, $e.NeedsAdmin, ($e.Pids -join ', '))
    }

    function Get-FilteredEntries {
        $items = @($script:WbtAll)
        if (-not $chkSystem.Checked) {
            $items = @($items | Where-Object { -not $_.IsSystem })
        }
        if ($chkEnabled.Checked) {
            $items = @($items | Where-Object { $_.Enabled -eq 'Yes' })
        }
        $q = $txtSearch.Text.Trim()
        if ($q) {
            $items = @($items | Where-Object {
                    $_.Name -like "*$q*" -or $_.Publisher -like "*$q*" -or $_.Type -like "*$q*" -or
                    $_.Command -like "*$q*" -or $_.Location -like "*$q*" -or $_.Folder -like "*$q*"
                })
        }
        return $items
    }

    function Refresh-ListView {
        $lv.BeginUpdate()
        try {
            $lv.Items.Clear()
            $lv.Groups.Clear()
            $filtered = Get-FilteredEntries
            $groupMode = $cmbGroup.SelectedIndex
            $groups = @{}

            # Per-cell colors (not whole-row green washing Yes/No)
            $colOn  = [System.Drawing.Color]::FromArgb(100, 200, 255)   # startup enabled
            $colOff = [System.Drawing.Color]::FromArgb(150, 150, 155)   # startup disabled
            $colRun = [System.Drawing.Color]::FromArgb(120, 210, 120)   # running now
            $colIdle= [System.Drawing.Color]::FromArgb(130, 130, 135)   # not running

            foreach ($e in ($filtered | Sort-Object Type, Name)) {
                $gkey = ''
                switch ($groupMode) {
                    1 { $gkey = $e.Type }
                    2 { $gkey = if ($e.Publisher) { $e.Publisher } else { '(unknown publisher)' } }
                    3 { $gkey = if ($e.Running) { 'Running now' } else { 'Not running' } }
                    default { $gkey = '' }
                }
                $startupText = if ($e.Enabled -eq 'Yes') { 'Enabled' } else { 'Disabled' }
                $runningText = if ($e.Running) { 'Running' } else { 'Stopped' }

                $item = New-Object System.Windows.Forms.ListViewItem($e.Name)
                $item.UseItemStyleForSubItems = $false
                $item.ForeColor = $fg
                $item.BackColor = $lv.BackColor

                $siStartup = $item.SubItems.Add($startupText)
                $siStartup.ForeColor = $(if ($e.Enabled -eq 'Yes') { $colOn } else { $colOff })
                $siStartup.BackColor = $lv.BackColor

                $siRun = $item.SubItems.Add($runningText)
                $siRun.ForeColor = $(if ($e.Running) { $colRun } else { $colIdle })
                $siRun.BackColor = $lv.BackColor

                $siPub = $item.SubItems.Add($(if ($e.Publisher) { $e.Publisher } else { '' }))
                $siPub.ForeColor = $fg
                $siPub.BackColor = $lv.BackColor

                $siType = $item.SubItems.Add($e.Type)
                $siType.ForeColor = $muted
                $siType.BackColor = $lv.BackColor

                $siCmd = $item.SubItems.Add($e.Command)
                $siCmd.ForeColor = $fg
                $siCmd.BackColor = $lv.BackColor

                $siLoc = $item.SubItems.Add($e.Location)
                $siLoc.ForeColor = $muted
                $siLoc.BackColor = $lv.BackColor

                $item.Tag = $e.Id
                if ($gkey) {
                    if (-not $groups.ContainsKey($gkey)) {
                        $grp = New-Object System.Windows.Forms.ListViewGroup($gkey, $gkey)
                        $groups[$gkey] = $grp
                        [void]$lv.Groups.Add($grp)
                    }
                    $item.Group = $groups[$gkey]
                }
                [void]$lv.Items.Add($item)
            }
            $lblCount.Text = ((S 'LblCount' '{0} items') -f $filtered.Count)
        } finally {
            $lv.EndUpdate()
        }
        Update-Details
    }

    function Invoke-ScanUi {
        Set-Busy $true
        Set-Status (S 'StatusScanning' 'Scanning autostart sources...') 'info'
        Write-UiLog 'Scan started...'
        $form.Refresh()
        try {
            $progress = {
                param($m)
                Write-UiLog $m
                [System.Windows.Forms.Application]::DoEvents()
            }
            $script:WbtAll = @(Invoke-WbtScan -OnProgress $progress)
            Write-UiLog ("Scan finished: {0} entries" -f $script:WbtAll.Count)
            Refresh-ListView
            $shown = (Get-FilteredEntries).Count
            Set-Status ((S 'StatusScanDone' 'Scan complete: {0} shown ({1} total)') -f $shown, $script:WbtAll.Count) 'ok'
        } catch {
            $err = $_.Exception.Message
            Write-UiLog "Scan error: $err"
            try { $err | Set-Content -LiteralPath $Paths.LastError -Encoding UTF8 } catch {}
            Set-Status "Scan failed: $err" 'err'
            [System.Windows.Forms.MessageBox]::Show($err, 'WinBootTruth', 'OK', 'Error') | Out-Null
        } finally {
            Set-Busy $false
        }
    }

    function Invoke-PreflightUi {
        Write-UiLog 'Preflight...'
        $r = Invoke-WbtPreflight -Paths $Paths
        $script:WbtIsAdmin = $r.IsAdmin
        $fails = @($r.Checks | Where-Object { $_.Status -eq 'Fail' })
        $warns = @($r.Checks | Where-Object { $_.Status -eq 'Warn' })
        foreach ($c in $r.Checks) {
            Write-UiLog ("Preflight [{0}] {1}: {2}" -f $c.Status, $c.Name, $c.Detail)
        }
        if ($r.CanRun -and $warns.Count -eq 0) {
            Write-UiLog ((S 'LogPreflightOk' 'Preflight OK - Ready ({0} checks)') -f $r.Checks.Count)
            Set-Status (S 'StatusReady' 'Ready') 'ok'
        } elseif ($r.CanRun) {
            Write-UiLog ((S 'LogPreflightWarn' 'Preflight OK - Ready with {0} warning(s)') -f $warns.Count)
            Set-Status (S 'StatusNeedAdmin' 'Some actions need Administrator') 'warn'
        } else {
            Write-UiLog ((S 'LogPreflightFail' 'Preflight blocked - {0} fail(s)') -f $fails.Count)
            Set-Status 'Preflight failed' 'err'
        }
        if ($script:WbtIsAdmin) {
            $btnElevate.Enabled = $false
            $btnElevate.Text = 'Admin'
        }
        return $r
    }

    function Show-AddDialog {
        $dlg = New-Object System.Windows.Forms.Form
        $dlg.Text = (S 'MsgAddTitle' 'Add startup app')
        $dlg.FormBorderStyle = 'FixedDialog'
        $dlg.StartPosition = 'CenterParent'
        $dlg.ClientSize = New-Object System.Drawing.Size(480, 240)
        $dlg.BackColor = $bg
        $dlg.ForeColor = $fg
        $dlg.MaximizeBox = $false
        $dlg.MinimizeBox = $false
        $dlg.Font = $form.Font

        $l1 = New-Object System.Windows.Forms.Label
        $l1.Text = (S 'MsgAddName' 'Display name:')
        $l1.Location = New-Object System.Drawing.Point(16, 16)
        $l1.AutoSize = $true
        $dlg.Controls.Add($l1)

        $tName = New-Object System.Windows.Forms.TextBox
        $tName.Location = New-Object System.Drawing.Point(16, 36)
        $tName.Width = 440
        $tName.BackColor = [System.Drawing.Color]::FromArgb(50, 50, 52)
        $tName.ForeColor = $fg
        $dlg.Controls.Add($tName)

        $l2 = New-Object System.Windows.Forms.Label
        $l2.Text = 'EXE:'
        $l2.Location = New-Object System.Drawing.Point(16, 70)
        $l2.AutoSize = $true
        $dlg.Controls.Add($l2)

        $tExe = New-Object System.Windows.Forms.TextBox
        $tExe.Location = New-Object System.Drawing.Point(16, 90)
        $tExe.Width = 360
        $tExe.BackColor = [System.Drawing.Color]::FromArgb(50, 50, 52)
        $tExe.ForeColor = $fg
        $dlg.Controls.Add($tExe)

        $bBrowse = New-ToolBtn '...' 50
        $bBrowse.Location = New-Object System.Drawing.Point(386, 88)
        $dlg.Controls.Add($bBrowse)
        $bBrowse.Add_Click({
                $of = New-Object System.Windows.Forms.OpenFileDialog
                $of.Filter = 'Programs (*.exe)|*.exe|All files (*.*)|*.*'
                $of.Title = (S 'MsgPickExe' 'Select program to start with Windows')
                if ($of.ShowDialog() -eq 'OK') {
                    $tExe.Text = $of.FileName
                    if (-not $tName.Text) {
                        $tName.Text = [System.IO.Path]::GetFileNameWithoutExtension($of.FileName)
                    }
                }
            })

        $l3 = New-Object System.Windows.Forms.Label
        $l3.Text = (S 'MsgAddMethod' 'Method:')
        $l3.Location = New-Object System.Drawing.Point(16, 124)
        $l3.AutoSize = $true
        $dlg.Controls.Add($l3)

        $cMethod = New-Object System.Windows.Forms.ComboBox
        $cMethod.DropDownStyle = 'DropDownList'
        $cMethod.Location = New-Object System.Drawing.Point(16, 144)
        $cMethod.Width = 440
        $cMethod.BackColor = [System.Drawing.Color]::FromArgb(50, 50, 52)
        $cMethod.ForeColor = $fg
        [void]$cMethod.Items.Add((S 'MethodHkcuRun' 'Current user Run key (recommended)'))
        [void]$cMethod.Items.Add((S 'MethodStartupFolder' 'User Startup folder (.lnk)'))
        $cMethod.SelectedIndex = 0
        $dlg.Controls.Add($cMethod)

        $l4 = New-Object System.Windows.Forms.Label
        $l4.Text = (S 'MsgAddArgs' 'Arguments (optional):')
        $l4.Location = New-Object System.Drawing.Point(16, 174)
        $l4.AutoSize = $true
        $dlg.Controls.Add($l4)

        $tArgs = New-Object System.Windows.Forms.TextBox
        $tArgs.Location = New-Object System.Drawing.Point(150, 172)
        $tArgs.Width = 306
        $tArgs.BackColor = [System.Drawing.Color]::FromArgb(50, 50, 52)
        $tArgs.ForeColor = $fg
        $dlg.Controls.Add($tArgs)

        $bOk = New-ToolBtn (S 'MsgAddOk' 'Add') 90
        $bOk.Location = New-Object System.Drawing.Point(270, 200)
        $bCancel = New-ToolBtn (S 'MsgAddCancel' 'Cancel') 90
        $bCancel.Location = New-Object System.Drawing.Point(370, 200)
        $bCancel.DialogResult = [System.Windows.Forms.DialogResult]::Cancel
        $dlg.Controls.Add($bOk)
        $dlg.Controls.Add($bCancel)
        $dlg.CancelButton = $bCancel

        $bOk.Add_Click({
                if (-not $tExe.Text.Trim()) { return }
                $method = if ($cMethod.SelectedIndex -eq 1) { 'StartupFolder' } else { 'HkcuRun' }
                $res = Add-WbtStartupApp -Paths $Paths -ExePath $tExe.Text.Trim() -DisplayName $tName.Text.Trim() -Method $method -Arguments $tArgs.Text
                if ($res.Ok) {
                    Write-UiLog $res.Detail
                    $dlg.DialogResult = [System.Windows.Forms.DialogResult]::OK
                    $dlg.Close()
                } else {
                    Write-UiLog ("Add failed: {0}" -f $res.Detail)
                    [System.Windows.Forms.MessageBox]::Show($res.Detail, 'WinBootTruth', 'OK', 'Error') | Out-Null
                }
            })

        if ($dlg.ShowDialog($form) -eq 'OK') {
            Invoke-ScanUi
        }
    }

    function Toggle-LogDock {
        if ($script:WbtLogCollapsed) {
            $script:WbtLogCollapsed = $false
            $pnlLogDock.Visible = $true
            $pnlLogDock.Width = $logDockW
            $btnLog.Text = (S 'BtnHideLog' 'Hide Log')
            if ($script:WbtExpandedClient) {
                $form.ClientSize = $script:WbtExpandedClient
            } else {
                $form.ClientSize = New-Object System.Drawing.Size(($form.ClientSize.Width + $logDockW), $form.ClientSize.Height)
            }
        } else {
            $script:WbtLogCollapsed = $true
            $script:WbtExpandedClient = $form.ClientSize
            $pnlLogDock.Visible = $false
            $pnlLogDock.Width = 0
            $btnLog.Text = (S 'BtnShowLog' 'Show Log')
            $nw = [Math]::Max($form.MinimumSize.Width - 16, $form.ClientSize.Width - $logDockW)
            $form.ClientSize = New-Object System.Drawing.Size($nw, $form.ClientSize.Height)
        }
    }

    # Events
    $lv.Add_SelectedIndexChanged({ Update-Details })
    $chkSystem.Add_CheckedChanged({ Refresh-ListView })
    $chkEnabled.Add_CheckedChanged({ Refresh-ListView })
    $cmbGroup.Add_SelectedIndexChanged({ Refresh-ListView })
    $txtSearch.Add_TextChanged({ Refresh-ListView })

    $btnRefresh.Add_Click({ Invoke-ScanUi })
    $btnAdd.Add_Click({ Show-AddDialog })
    $btnLog.Add_Click({ Toggle-LogDock })
    $btnPreflight.Add_Click({ Invoke-PreflightUi })
    $btnClearLog.Add_Click({ $txtLog.Clear() })

    $btnElevate.Add_Click({
            try {
                $psi = New-Object System.Diagnostics.ProcessStartInfo
                $psi.FileName = 'powershell.exe'
                $psi.Arguments = "-NoProfile -ExecutionPolicy Bypass -File `"$Root\WinBootTruth.ps1`""
                $psi.Verb = 'runas'
                $psi.UseShellExecute = $true
                [System.Diagnostics.Process]::Start($psi) | Out-Null
                $form.Close()
            } catch {
                Write-UiLog ("Elevation cancelled or failed: {0}" -f $_.Exception.Message)
            }
        })

    $btnDisable.Add_Click({
            $e = Get-SelectedEntry
            if (-not $e) {
                [System.Windows.Forms.MessageBox]::Show((S 'MsgNoSelection' 'Select a row first.'), 'WinBootTruth', 'OK', 'Information') | Out-Null
                return
            }
            if (-not $e.CanDisable) {
                [System.Windows.Forms.MessageBox]::Show((S 'MsgCannotDisable' 'Cannot auto-disable. Use How to disable.'), 'WinBootTruth', 'OK', 'Warning') | Out-Null
                return
            }
            if ($e.Type -eq 'Service') {
                $msg = ((S 'ConfirmDisableSvc' 'WARNING service: {0}') -f $e.Name)
            } else {
                $msg = ((S 'ConfirmDisable' 'Disable {0} type {1}?') -f $e.Name, $e.Type)
            }
            $dr = [System.Windows.Forms.MessageBox]::Show($msg, 'WinBootTruth', 'YesNo', 'Warning')
            if ($dr -ne 'Yes') { return }
            Write-UiLog ("Disable: {0} ({1})" -f $e.Name, $e.Type)
            $res = Disable-WbtEntry -Paths $Paths -Entry $e
            if ($res.Ok) {
                Write-UiLog $res.Detail
                Set-Status (S 'MsgDone' 'Done') 'ok'
                Invoke-ScanUi
            } else {
                Write-UiLog ("Disable failed: {0}" -f $res.Detail)
                Set-Status (S 'MsgFailed' 'Failed') 'err'
                [System.Windows.Forms.MessageBox]::Show($res.Detail, 'WinBootTruth', 'OK', 'Error') | Out-Null
            }
        })

    $btnEnable.Add_Click({
            $e = Get-SelectedEntry
            if (-not $e) {
                [System.Windows.Forms.MessageBox]::Show((S 'MsgNoSelection' 'Select a row first.'), 'WinBootTruth', 'OK', 'Information') | Out-Null
                return
            }
            $msg = ((S 'ConfirmEnable' 'Re-enable {0}?') -f $e.Name)
            if ([System.Windows.Forms.MessageBox]::Show($msg, 'WinBootTruth', 'YesNo', 'Question') -ne 'Yes') { return }
            Write-UiLog ("Enable: {0}" -f $e.Name)
            $res = Enable-WbtEntry -Paths $Paths -Entry $e
            if ($res.Ok) {
                Write-UiLog $res.Detail
                Set-Status (S 'MsgDone' 'Done') 'ok'
                Invoke-ScanUi
            } else {
                Write-UiLog ("Enable failed: {0}" -f $res.Detail)
                [System.Windows.Forms.MessageBox]::Show($res.Detail, 'WinBootTruth', 'OK', 'Error') | Out-Null
            }
        })

    $btnEnd.Add_Click({
            $e = Get-SelectedEntry
            if (-not $e) {
                [System.Windows.Forms.MessageBox]::Show((S 'MsgNoSelection' 'Select a row first.'), 'WinBootTruth', 'OK', 'Information') | Out-Null
                return
            }
            if (-not $e.Running -or $e.Pids.Count -eq 0) {
                [System.Windows.Forms.MessageBox]::Show((S 'MsgNotRunning' 'Not running right now.'), 'WinBootTruth', 'OK', 'Information') | Out-Null
                return
            }
            $msg = ((S 'ConfirmEndTask' 'End {0} PIDs {1}?') -f $e.Name, ($e.Pids -join ', '))
            if ([System.Windows.Forms.MessageBox]::Show($msg, 'WinBootTruth', 'YesNo', 'Warning') -ne 'Yes') { return }
            Write-UiLog ("End task: {0} PIDs {1}" -f $e.Name, ($e.Pids -join ', '))
            $results = Stop-WbtProcesses -ProcessIds $e.Pids -Force
            foreach ($r in $results) {
                Write-UiLog ("PID {0}: {1} - {2}" -f $r.Pid, $(if ($r.Ok) { 'OK' } else { 'FAIL' }), $r.Detail)
            }
            # refresh running flags only
            $script:WbtAll = @(Update-WbtRunningStatus -Entries $script:WbtAll)
            Refresh-ListView
        })

    $btnFolder.Add_Click({
            $e = Get-SelectedEntry
            if (-not $e) {
                [System.Windows.Forms.MessageBox]::Show((S 'MsgNoSelection' 'Select a row first.'), 'WinBootTruth', 'OK', 'Information') | Out-Null
                return
            }
            $folder = $e.Folder
            if (-not $folder -or -not (Test-Path -LiteralPath $folder)) {
                if ($e.Type -eq 'StartupFolder' -and (Test-Path -LiteralPath $e.Location)) {
                    $folder = $e.Location
                }
            }
            if ($folder -and (Test-Path -LiteralPath $folder)) {
                Start-Process explorer.exe -ArgumentList "`"$folder`""
            } elseif ($e.ImagePath -and (Test-Path -LiteralPath $e.ImagePath)) {
                Start-Process explorer.exe -ArgumentList "/select,`"$($e.ImagePath)`""
            } else {
                [System.Windows.Forms.MessageBox]::Show((S 'MsgFolderMissing' 'Folder not found.'), 'WinBootTruth', 'OK', 'Information') | Out-Null
            }
        })

    $btnHow.Add_Click({
            $e = Get-SelectedEntry
            if (-not $e) {
                [System.Windows.Forms.MessageBox]::Show((S 'MsgNoSelection' 'Select a row first.'), 'WinBootTruth', 'OK', 'Information') | Out-Null
                return
            }
            $text = Get-WbtTeachText -Entry $e -Strings $script:WbtS
            $teach = New-Object System.Windows.Forms.Form
            $teach.Text = (S 'TeachTitle' 'How to disable')
            $teach.StartPosition = 'CenterParent'
            $teach.ClientSize = New-Object System.Drawing.Size(560, 420)
            $teach.BackColor = $bg
            $teach.ForeColor = $fg
            $teach.Font = $form.Font
            $tb = New-Object System.Windows.Forms.TextBox
            $tb.Multiline = $true
            $tb.ReadOnly = $true
            $tb.ScrollBars = 'Vertical'
            $tb.Dock = 'Fill'
            $tb.BackColor = [System.Drawing.Color]::FromArgb(25, 25, 25)
            $tb.ForeColor = $fg
            $tb.Font = New-Object System.Drawing.Font('Consolas', 9)
            $tb.Text = $text
            $teach.Controls.Add($tb)
            [void]$teach.ShowDialog($form)
        })

    $form.Add_Shown({
            $r = Invoke-PreflightUi
            if ($r.CanRun) {
                Invoke-ScanUi
            }
        })

    [void]$form.ShowDialog()
}
