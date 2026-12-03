function Write-KeyPopLog {
    param([string]$Message)
    $line = '[{0}] {1}' -f (Get-Date -Format 'HH:mm:ss'), $Message
    if ($script:KeyPopLogBox -and -not $script:KeyPopLogBox.IsDisposed) {
        $script:KeyPopLogBox.AppendText($line + "`r`n")
    }
    try {
        Add-Content -LiteralPath $script:KeyPopPaths.LogFile -Value $line -Encoding UTF8
    } catch { }
}

function Clear-KeyPopLogView {
    if ($script:KeyPopLogBox -and -not $script:KeyPopLogBox.IsDisposed) {
        $script:KeyPopLogBox.Clear()
    }
    try {
        Set-Content -LiteralPath $script:KeyPopPaths.LogFile -Value '' -Encoding UTF8
    } catch { }
}

function Set-KeyPopActivityOpen {
    param([bool]$Open)
    $script:KeyPopLogOpen = $Open
    $script:KeyPopLogBox.Visible = $Open
    $height = if ($Open) { $script:KeyPopOpenH } else { $script:KeyPopCompactH }
    $script:KeyPopForm.ClientSize = New-Object System.Drawing.Size($script:KeyPopForm.ClientSize.Width, $height)
    if ($Open) {
        $script:KeyPopBtnLog.Text = $script:KeyPopStrings.BtnHideLog
    } else {
        $script:KeyPopBtnLog.Text = $script:KeyPopStrings.BtnShowLog
    }
}

function Update-KeyPopBanner {
    param($Result)
    $banner = $script:KeyPopBanner
    $banner.Text = '  ' + $Result.Summary
    if (-not $Result.CanRun) {
        $banner.BackColor = [System.Drawing.Color]::FromArgb(122, 42, 42)
    } else {
        $warns = @($Result.Checks | Where-Object { $_.Level -eq 'Warn' }).Count
        if ($warns -gt 0) {
            $banner.BackColor = [System.Drawing.Color]::FromArgb(122, 96, 28)
        } else {
            $banner.BackColor = [System.Drawing.Color]::FromArgb(32, 110, 72)
        }
    }
    Write-KeyPopLog $Result.Summary
    foreach ($check in $Result.Checks) {
        if ($check.Level -eq 'Pass') { continue }
        Write-KeyPopLog ($script:KeyPopStrings.PfLine -f $check.Level, $check.Name, $check.Detail)
    }
}

function Invoke-KeyPopPreflightUi {
    $result = Invoke-KeyPopPreflight -Strings $script:KeyPopStrings
    $script:KeyPopCanRun = $result.CanRun
    Update-KeyPopBanner -Result $result
    $script:KeyPopListen.Enabled = $result.CanRun
    if (-not $result.CanRun) {
        $script:KeyPopState.Listening = $false
        $script:KeyPopListen.Checked = $false
        $script:KeyPopStatus.Text = $script:KeyPopStrings.StatusBlocked
    }
    return $result
}

function Save-KeyPopUiState {
    Save-KeyPopState -Paths $script:KeyPopPaths -State $script:KeyPopState
}

function Sync-KeyPopStroke {
    $want = [bool]$script:KeyPopState.Listening -and [bool]$script:KeyPopState.SaveKeys -and [bool]$script:KeyPopCanRun
    if ($want) {
        if (-not $script:KeyPopStrokeWriter) {
            $path = Open-KeyPopStrokeLog -Paths $script:KeyPopPaths -Version $script:KeyPopVersion
            Write-KeyPopLog ($script:KeyPopStrings.LogStroke -f $path)
        }
    } elseif ($script:KeyPopStrokeWriter) {
        Close-KeyPopStrokeLog
        Write-KeyPopLog $script:KeyPopStrings.LogStrokeOff
    }
}

function Set-KeyPopBarVisible {
    param([bool]$On)
    $ov = $script:KeyPopOverlay
    if (-not $ov -or $ov.IsDisposed) { return }
    if ($On) {
        if (-not $ov.Visible) { $ov.Show() }
    } elseif ($ov.Visible) {
        $ov.Hide()
    }
}

function Update-KeyPopPosLabels {
    $script:KeyPopLblX.Text = '{0} {1}' -f $script:KeyPopStrings.LblX, $script:KeyPopState.X
    $script:KeyPopLblY.Text = '{0} {1}' -f $script:KeyPopStrings.LblY, $script:KeyPopState.Y
}

function Set-KeyPopSliderValues {
    if ($script:KeyPopSliderLock) { return }
    if (-not $script:KeyPopTrackX) { return }
    $script:KeyPopSliderLock = $true
    try {
        $vx = [System.Windows.Forms.SystemInformation]::VirtualScreen
        $sx = [int]$script:KeyPopState.X - $vx.X
        $sy = [int]$script:KeyPopState.Y - $vx.Y
        if ($sx -lt $script:KeyPopTrackX.Minimum) { $sx = $script:KeyPopTrackX.Minimum }
        if ($sy -lt $script:KeyPopTrackY.Minimum) { $sy = $script:KeyPopTrackY.Minimum }
        if ($sx -gt $script:KeyPopTrackX.Maximum) { $sx = $script:KeyPopTrackX.Maximum }
        if ($sy -gt $script:KeyPopTrackY.Maximum) { $sy = $script:KeyPopTrackY.Maximum }
        $script:KeyPopTrackX.Value = $sx
        $script:KeyPopTrackY.Value = $sy
        Update-KeyPopPosLabels
    } finally {
        $script:KeyPopSliderLock = $false
    }
}

function Move-KeyPopOverlayTo {
    param([int]$X, [int]$Y)
    $script:KeyPopState.X = $X
    $script:KeyPopState.Y = $Y
    $ov = $script:KeyPopOverlay
    if ($ov -and -not $ov.IsDisposed) {
        $ov.Location = New-Object System.Drawing.Point($X, $Y)
    }
    Set-KeyPopSliderValues
}

function Apply-KeyPopSliders {
    if ($script:KeyPopSliderLock) { return }
    $vx = [System.Windows.Forms.SystemInformation]::VirtualScreen
    $script:KeyPopSliderLock = $true
    try {
        $script:KeyPopState.X = $vx.X + [int]$script:KeyPopTrackX.Value
        $script:KeyPopState.Y = $vx.Y + [int]$script:KeyPopTrackY.Value
        $ov = $script:KeyPopOverlay
        if ($ov -and -not $ov.IsDisposed) {
            $ov.Location = New-Object System.Drawing.Point([int]$script:KeyPopState.X, [int]$script:KeyPopState.Y)
        }
        Update-KeyPopPosLabels
    } finally {
        $script:KeyPopSliderLock = $false
    }
}

function Sync-KeyPopStatus {
    if (-not $script:KeyPopCanRun) {
        $script:KeyPopStatus.Text = $script:KeyPopStrings.StatusBlocked
    } elseif ($script:KeyPopState.Listening) {
        $script:KeyPopStatus.Text = $script:KeyPopStrings.StatusOn
    } else {
        $script:KeyPopStatus.Text = $script:KeyPopStrings.StatusOff
    }
}

function Show-KeyPopMainForm {
    param($Root, $Paths, $Version, $Strings, $UiLanguage)
    $script:KeyPopPaths = $Paths
    $script:KeyPopStrings = $Strings
    $script:KeyPopVersion = $Version
    $script:KeyPopCanRun = $true
    $script:KeyPopLogOpen = $false
    $hadState = Test-Path -LiteralPath $Paths.State
    $state = Read-KeyPopState -Paths $Paths
    if (-not $hadState) {
        $area = [System.Windows.Forms.Screen]::FromPoint([System.Windows.Forms.Cursor]::Position).WorkingArea
        $state.X = $area.X + 48
        $state.Y = $area.Y + 48
    }
    $script:KeyPopState = $state

    $bg = [System.Drawing.Color]::FromArgb(32, 32, 36)
    $fg = [System.Drawing.Color]::FromArgb(230, 230, 235)
    $muted = [System.Drawing.Color]::FromArgb(168, 168, 176)
    $btnBg = [System.Drawing.Color]::FromArgb(52, 52, 60)
    $font = New-Object System.Drawing.Font('Segoe UI', 9)
    $fontSmall = New-Object System.Drawing.Font('Segoe UI', 8.25)

    $form = New-Object System.Windows.Forms.Form
    $script:KeyPopForm = $form
    $form.Text = '{0} {1}' -f $Strings.AppTitle, $Version
    $form.StartPosition = 'CenterScreen'
    $form.FormBorderStyle = 'FixedSingle'
    $form.MaximizeBox = $false
    $form.BackColor = $bg
    $form.ForeColor = $fg
    $form.Font = $font
    $form.ClientSize = New-Object System.Drawing.Size(460, 420)

    $y = 12
    $banner = New-Object System.Windows.Forms.Label
    $banner.Location = New-Object System.Drawing.Point(12, $y)
    $banner.Size = New-Object System.Drawing.Size(436, 28)
    $banner.TextAlign = 'MiddleLeft'
    $banner.ForeColor = [System.Drawing.Color]::White
    $banner.BackColor = [System.Drawing.Color]::FromArgb(32, 110, 72)
    $banner.Text = '  ' + $Strings.BannerReady
    $form.Controls.Add($banner)
    $script:KeyPopBanner = $banner
    $y += 36

    $hint = New-Object System.Windows.Forms.Label
    $hint.Location = New-Object System.Drawing.Point(12, $y)
    $hint.Size = New-Object System.Drawing.Size(436, 48)
    $hint.ForeColor = $muted
    $hint.Text = $Strings.Hint
    $form.Controls.Add($hint)
    $y += 52

    $status = New-Object System.Windows.Forms.Label
    $status.Location = New-Object System.Drawing.Point(12, $y)
    $status.Size = New-Object System.Drawing.Size(436, 20)
    $status.Text = $Strings.StatusOn
    $form.Controls.Add($status)
    $script:KeyPopStatus = $status
    $y += 26

    function New-Check([string]$Text, [bool]$Checked, [int]$Top) {
        $chk = New-Object System.Windows.Forms.CheckBox
        $chk.Text = $Text
        $chk.Checked = $Checked
        $chk.AutoSize = $false
        $chk.Location = New-Object System.Drawing.Point(12, $Top)
        $chk.Size = New-Object System.Drawing.Size(436, 22)
        $chk.ForeColor = $fg
        $form.Controls.Add($chk)
        return $chk
    }

    $chkListen = New-Check $Strings.ChkListen ([bool]$state.Listening) $y
    $script:KeyPopListen = $chkListen
    $y += 24
    $chkTop = New-Check $Strings.ChkTop ([bool]$state.TopMost) $y
    $y += 24
    $chkClick = New-Check $Strings.ChkClick ([bool]$state.ClickThrough) $y
    $y += 24
    $chkMouse = New-Check $Strings.ChkMouse ([bool]$state.ShowMouse) $y
    $y += 24
    $chkRecent = New-Check $Strings.ChkRecent ([bool]$state.ShowRecent) $y
    $y += 24
    $chkSave = New-Check $Strings.ChkSave ([bool]$state.SaveKeys) $y
    $y += 30

    $lblOp = New-Object System.Windows.Forms.Label
    $lblOp.Location = New-Object System.Drawing.Point(12, ($y + 4))
    $lblOp.Size = New-Object System.Drawing.Size(120, 20)
    $opPct = [int]([Math]::Round([double]$state.Opacity * 100))
    $lblOp.Text = '{0} {1}%' -f $Strings.LblOpacity, $opPct
    $form.Controls.Add($lblOp)

    $track = New-Object System.Windows.Forms.TrackBar
    $track.Minimum = 40
    $track.Maximum = 100
    $track.TickFrequency = 10
    $track.Value = $opPct
    $track.Location = New-Object System.Drawing.Point(132, ($y - 4))
    $track.Size = New-Object System.Drawing.Size(310, 32)
    $form.Controls.Add($track)
    $y += 40

    $lblSize = New-Object System.Windows.Forms.Label
    $lblSize.Location = New-Object System.Drawing.Point(12, $y)
    $lblSize.Size = New-Object System.Drawing.Size(70, 22)
    $lblSize.Text = $Strings.LblSize
    $form.Controls.Add($lblSize)

    $radioS = New-Object System.Windows.Forms.RadioButton
    $radioS.Text = $Strings.SizeS
    $radioS.Location = New-Object System.Drawing.Point(90, $y)
    $radioS.Size = New-Object System.Drawing.Size(50, 22)
    $radioS.ForeColor = $fg
    $radioM = New-Object System.Windows.Forms.RadioButton
    $radioM.Text = $Strings.SizeM
    $radioM.Location = New-Object System.Drawing.Point(150, $y)
    $radioM.Size = New-Object System.Drawing.Size(50, 22)
    $radioM.ForeColor = $fg
    $radioL = New-Object System.Windows.Forms.RadioButton
    $radioL.Text = $Strings.SizeL
    $radioL.Location = New-Object System.Drawing.Point(210, $y)
    $radioL.Size = New-Object System.Drawing.Size(50, 22)
    $radioL.ForeColor = $fg
    $form.Controls.Add($radioS)
    $form.Controls.Add($radioM)
    $form.Controls.Add($radioL)
    if ($state.Scale -eq 'S') { $radioS.Checked = $true }
    elseif ($state.Scale -eq 'L') { $radioL.Checked = $true }
    else { $radioM.Checked = $true }
    $y += 30

    $lblHist = New-Object System.Windows.Forms.Label
    $lblHist.Location = New-Object System.Drawing.Point(12, ($y + 2))
    $lblHist.Size = New-Object System.Drawing.Size(120, 22)
    $lblHist.Text = $Strings.LblHistory
    $form.Controls.Add($lblHist)
    $num = New-Object System.Windows.Forms.NumericUpDown
    $num.Minimum = 0
    $num.Maximum = 20
    $num.Value = [decimal]$state.History
    $num.Location = New-Object System.Drawing.Point(140, $y)
    $num.Size = New-Object System.Drawing.Size(60, 24)
    $num.Enabled = [bool]$state.ShowRecent
    $form.Controls.Add($num)
    $y += 36

    $vx = [System.Windows.Forms.SystemInformation]::VirtualScreen
    $xMax = [Math]::Max(1, $vx.Width - 40)
    $yMax = [Math]::Max(1, $vx.Height - 40)
    $sx = [int]$state.X - $vx.X
    $sy = [int]$state.Y - $vx.Y
    if ($sx -lt 0) { $sx = 0 }
    if ($sy -lt 0) { $sy = 0 }
    if ($sx -gt $xMax) { $sx = $xMax }
    if ($sy -gt $yMax) { $sy = $yMax }

    $lblX = New-Object System.Windows.Forms.Label
    $lblX.Location = New-Object System.Drawing.Point(12, ($y + 4))
    $lblX.Size = New-Object System.Drawing.Size(70, 20)
    $lblX.Text = '{0} {1}' -f $Strings.LblX, $state.X
    $form.Controls.Add($lblX)
    $trackX = New-Object System.Windows.Forms.TrackBar
    $trackX.Minimum = 0
    $trackX.Maximum = $xMax
    $trackX.TickFrequency = [Math]::Max(1, [int]($xMax / 8))
    $trackX.Value = $sx
    $trackX.Location = New-Object System.Drawing.Point(84, ($y - 4))
    $trackX.Size = New-Object System.Drawing.Size(360, 36)
    $form.Controls.Add($trackX)
    $y += 40

    $lblY = New-Object System.Windows.Forms.Label
    $lblY.Location = New-Object System.Drawing.Point(12, ($y + 4))
    $lblY.Size = New-Object System.Drawing.Size(70, 20)
    $lblY.Text = '{0} {1}' -f $Strings.LblY, $state.Y
    $form.Controls.Add($lblY)
    $trackY = New-Object System.Windows.Forms.TrackBar
    $trackY.Minimum = 0
    $trackY.Maximum = $yMax
    $trackY.TickFrequency = [Math]::Max(1, [int]($yMax / 8))
    $trackY.Value = $sy
    $trackY.Location = New-Object System.Drawing.Point(84, ($y - 4))
    $trackY.Size = New-Object System.Drawing.Size(360, 36)
    $form.Controls.Add($trackY)
    $y += 40

    function New-Button([string]$Text, [int]$Left, [int]$Top, [int]$Width) {
        $btn = New-Object System.Windows.Forms.Button
        $btn.Text = $Text
        $btn.Location = New-Object System.Drawing.Point($Left, $Top)
        $btn.Size = New-Object System.Drawing.Size($Width, 28)
        $btn.FlatStyle = 'Flat'
        $btn.BackColor = $btnBg
        $btn.ForeColor = $fg
        $form.Controls.Add($btn)
        return $btn
    }

    $btnReset = New-Button $Strings.BtnReset 12 $y 140
    $btnLang = New-Button $Strings.BtnLanguage 160 $y 110
    $btnLogs = New-Button $Strings.BtnLogs 278 $y 110
    $y += 40

    $obs = New-Object System.Windows.Forms.Label
    $obs.Location = New-Object System.Drawing.Point(12, $y)
    $obs.Size = New-Object System.Drawing.Size(436, 36)
    $obs.ForeColor = $muted
    $obs.Font = $fontSmall
    $obs.Text = $Strings.ObsHint
    $form.Controls.Add($obs)
    $y += 42

    $btnLog = New-Button $Strings.BtnShowLog 12 $y 100
    $btnPf = New-Button $Strings.BtnPreflight 118 $y 130
    $btnClear = New-Button $Strings.BtnClearLog 254 $y 110
    $script:KeyPopBtnLog = $btnLog
    $y += 36

    $log = New-Object System.Windows.Forms.TextBox
    $log.Location = New-Object System.Drawing.Point(12, $y)
    $log.Size = New-Object System.Drawing.Size(436, 140)
    $log.Multiline = $true
    $log.ReadOnly = $true
    $log.ScrollBars = 'Vertical'
    $log.WordWrap = $true
    $log.Visible = $false
    $log.BackColor = [System.Drawing.Color]::FromArgb(18, 18, 22)
    $log.ForeColor = [System.Drawing.Color]::FromArgb(210, 210, 216)
    $log.Font = New-Object System.Drawing.Font('Consolas', 8.5)
    $log.BorderStyle = 'FixedSingle'
    $form.Controls.Add($log)
    $script:KeyPopLogBox = $log

    $script:KeyPopCompactH = $y + 8
    $script:KeyPopOpenH = $y + 8 + 148
    $form.ClientSize = New-Object System.Drawing.Size(460, $script:KeyPopCompactH)

    $script:KeyPopChkTop = $chkTop
    $script:KeyPopChkClick = $chkClick
    $script:KeyPopChkMouse = $chkMouse
    $script:KeyPopChkRecent = $chkRecent
    $script:KeyPopChkSave = $chkSave
    $script:KeyPopTrack = $track
    $script:KeyPopLblOp = $lblOp
    $script:KeyPopTrackX = $trackX
    $script:KeyPopTrackY = $trackY
    $script:KeyPopLblX = $lblX
    $script:KeyPopLblY = $lblY
    $script:KeyPopRadioS = $radioS
    $script:KeyPopRadioL = $radioL
    $script:KeyPopHist = $num
    $script:KeyPopRoot = $Root

    $script:KeyPopOnMoved = {
        if ($script:KeyPopOverlay -and -not $script:KeyPopOverlay.IsDisposed) {
            Move-KeyPopOverlayTo -X $script:KeyPopOverlay.Left -Y $script:KeyPopOverlay.Top
            Save-KeyPopUiState
        }
    }

    $chkListen.Add_CheckedChanged({
        $script:KeyPopState.Listening = [bool]$script:KeyPopListen.Checked
        Sync-KeyPopStatus
        if ($script:KeyPopState.Listening) { Write-KeyPopLog $script:KeyPopStrings.LogListenOn }
        else { Write-KeyPopLog $script:KeyPopStrings.LogListenOff }
        Set-KeyPopBarVisible -On ([bool]$script:KeyPopState.Listening)
        Sync-KeyPopStroke
        Save-KeyPopUiState
    })
    $chkTop.Add_CheckedChanged({
        $script:KeyPopState.TopMost = [bool]$script:KeyPopChkTop.Checked
        $script:KeyPopPaintSig = $null
        Save-KeyPopUiState
    })
    $chkClick.Add_CheckedChanged({
        $script:KeyPopState.ClickThrough = [bool]$script:KeyPopChkClick.Checked
        $script:KeyPopClickThrough = [bool]$script:KeyPopChkClick.Checked
        $script:KeyPopPaintSig = $null
        if ($script:KeyPopChkClick.Checked) { Write-KeyPopLog $script:KeyPopStrings.LogClickOn }
        else { Write-KeyPopLog $script:KeyPopStrings.LogClickOff }
        Save-KeyPopUiState
    })
    $chkMouse.Add_CheckedChanged({
        $script:KeyPopState.ShowMouse = [bool]$script:KeyPopChkMouse.Checked
        $script:KeyPopPaintSig = $null
        Save-KeyPopUiState
    })
    $chkRecent.Add_CheckedChanged({
        $script:KeyPopState.ShowRecent = [bool]$script:KeyPopChkRecent.Checked
        $script:KeyPopHist.Enabled = [bool]$script:KeyPopChkRecent.Checked
        $script:KeyPopPaintSig = $null
        Save-KeyPopUiState
    })
    $chkSave.Add_CheckedChanged({
        $script:KeyPopState.SaveKeys = [bool]$script:KeyPopChkSave.Checked
        Sync-KeyPopStroke
        Save-KeyPopUiState
    })
    $trackX.Add_Scroll({ Apply-KeyPopSliders })
    $trackY.Add_Scroll({ Apply-KeyPopSliders })
    $trackX.Add_MouseUp({ Save-KeyPopUiState })
    $trackY.Add_MouseUp({ Save-KeyPopUiState })
    $track.Add_Scroll({
        $script:KeyPopState.Opacity = [math]::Round($script:KeyPopTrack.Value / 100.0, 2)
        $script:KeyPopLblOp.Text = '{0} {1}%' -f $script:KeyPopStrings.LblOpacity, $script:KeyPopTrack.Value
        $script:KeyPopPaintSig = $null
        Save-KeyPopUiState
    })
    $applyScale = {
        $scale = 'M'
        if ($script:KeyPopRadioS.Checked) { $scale = 'S' }
        elseif ($script:KeyPopRadioL.Checked) { $scale = 'L' }
        if ($script:KeyPopState.Scale -eq $scale) { return }
        $script:KeyPopState.Scale = $scale
        $script:KeyPopPaintSig = $null
        Save-KeyPopUiState
    }
    $radioS.Add_CheckedChanged($applyScale)
    $radioM.Add_CheckedChanged($applyScale)
    $radioL.Add_CheckedChanged($applyScale)
    $num.Add_ValueChanged({
        $script:KeyPopState.History = [int]$script:KeyPopHist.Value
        $script:KeyPopPaintSig = $null
        Save-KeyPopUiState
    })
    $btnReset.Add_Click({
        $area = [System.Windows.Forms.Screen]::FromControl($script:KeyPopForm).WorkingArea
        Move-KeyPopOverlayTo -X ($area.X + 48) -Y ($area.Y + 48)
        Write-KeyPopLog $script:KeyPopStrings.LogReset
        Save-KeyPopUiState
    })
    $btnLogs.Add_Click({
        $dir = Join-Path $script:KeyPopRoot 'logs'
        if (-not (Test-Path -LiteralPath $dir)) {
            New-Item -ItemType Directory -Path $dir | Out-Null
        }
        Start-Process -FilePath explorer.exe -ArgumentList $dir | Out-Null
    })
    $btnLang.Add_Click({
        $picked = Show-KeyPopLanguagePicker -Strings $script:KeyPopStrings
        Set-Content -LiteralPath $script:KeyPopPaths.LangFile -Value $picked -Encoding UTF8
        Write-KeyPopLog ($script:KeyPopStrings.LogLang -f $picked)
        $bat = Join-Path $script:KeyPopRoot 'run.bat'
        $Root = $script:KeyPopRoot
        Start-Process -FilePath $bat -WorkingDirectory $Root | Out-Null
        $script:KeyPopForm.Close()
    })
    $btnLog.Add_Click({
        Set-KeyPopActivityOpen -Open (-not $script:KeyPopLogOpen)
    })
    $btnPf.Add_Click({
        Invoke-KeyPopPreflightUi | Out-Null
    })
    $btnClear.Add_Click({
        Clear-KeyPopLogView
        Write-KeyPopLog $script:KeyPopStrings.LogCleared
    })

    $form.Add_FormClosing({
        try { Save-KeyPopUiState } catch { }
        if ($script:KeyPopTimer) { $script:KeyPopTimer.Stop() }
        Close-KeyPopStrokeLog
        Close-KeyPopOverlay
    })

    Initialize-KeyPopInput
    $idle = $Strings.Idle
    if (-not $state.Listening) { $idle = $Strings.IdlePaused }
    Show-KeyPopOverlay -State $state -IdleText $idle | Out-Null
    if (-not $state.Listening) { Set-KeyPopBarVisible -On $false }

    $timer = New-Object System.Windows.Forms.Timer
    $timer.Interval = 33
    $timer.Add_Tick({
        try {
            $idleText = $script:KeyPopStrings.Idle
            if ($script:KeyPopState.Listening -and $script:KeyPopCanRun) {
                $count = 0
                if ($script:KeyPopState.ShowRecent) { $count = [int]$script:KeyPopState.History }
                $snap = Update-KeyPopInput -ShowMouse ([bool]$script:KeyPopState.ShowMouse) -ShowRecent ([bool]$script:KeyPopState.ShowRecent) -HistoryCount $count
                if ($script:KeyPopState.SaveKeys) { Write-KeyPopStroke -Events $snap.Events }
            } else {
                $snap = [pscustomobject]@{ Held = @(); History = @(); Events = @() }
                $idleText = $script:KeyPopStrings.IdlePaused
            }
            if ($script:KeyPopState.Listening) {
                Update-KeyPopOverlay -Snapshot $snap -State $script:KeyPopState -IdleText $idleText
            }
        } catch {
            if (-not $script:KeyPopTickLogged) {
                $script:KeyPopTickLogged = $true
                Write-KeyPopLog ("Tick failed: " + $_.Exception.Message)
            }
        }
    })
    $script:KeyPopTimer = $timer
    $timer.Start()

    Write-KeyPopLog ($Strings.LogStarted -f $Version)
    Invoke-KeyPopPreflightUi | Out-Null
    Sync-KeyPopStatus
    Sync-KeyPopStroke
    [void]$form.ShowDialog()
    $timer.Stop()
    $timer.Dispose()
}
