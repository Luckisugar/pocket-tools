function Show-WeqMainForm {
    param(
        [Parameter(Mandatory)][string]$Root,
        [Parameter(Mandatory)]$Paths,
        [string]$Version = '0.1.0',
        [hashtable]$Strings = @{},
        [string]$UiLanguage = 'en-US'
    )

    $script:WeqS = $Strings
    $script:WeqLogCollapsed = $true
    $script:WeqExpandedClient = $null
    $script:WeqIsAdmin = Test-WeqIsAdmin
    $script:WeqBusy = $false
    $script:WeqSuppress = $true
    $script:WeqState = Read-WeqState -Paths $Paths
    $script:WeqHooked = $false
    $script:WeqApoFound = $false
    $script:WeqBandBars = @()
    $script:WeqBandValueLabels = @()

    function S([string]$Key, [string]$Fallback) {
        if ($script:WeqS -and $script:WeqS.ContainsKey($Key) -and $script:WeqS[$Key]) {
            return [string]$script:WeqS[$Key]
        }
        return $Fallback
    }

    $bg       = [System.Drawing.Color]::FromArgb(28, 28, 28)
    $panelBg  = [System.Drawing.Color]::FromArgb(37, 37, 38)
    $headerBg = [System.Drawing.Color]::FromArgb(45, 45, 48)
    $fg       = [System.Drawing.Color]::FromArgb(241, 241, 241)
    $muted    = [System.Drawing.Color]::FromArgb(160, 160, 160)
    $accent   = [System.Drawing.Color]::FromArgb(0, 120, 212)
    $danger   = [System.Drawing.Color]::FromArgb(232, 17, 35)
    $warnColor= [System.Drawing.Color]::FromArgb(255, 185, 0)
    $inputBg  = [System.Drawing.Color]::FromArgb(50, 50, 52)

    $logDockW = 320
    $formW = 980
    $formH = 620

    $form = New-Object System.Windows.Forms.Form
    $form.Text = ("{0}  v{1}" -f (S 'AppTitle' 'WinEQ'), $Version)
    $form.StartPosition = 'CenterScreen'
    $form.BackColor = $bg
    $form.ForeColor = $fg
    $form.Font = New-Object System.Drawing.Font('Segoe UI', 9)
    $form.ClientSize = New-Object System.Drawing.Size($formW, $formH)
    $form.MinimumSize = New-Object System.Drawing.Size(860, 540)

    function New-ToolBtn([string]$text, [int]$w) {
        $b = New-Object System.Windows.Forms.Button
        $b.Text = $text
        $b.Width = $w
        $b.Height = 30
        $b.FlatStyle = 'Flat'
        $b.FlatAppearance.BorderColor = [System.Drawing.Color]::FromArgb(70, 70, 70)
        $b.BackColor = $inputBg
        $b.ForeColor = $fg
        $b.Margin = New-Object System.Windows.Forms.Padding(0, 0, 6, 0)
        $b.Cursor = [System.Windows.Forms.Cursors]::Hand
        return $b
    }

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

    $btnApply = New-ToolBtn (S 'BtnApply' 'Apply') 90
    $btnApply.BackColor = $accent
    $btnBypass = New-ToolBtn (S 'BtnBypass' 'Bypass') 90
    $btnReset = New-ToolBtn (S 'BtnReset' 'Reset') 80
    $btnInstall = New-ToolBtn (S 'BtnInstall' 'Install engine...') 130
    $btnDevices = New-ToolBtn (S 'BtnDevices' 'Device Selector') 130
    $btnUnhook = New-ToolBtn (S 'BtnUnhook' 'Remove hook') 110
    $btnLog = New-ToolBtn (S 'BtnShowLog' 'Show Log') 100
    $btnElevate = New-ToolBtn (S 'BtnElevate' 'Run as Administrator') 170
    if ($script:WeqIsAdmin) { $btnElevate.Enabled = $false; $btnElevate.Text = 'Admin' }

    foreach ($b in @($btnApply, $btnBypass, $btnReset, $btnInstall, $btnDevices, $btnUnhook, $btnLog, $btnElevate)) {
        $flowTool.Controls.Add($b)
    }

    $pnlOpts = New-Object System.Windows.Forms.Panel
    $pnlOpts.Height = 78
    $pnlOpts.BackColor = $panelBg

    $lblDevice = New-Object System.Windows.Forms.Label
    $lblDevice.Text = (S 'LblDevice' 'Device:')
    $lblDevice.AutoSize = $true
    $lblDevice.Location = New-Object System.Drawing.Point(12, 12)
    $lblDevice.ForeColor = $muted
    $pnlOpts.Controls.Add($lblDevice)

    $cmbDevice = New-Object System.Windows.Forms.ComboBox
    $cmbDevice.DropDownStyle = 'DropDownList'
    $cmbDevice.Location = New-Object System.Drawing.Point(70, 8)
    $cmbDevice.Width = 260
    $cmbDevice.BackColor = $inputBg
    $cmbDevice.ForeColor = $fg
    $cmbDevice.FlatStyle = 'Flat'
    $pnlOpts.Controls.Add($cmbDevice)

    $lblPreset = New-Object System.Windows.Forms.Label
    $lblPreset.Text = (S 'LblPreset' 'Preset:')
    $lblPreset.AutoSize = $true
    $lblPreset.Location = New-Object System.Drawing.Point(344, 12)
    $lblPreset.ForeColor = $muted
    $pnlOpts.Controls.Add($lblPreset)

    $cmbPreset = New-Object System.Windows.Forms.ComboBox
    $cmbPreset.DropDownStyle = 'DropDownList'
    $cmbPreset.Location = New-Object System.Drawing.Point(400, 8)
    $cmbPreset.Width = 180
    $cmbPreset.BackColor = $inputBg
    $cmbPreset.ForeColor = $fg
    $cmbPreset.FlatStyle = 'Flat'
    $pnlOpts.Controls.Add($cmbPreset)

    $btnSavePreset = New-ToolBtn (S 'BtnSavePreset' 'Save preset') 110
    $btnSavePreset.Location = New-Object System.Drawing.Point(588, 7)
    $pnlOpts.Controls.Add($btnSavePreset)

    $btnDelPreset = New-ToolBtn (S 'BtnDeletePreset' 'Delete') 80
    $btnDelPreset.Location = New-Object System.Drawing.Point(704, 7)
    $pnlOpts.Controls.Add($btnDelPreset)

    $chkEnable = New-Object System.Windows.Forms.CheckBox
    $chkEnable.Text = (S 'ChkEnable' 'EQ on')
    $chkEnable.AutoSize = $true
    $chkEnable.Location = New-Object System.Drawing.Point(12, 46)
    $chkEnable.ForeColor = $fg
    $chkEnable.Checked = [bool]$script:WeqState.Enabled
    $pnlOpts.Controls.Add($chkEnable)

    $chkLive = New-Object System.Windows.Forms.CheckBox
    $chkLive.Text = (S 'ChkLive' 'Live apply')
    $chkLive.AutoSize = $true
    $chkLive.Location = New-Object System.Drawing.Point(100, 46)
    $chkLive.ForeColor = $fg
    $chkLive.Checked = [bool]$script:WeqState.Live
    $pnlOpts.Controls.Add($chkLive)

    $chkAuto = New-Object System.Windows.Forms.CheckBox
    $chkAuto.Text = (S 'ChkAutoPreamp' 'Auto headroom')
    $chkAuto.AutoSize = $true
    $chkAuto.Location = New-Object System.Drawing.Point(210, 46)
    $chkAuto.ForeColor = $fg
    $chkAuto.Checked = [bool]$script:WeqState.AutoPreamp
    $pnlOpts.Controls.Add($chkAuto)

    $lblPreamp = New-Object System.Windows.Forms.Label
    $lblPreamp.Text = (S 'LblPreamp' 'Preamp')
    $lblPreamp.AutoSize = $true
    $lblPreamp.Location = New-Object System.Drawing.Point(360, 47)
    $lblPreamp.ForeColor = $muted
    $pnlOpts.Controls.Add($lblPreamp)

    $tbPreamp = New-Object System.Windows.Forms.TrackBar
    $tbPreamp.Minimum = -20
    $tbPreamp.Maximum = 6
    $tbPreamp.TickFrequency = 2
    $tbPreamp.AutoSize = $false
    $tbPreamp.Size = New-Object System.Drawing.Size(200, 28)
    $tbPreamp.Location = New-Object System.Drawing.Point(414, 42)
    $tbPreamp.BackColor = $panelBg
    $preInt = [int][math]::Round([double]$script:WeqState.Preamp)
    if ($preInt -lt -20) { $preInt = -20 }
    if ($preInt -gt 6) { $preInt = 6 }
    $tbPreamp.Value = $preInt
    $pnlOpts.Controls.Add($tbPreamp)

    $lblPreampVal = New-Object System.Windows.Forms.Label
    $lblPreampVal.AutoSize = $true
    $lblPreampVal.Location = New-Object System.Drawing.Point(618, 47)
    $lblPreampVal.ForeColor = $fg
    $lblPreampVal.Text = ('{0} dB' -f $tbPreamp.Value)
    $pnlOpts.Controls.Add($lblPreampVal)

    $pnlMain = New-Object System.Windows.Forms.Panel
    $pnlMain.BackColor = $bg
    $pnlMain.Padding = New-Object System.Windows.Forms.Padding(8)

    $pnlEq = New-Object System.Windows.Forms.Panel
    $pnlEq.Dock = 'Fill'
    $pnlEq.BackColor = $bg
    $pnlMain.Controls.Add($pnlEq)

    $table = New-Object System.Windows.Forms.TableLayoutPanel
    $table.Dock = 'Fill'
    $table.ColumnCount = 10
    $table.RowCount = 3
    $table.BackColor = $bg
    $table.RowStyles.Add((New-Object System.Windows.Forms.RowStyle([System.Windows.Forms.SizeType]::Absolute, 28))) | Out-Null
    $table.RowStyles.Add((New-Object System.Windows.Forms.RowStyle([System.Windows.Forms.SizeType]::Percent, 100))) | Out-Null
    $table.RowStyles.Add((New-Object System.Windows.Forms.RowStyle([System.Windows.Forms.SizeType]::Absolute, 28))) | Out-Null
    for ($c = 0; $c -lt 10; $c++) {
        $table.ColumnStyles.Add((New-Object System.Windows.Forms.ColumnStyle([System.Windows.Forms.SizeType]::Percent, 10))) | Out-Null
    }
    $pnlEq.Controls.Add($table)

    $hzList = @(Get-WeqBandHz)
    $labList = @(Get-WeqBandLabels)
    $script:WeqBandBars = New-Object System.Collections.Generic.List[object]
    $script:WeqBandValueLabels = New-Object System.Collections.Generic.List[object]

    for ($i = 0; $i -lt 10; $i++) {
        $hz = $hzList[$i]
        $key = [string]$hz
        $g0 = 0
        if ($script:WeqState.Gains.ContainsKey($key)) { $g0 = [int][math]::Round([double]$script:WeqState.Gains[$key]) }
        if ($g0 -lt -12) { $g0 = -12 }
        if ($g0 -gt 12) { $g0 = 12 }

        $lv = New-Object System.Windows.Forms.Label
        $lv.Text = ('{0}' -f $g0)
        $lv.TextAlign = 'MiddleCenter'
        $lv.Dock = 'Fill'
        $lv.ForeColor = $fg
        $table.Controls.Add($lv, $i, 0)

        $tb = New-Object System.Windows.Forms.TrackBar
        $tb.Orientation = 'Vertical'
        $tb.Dock = 'Fill'
        $tb.Minimum = -12
        $tb.Maximum = 12
        $tb.TickFrequency = 3
        $tb.TickStyle = 'Both'
        $tb.BackColor = $bg
        $tb.Value = $g0
        $tb.Tag = $key
        $table.Controls.Add($tb, $i, 1)

        $lf = New-Object System.Windows.Forms.Label
        $lf.Text = $labList[$i]
        $lf.TextAlign = 'MiddleCenter'
        $lf.Dock = 'Fill'
        $lf.ForeColor = $muted
        $table.Controls.Add($lf, $i, 2)

        [void]$script:WeqBandBars.Add($tb)
        [void]$script:WeqBandValueLabels.Add($lv)
    }

    $pnlVol = New-Object System.Windows.Forms.Panel
    $pnlVol.Dock = 'Bottom'
    $pnlVol.Height = 48
    $pnlVol.BackColor = $panelBg
    $pnlMain.Controls.Add($pnlVol)

    $lblVol = New-Object System.Windows.Forms.Label
    $lblVol.Text = (S 'LblVolume' 'Volume')
    $lblVol.AutoSize = $true
    $lblVol.Location = New-Object System.Drawing.Point(12, 16)
    $lblVol.ForeColor = $muted
    $pnlVol.Controls.Add($lblVol)

    $tbVol = New-Object System.Windows.Forms.TrackBar
    $tbVol.Minimum = 0
    $tbVol.Maximum = 100
    $tbVol.TickFrequency = 10
    $tbVol.AutoSize = $false
    $tbVol.Size = New-Object System.Drawing.Size(520, 32)
    $tbVol.Location = New-Object System.Drawing.Point(70, 8)
    $tbVol.BackColor = $panelBg
    $volNow = Get-WeqMasterVolume
    if ($null -eq $volNow) { $tbVol.Enabled = $false; $tbVol.Value = 0 } else { $tbVol.Value = [int]$volNow }
    $pnlVol.Controls.Add($tbVol)

    $lblVolVal = New-Object System.Windows.Forms.Label
    $lblVolVal.AutoSize = $true
    $lblVolVal.Location = New-Object System.Drawing.Point(600, 16)
    $lblVolVal.ForeColor = $fg
    $lblVolVal.Text = $(if ($null -eq $volNow) { '-' } else { '{0}%' -f $tbVol.Value })
    $pnlVol.Controls.Add($lblVolVal)

    $chkMute = New-Object System.Windows.Forms.CheckBox
    $chkMute.Text = (S 'ChkMute' 'Mute')
    $chkMute.AutoSize = $true
    $chkMute.Location = New-Object System.Drawing.Point(660, 14)
    $chkMute.ForeColor = $fg
    $muteNow = Get-WeqMute
    if ($null -eq $muteNow) { $chkMute.Enabled = $false } else { $chkMute.Checked = [bool]$muteNow }
    $pnlVol.Controls.Add($chkMute)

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

    $pnlMain.Dock = 'Fill'
    $form.Controls.Add($pnlMain)
    $pnlLogDock.Dock = 'Right'
    $form.Controls.Add($pnlLogDock)
    $pnlStatus.Dock = 'Top'
    $form.Controls.Add($pnlStatus)
    $pnlOpts.Dock = 'Top'
    $form.Controls.Add($pnlOpts)
    $pnlTool.Dock = 'Top'
    $form.Controls.Add($pnlTool)

    $timer = New-Object System.Windows.Forms.Timer
    $timer.Interval = 280
    $timer.Enabled = $false

    function Write-UiLog([string]$msg) {
        if ([string]::IsNullOrEmpty($msg)) { return }
        $ts = Get-Date -Format 'HH:mm:ss'
        $line = "[$ts] $msg"
        try {
            if ($txtLog -and -not $txtLog.IsDisposed) {
                $txtLog.AppendText($line + [Environment]::NewLine)
            }
        } catch {}
        try { Add-Content -LiteralPath $Paths.LogFile -Value $line -Encoding UTF8 -ErrorAction SilentlyContinue } catch {}
    }

    function Set-Status([string]$text, [string]$level = 'info') {
        $lblStatus.Text = $text
        switch ($level) {
            'ok'   { $pnlStatus.BackColor = $panelBg; $lblStatus.ForeColor = [System.Drawing.Color]::FromArgb(140, 220, 140) }
            'warn' { $pnlStatus.BackColor = [System.Drawing.Color]::FromArgb(48, 44, 28); $lblStatus.ForeColor = $warnColor }
            'err'  { $pnlStatus.BackColor = [System.Drawing.Color]::FromArgb(48, 32, 32); $lblStatus.ForeColor = $danger }
            default { $pnlStatus.BackColor = $panelBg; $lblStatus.ForeColor = $fg }
        }
    }

    function Get-UiGains {
        $g = @{}
        foreach ($tb in $script:WeqBandBars) {
            $g[[string]$tb.Tag] = [int]$tb.Value
        }
        return $g
    }

    function Set-UiGains($Gains) {
        $script:WeqSuppress = $true
        try {
            for ($i = 0; $i -lt $script:WeqBandBars.Count; $i++) {
                $tb = $script:WeqBandBars[$i]
                $key = [string]$tb.Tag
                $v = 0
                if ($Gains.ContainsKey($key)) { $v = [int][math]::Round([double]$Gains[$key]) }
                if ($v -lt -12) { $v = -12 }
                if ($v -gt 12) { $v = 12 }
                $tb.Value = $v
                $script:WeqBandValueLabels[$i].Text = [string]$v
            }
        } finally {
            $script:WeqSuppress = $false
        }
    }

    function Sync-AutoPreamp {
        if (-not $chkAuto.Checked) { return }
        $g = Get-UiGains
        $auto = [int][math]::Round((Get-WeqAutoPreamp -Gains $g))
        if ($auto -lt -20) { $auto = -20 }
        if ($auto -gt 6) { $auto = 6 }
        if ($tbPreamp.Value -ne $auto) {
            $script:WeqSuppress = $true
            try { $tbPreamp.Value = $auto } finally { $script:WeqSuppress = $false }
        }
        $lblPreampVal.Text = ('{0} dB' -f $tbPreamp.Value)
        $tbPreamp.Enabled = $false
    }

    function Fill-Devices {
        $cmbDevice.Items.Clear()
        [void]$cmbDevice.Items.Add((S 'DeviceAll' 'All playback devices'))
        $devs = @(Get-WeqPlaybackDevices)
        $pick = 0
        $i = 1
        foreach ($d in $devs) {
            [void]$cmbDevice.Items.Add($d.Name)
            if ($script:WeqState.Device -and $script:WeqState.Device -eq $d.Name) { $pick = $i }
            $i++
        }
        if ($script:WeqState.Device -eq 'All' -or -not $script:WeqState.Device) { $pick = 0 }
        $cmbDevice.SelectedIndex = $pick
    }

    function Fill-Presets {
        $want = $script:WeqState.Preset
        $cmbPreset.Items.Clear()
        [void]$cmbPreset.Items.Add((S 'PresetCustom' 'Custom'))
        $idx = 0
        $n = 1
        foreach ($p in (Get-WeqAllPresets -Paths $Paths)) {
            [void]$cmbPreset.Items.Add($p.Name)
            if ($want -and $p.Name -eq $want) { $idx = $n }
            $n++
        }
        if (-not $want -or $want -eq 'Custom') { $idx = 0 }
        $cmbPreset.SelectedIndex = $idx
    }

    function Get-SelectedDeviceName {
        if ($cmbDevice.SelectedIndex -le 0) { return 'All' }
        return [string]$cmbDevice.SelectedItem
    }

    function Capture-State {
        $st = $script:WeqState
        $st.Enabled = $chkEnable.Checked
        $st.Live = $chkLive.Checked
        $st.AutoPreamp = $chkAuto.Checked
        $st.Preamp = [int]$tbPreamp.Value
        $st.Device = Get-SelectedDeviceName
        $st.Preset = [string]$cmbPreset.SelectedItem
        $st.Gains = Get-UiGains
        $st.Mute = $chkMute.Checked
        $script:WeqState = $st
        return $st
    }

    function Update-StatusFromEngine {
        if (-not $script:WeqApoFound) {
            Set-Status (S 'StatusNeedEngine' 'Need Equalizer APO') 'warn'
            return
        }
        if (-not $script:WeqHooked) {
            Set-Status (S 'StatusNeedHook' 'Engine found - Apply once (admin)') 'warn'
            return
        }
        if (-not $chkEnable.Checked) {
            Set-Status (S 'StatusBypassed' 'EQ bypassed') 'info'
            return
        }
        Set-Status (S 'StatusLive' 'EQ live on system audio') 'ok'
    }

    function Ensure-Consent {
        if (Test-WeqHasConsent -Paths $Paths) { return $true }
        $msg = S 'ConfirmFirstApply' 'Apply EQ to all apps via Equalizer APO?'
        $dr = [System.Windows.Forms.MessageBox]::Show($msg, 'WinEQ', 'YesNo', 'Question')
        if ($dr -ne 'Yes') { return $false }
        Set-WeqConsent -Paths $Paths
        Write-UiLog 'User consented to system EQ hook / apply'
        return $true
    }

    function Invoke-ApplyEq {
        param([bool]$ForceHook = $false)
        $st = Capture-State
        Save-WeqState -Paths $Paths -State $st
        Sync-AutoPreamp
        $st = Capture-State

        $apo = Find-WeqEqualizerApo
        $script:WeqApoFound = [bool]$apo.Found
        if (-not $apo.Found) {
            Write-UiLog (S 'MsgNeedEngine' 'Need Equalizer APO')
            Write-UiLog (S 'HintEngine' 'Install Equalizer APO')
            Set-Status (S 'StatusNeedEngine' 'Need Equalizer APO') 'warn'
            [System.Windows.Forms.MessageBox]::Show((S 'MsgNeedEngine' 'Need Equalizer APO'), 'WinEQ', 'OK', 'Warning') | Out-Null
            return $false
        }
        if (-not (Ensure-Consent)) {
            Write-UiLog 'Apply cancelled (no consent)'
            return $false
        }
        $hooked = Test-WeqHooked -Paths $Paths -Apo $apo
        $script:WeqHooked = $hooked
        if (-not $hooked -or $ForceHook) {
            Write-UiLog 'Installing APO hook...'
            $res = Install-WeqHook -Paths $Paths -Apo $apo
            Write-UiLog $res.Detail
            if (-not $res.Ok) {
                Set-Status (S 'MsgHookFailed' 'Hook failed') 'err'
                [System.Windows.Forms.MessageBox]::Show((S 'MsgHookFailed' 'Hook failed') + [Environment]::NewLine + $res.Detail, 'WinEQ', 'OK', 'Warning') | Out-Null
                return $false
            }
            $script:WeqHooked = $true
        }
        $text = ConvertTo-WeqEqText -Gains $st.Gains -Preamp $st.Preamp -Enabled $st.Enabled -Device $st.Device -Preset $st.Preset
        $path = Write-WeqLiveConfig -Paths $Paths -Text $text
        Write-UiLog ("Wrote EQ: $path  enabled=$($st.Enabled) preset=$($st.Preset) preamp=$($st.Preamp) dB device=$($st.Device)")
        Update-StatusFromEngine
        return $true
    }

    function Schedule-Live {
        if ($script:WeqSuppress) { return }
        if (-not $chkLive.Checked) { return }
        if (-not $script:WeqApoFound) { return }
        if (-not $script:WeqHooked) { return }
        $timer.Stop()
        $timer.Start()
    }

    function Invoke-PreflightUi {
        Write-UiLog 'Preflight...'
        $r = Invoke-WeqPreflight -Paths $Paths
        $script:WeqIsAdmin = $r.IsAdmin
        $script:WeqApoFound = [bool]$r.Apo.Found
        $script:WeqHooked = [bool]$r.Hooked
        $fails = @($r.Checks | Where-Object { $_.Status -eq 'Fail' })
        $warns = @($r.Checks | Where-Object { $_.Status -eq 'Warn' })
        foreach ($c in $r.Checks) {
            Write-UiLog ("Preflight [{0}] {1}: {2}" -f $c.Status, $c.Name, $c.Detail)
        }
        if ($r.CanRun -and $warns.Count -eq 0) {
            Write-UiLog ((S 'LogPreflightOk' 'Preflight OK - Ready ({0} checks)') -f $r.Checks.Count)
        } elseif ($r.CanRun) {
            Write-UiLog ((S 'LogPreflightWarn' 'Preflight OK - Ready with {0} warning(s)') -f $warns.Count)
        } else {
            Write-UiLog ((S 'LogPreflightFail' 'Preflight blocked - {0} fail(s)') -f $fails.Count)
            Set-Status 'Preflight failed' 'err'
            return $r
        }
        if ($script:WeqIsAdmin) {
            $btnElevate.Enabled = $false
            $btnElevate.Text = 'Admin'
        }
        Update-StatusFromEngine
        return $r
    }

    function Toggle-LogDock {
        if ($script:WeqLogCollapsed) {
            $script:WeqLogCollapsed = $false
            $pnlLogDock.Visible = $true
            $pnlLogDock.Width = $logDockW
            $btnLog.Text = (S 'BtnHideLog' 'Hide Log')
            if ($script:WeqExpandedClient) {
                $form.ClientSize = $script:WeqExpandedClient
            } else {
                $form.ClientSize = New-Object System.Drawing.Size(($form.ClientSize.Width + $logDockW), $form.ClientSize.Height)
            }
        } else {
            $script:WeqLogCollapsed = $true
            $script:WeqExpandedClient = $form.ClientSize
            $pnlLogDock.Visible = $false
            $pnlLogDock.Width = 0
            $btnLog.Text = (S 'BtnShowLog' 'Show Log')
            $nw = [Math]::Max($form.MinimumSize.Width - 16, $form.ClientSize.Width - $logDockW)
            $form.ClientSize = New-Object System.Drawing.Size($nw, $form.ClientSize.Height)
        }
    }

    $timer.Add_Tick({
            $timer.Stop()
            if ($script:WeqSuppress) { return }
            Invoke-ApplyEq | Out-Null
        })

    foreach ($tb in $script:WeqBandBars) {
        $tb.Add_ValueChanged({
                param($sender, $e)
                if ($script:WeqSuppress) { return }
                $key = [string]$sender.Tag
                for ($n = 0; $n -lt $script:WeqBandBars.Count; $n++) {
                    if ([string]$script:WeqBandBars[$n].Tag -eq $key) {
                        $script:WeqBandValueLabels[$n].Text = [string]$sender.Value
                        break
                    }
                }
                if ($cmbPreset.SelectedIndex -ne 0) {
                    $script:WeqSuppress = $true
                    try { $cmbPreset.SelectedIndex = 0 } finally { $script:WeqSuppress = $false }
                }
                Sync-AutoPreamp
                Schedule-Live
            })
    }

    $tbPreamp.Add_ValueChanged({
            $lblPreampVal.Text = ('{0} dB' -f $tbPreamp.Value)
            if ($script:WeqSuppress) { return }
            Schedule-Live
        })

    $chkAuto.Add_CheckedChanged({
            $tbPreamp.Enabled = -not $chkAuto.Checked
            if ($chkAuto.Checked) { Sync-AutoPreamp }
            if (-not $script:WeqSuppress) { Schedule-Live }
        })
    $tbPreamp.Enabled = -not $chkAuto.Checked
    if ($chkAuto.Checked) { Sync-AutoPreamp }

    $chkEnable.Add_CheckedChanged({
            if ($script:WeqSuppress) { return }
            if ($chkEnable.Checked) {
                Invoke-ApplyEq | Out-Null
            } else {
                Invoke-ApplyEq | Out-Null
            }
        })

    $cmbDevice.Add_SelectedIndexChanged({
            if ($script:WeqSuppress) { return }
            Schedule-Live
        })

    $cmbPreset.Add_SelectedIndexChanged({
            if ($script:WeqSuppress) { return }
            $name = [string]$cmbPreset.SelectedItem
            if (-not $name -or $name -eq (S 'PresetCustom' 'Custom')) { return }
            $hit = Get-WeqAllPresets -Paths $Paths | Where-Object { $_.Name -eq $name } | Select-Object -First 1
            if ($hit) {
                Set-UiGains $hit.Gains
                Sync-AutoPreamp
                Write-UiLog ("Preset: $name")
                Schedule-Live
            }
        })

    $btnSavePreset.Add_Click({
            $dlg = New-Object System.Windows.Forms.Form
            $dlg.Text = (S 'PromptPresetTitle' 'Save preset')
            $dlg.FormBorderStyle = 'FixedDialog'
            $dlg.StartPosition = 'CenterParent'
            $dlg.ClientSize = New-Object System.Drawing.Size(360, 120)
            $dlg.BackColor = $bg
            $dlg.ForeColor = $fg
            $dlg.MaximizeBox = $false
            $dlg.MinimizeBox = $false
            $dlg.Font = $form.Font
            $l = New-Object System.Windows.Forms.Label
            $l.Text = (S 'PromptPresetName' 'Preset name:')
            $l.Location = New-Object System.Drawing.Point(16, 16)
            $l.AutoSize = $true
            $dlg.Controls.Add($l)
            $t = New-Object System.Windows.Forms.TextBox
            $t.Location = New-Object System.Drawing.Point(16, 40)
            $t.Width = 328
            $t.BackColor = $inputBg
            $t.ForeColor = $fg
            $dlg.Controls.Add($t)
            $ok = New-ToolBtn (S 'BtnSavePreset' 'Save preset') 110
            $ok.Location = New-Object System.Drawing.Point(140, 76)
            $cancel = New-ToolBtn 'Cancel' 90
            $cancel.Location = New-Object System.Drawing.Point(254, 76)
            $cancel.DialogResult = [System.Windows.Forms.DialogResult]::Cancel
            $dlg.Controls.Add($ok)
            $dlg.Controls.Add($cancel)
            $dlg.AcceptButton = $ok
            $dlg.CancelButton = $cancel
            $ok.Add_Click({
                    if (-not $t.Text.Trim()) { return }
                    $dlg.Tag = $t.Text.Trim()
                    $dlg.DialogResult = [System.Windows.Forms.DialogResult]::OK
                    $dlg.Close()
                })
            if ($dlg.ShowDialog($form) -ne 'OK') { return }
            $name = [string]$dlg.Tag
            if (-not $name) { return }
            try {
                $path = Save-WeqUserPreset -Paths $Paths -Name $name -Gains (Get-UiGains)
                $script:WeqState.Preset = $name
                Write-UiLog "Saved preset: $path"
                $script:WeqSuppress = $true
                try { Fill-Presets } finally { $script:WeqSuppress = $false }
            } catch {
                Write-UiLog ("Save preset failed: $($_.Exception.Message)")
                [System.Windows.Forms.MessageBox]::Show($_.Exception.Message, 'WinEQ', 'OK', 'Error') | Out-Null
            }
        })

    $btnDelPreset.Add_Click({
            $name = [string]$cmbPreset.SelectedItem
            $builtin = Get-WeqBuiltinPresets | Where-Object { $_.Name -eq $name }
            if ($builtin -or -not $name -or $name -eq (S 'PresetCustom' 'Custom')) {
                [System.Windows.Forms.MessageBox]::Show('Pick a saved user preset to delete.', 'WinEQ', 'OK', 'Information') | Out-Null
                return
            }
            $msg = ((S 'ConfirmDelete' 'Delete user preset "{0}"?') -f $name)
            if ([System.Windows.Forms.MessageBox]::Show($msg, 'WinEQ', 'YesNo', 'Question') -ne 'Yes') { return }
            if (Remove-WeqUserPreset -Paths $Paths -Name $name) {
                Write-UiLog "Deleted preset: $name"
                $script:WeqState.Preset = 'Custom'
                $script:WeqSuppress = $true
                try { Fill-Presets } finally { $script:WeqSuppress = $false }
            }
        })

    $tbVol.Add_Scroll({
            $lblVolVal.Text = ('{0}%' -f $tbVol.Value)
            Set-WeqMasterVolume -Percent ([int]$tbVol.Value) | Out-Null
        })
    $chkMute.Add_CheckedChanged({
            if ($script:WeqSuppress) { return }
            Set-WeqMute -Mute $chkMute.Checked | Out-Null
            Write-UiLog ("Mute=" + $chkMute.Checked)
        })

    $btnApply.Add_Click({ Invoke-ApplyEq -ForceHook $true | Out-Null })
    $btnBypass.Add_Click({
            $script:WeqSuppress = $true
            try { $chkEnable.Checked = $false } finally { $script:WeqSuppress = $false }
            Invoke-ApplyEq | Out-Null
            Write-UiLog 'Bypass'
        })
    $btnReset.Add_Click({
            $flat = New-WeqFlatGains
            Set-UiGains $flat
            $script:WeqSuppress = $true
            try {
                $cmbPreset.SelectedIndex = 1
                $chkEnable.Checked = $true
            } finally { $script:WeqSuppress = $false }
            $script:WeqState.Preset = 'Flat'
            Sync-AutoPreamp
            Write-UiLog 'Reset to Flat'
            Schedule-Live
        })
    $btnInstall.Add_Click({
            Write-UiLog 'Downloading Equalizer APO from official SourceForge...'
            Set-Status 'Downloading Equalizer APO...' 'info'
            $form.Refresh()
            $res = Install-WeqApoEngine -Paths $Paths
            Write-UiLog $res.Detail
            if ($res.Ok) {
                Set-Status $res.Detail 'ok'
            } else {
                Set-Status (S 'MsgFailed' 'Failed') 'err'
                $open = [System.Windows.Forms.MessageBox]::Show(
                    $res.Detail + [Environment]::NewLine + [Environment]::NewLine + 'Open the official download page instead?',
                    'WinEQ',
                    'YesNo',
                    'Warning'
                )
                if ($open -eq 'Yes') { Start-WeqApoDownloadPage }
            }
        })
    $btnDevices.Add_Click({
            $res = Start-WeqApoDeviceSelector
            Write-UiLog $res.Detail
            if (-not $res.Ok) {
                [System.Windows.Forms.MessageBox]::Show($res.Detail, 'WinEQ', 'OK', 'Warning') | Out-Null
            }
        })
    $btnUnhook.Add_Click({
            $msg = S 'ConfirmUnhook' 'Remove WinEQ hook?'
            if ([System.Windows.Forms.MessageBox]::Show($msg, 'WinEQ', 'YesNo', 'Question') -ne 'Yes') { return }
            $res = Remove-WeqHook -Paths $Paths
            Write-UiLog $res.Detail
            $script:WeqHooked = $false
            Update-StatusFromEngine
            if (-not $res.Ok) {
                [System.Windows.Forms.MessageBox]::Show($res.Detail, 'WinEQ', 'OK', 'Error') | Out-Null
            }
        })
    $btnLog.Add_Click({ Toggle-LogDock })
    $btnPreflight.Add_Click({ Invoke-PreflightUi | Out-Null })
    $btnClearLog.Add_Click({ $txtLog.Clear() })
    $btnElevate.Add_Click({
            try {
                $psi = New-Object System.Diagnostics.ProcessStartInfo
                $psi.FileName = 'powershell.exe'
                $psi.Arguments = "-NoProfile -ExecutionPolicy Bypass -File `"$Root\WinEQ.ps1`""
                $psi.Verb = 'runas'
                $psi.UseShellExecute = $true
                [System.Diagnostics.Process]::Start($psi) | Out-Null
                $form.Close()
            } catch {
                Write-UiLog ("Elevation cancelled or failed: {0}" -f $_.Exception.Message)
            }
        })

    $form.Add_FormClosing({
            try {
                $st = Capture-State
                Save-WeqState -Paths $Paths -State $st
            } catch {}
            try { $timer.Stop(); $timer.Dispose() } catch {}
        })

    $form.Add_Shown({
            $script:WeqSuppress = $true
            try {
                Fill-Devices
                Fill-Presets
            } finally {
                $script:WeqSuppress = $false
            }
            $r = Invoke-PreflightUi
            Write-UiLog (S 'HintEngine' 'Engine = Equalizer APO')
            if ($chkAuto.Checked) { Sync-AutoPreamp }
        })

    [void]$form.ShowDialog()
}
