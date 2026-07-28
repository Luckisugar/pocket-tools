function Show-YtToFileMainForm {
    param(
        [Parameter(Mandatory)][string]$Root,
        [Parameter(Mandatory)]$Paths,
        [string]$Version = '0.1.0',
        [hashtable]$Strings = @{},
        [string]$UiLanguage = 'en-US'
    )

    $script:YtfS = $Strings
    $script:YtfUiLanguage = $UiLanguage

    function S([string]$Key, [string]$Fallback) {
        if ($script:YtfS -and $script:YtfS.ContainsKey($Key) -and $script:YtfS[$Key]) {
            return [string]$script:YtfS[$Key]
        }
        # Fallbacks may use real PowerShell `n - expand just in case
        if (Get-Command Expand-YtToFileUiString -ErrorAction SilentlyContinue) {
            return (Expand-YtToFileUiString -Text $Fallback)
        }
        return $Fallback
    }

    $bg       = [System.Drawing.Color]::FromArgb(30, 30, 34)
    $panelBg  = [System.Drawing.Color]::FromArgb(40, 40, 46)
    $fg       = [System.Drawing.Color]::FromArgb(230, 230, 235)
    $muted    = [System.Drawing.Color]::FromArgb(160, 160, 170)
    $accent   = [System.Drawing.Color]::FromArgb(70, 130, 220)
    $danger   = [System.Drawing.Color]::FromArgb(200, 70, 70)
    $okColor  = [System.Drawing.Color]::FromArgb(70, 160, 90)
    $warnColor= [System.Drawing.Color]::FromArgb(200, 150, 50)
    $inputBg  = [System.Drawing.Color]::FromArgb(50, 50, 56)

    $leftX = 16
    $leftW = 360
    $gap = 12
    $leftOuter = $leftX + $leftW + 16

    $form = New-Object System.Windows.Forms.Form
    $form.Text = ("{0}  v{1}" -f (S 'AppTitle' 'YTtoFile'), $Version)
    $form.StartPosition = 'CenterScreen'
    $form.BackColor = $bg
    $form.ForeColor = $fg
    $form.Font = New-Object System.Drawing.Font('Segoe UI', 9)
    $form.ClientSize = New-Object System.Drawing.Size(760, 520)
    $form.MinimumSize = New-Object System.Drawing.Size(720, 480)

    $script:YgBusy = $false
    $script:YgCanRun = $false
    $script:YgLogCollapsed = $false
    $script:YgExpandedClient = $null
    $script:YgExpandedMin = $null
    $script:leftW = $leftW

    function Short-PathText([string]$text) {
        if ([string]::IsNullOrEmpty($text)) { return $text }
        $t = $text
        if ($Root) {
            $t = $t.Replace($Root, '.')
            $t = $t.Replace(($Root -replace '\\', '/'), '.')
        }
        return $t
    }

    function Write-UiLog([string]$msg) {
        if ([string]::IsNullOrEmpty($msg)) { return }
        $msg = Short-PathText $msg
        $ts = Get-Date -Format 'HH:mm:ss'
        $line = "[$ts] $msg"
        if (-not $txtLog) { return }
        try {
            if ($txtLog.IsDisposed) { return }
            if ($txtLog.InvokeRequired) {
                $txtLog.BeginInvoke([Action[string]]{
                    param($m)
                    if (-not $txtLog.IsDisposed) {
                        $txtLog.AppendText($m + [Environment]::NewLine)
                    }
                }, $line) | Out-Null
            } else {
                $txtLog.AppendText($line + [Environment]::NewLine)
            }
        } catch {}
    }

    function Write-DownloadLog([string]$msg) {
        if ([string]::IsNullOrEmpty($msg)) { return }
        $m = "$msg".Trim()
        if ($m -match '^\s*\[download\]\s+\d+(\.\d+)?%') {
            if ($m -notmatch '100(\.0)?%') { return }
        }
        if ($m -match 'Deleting original file') { return }
        if ($m -match 'pass -k to keep') { return }
        if ($m -match 'Not remuxing media file') { return }
        Write-UiLog $m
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

    function Set-Busy([bool]$on) {
        $script:YgBusy = $on
        $btnDownload.Enabled = (-not $on) -and $script:YgCanRun
        $btnBrowse.Enabled = -not $on
        $btnOpenOut.Enabled = -not $on
        $btnTools.Enabled = -not $on
        $btnCollapse.Enabled = -not $on
        $btnExpandDock.Enabled = -not $on
        $txtUrl.Enabled = -not $on
        $cmbFormat.Enabled = -not $on
        $cmbQuality.Enabled = -not $on
        $txtOut.Enabled = -not $on
        $form.Cursor = if ($on) {
            [System.Windows.Forms.Cursors]::WaitCursor
        } else {
            [System.Windows.Forms.Cursors]::Default
        }
    }

    function Write-PreflightLogShort($r) {
        $fails = @($r.Checks | Where-Object { $_.Status -eq 'Fail' })
        $warns = @($r.Checks | Where-Object { $_.Status -eq 'Warn' })
        if ($r.CanRun -and $warns.Count -eq 0) {
            Write-UiLog ((S 'LogPreflightOk' 'Preflight OK - Ready ({0} checks)') -f $r.Checks.Count)
            return
        }
        if ($r.CanRun) {
            Write-UiLog ((S 'LogPreflightWarn' 'Preflight OK - Ready with {0} warning(s)') -f $warns.Count)
        } else {
            Write-UiLog ((S 'LogPreflightFail' 'Preflight blocked - {0} fail(s)') -f $fails.Count)
        }
        foreach ($c in ($fails + $warns)) {
            Write-UiLog ("  [{0}] {1}: {2}" -f $c.Status, $c.Name, (Short-PathText $c.Detail))
        }
    }

    function Invoke-StartupChecks {
        param([switch]$OfferInstall)

        $r = Invoke-YtToFilePreflight -Paths $Paths
        Write-PreflightLogShort $r
        $script:YgCanRun = [bool]$r.CanRun
        $btnDownload.Enabled = $script:YgCanRun -and (-not $script:YgBusy)

        if ($r.CanRun) {
            $denoWarn = @($r.Checks | Where-Object { $_.Name -like 'Deno*' -and $_.Status -eq 'Warn' })
            if ($denoWarn.Count -gt 0) {
                Set-Status (S 'StatusReadyDenoMissing' 'Ready, but Deno missing (some formats may be incomplete).') 'warn'
                if ($OfferInstall) {
                    $ans = [System.Windows.Forms.MessageBox]::Show(
                        (S 'MsgInstallDenoBody' 'Install Deno into vendor\ ?'),
                        (S 'MsgInstallDenoTitle' 'Install Deno'),
                        'YesNo',
                        'Question'
                    )
                    if ($ans -eq 'Yes') {
                        Invoke-InstallDenoUi
                        return (Invoke-StartupChecks)
                    }
                }
            } else {
                Set-Status (S 'StatusReady' 'Ready. Paste a URL and hit Download.') 'ok'
            }
            return $r
        }

        Set-Status (S 'StatusMissingEngine' 'Missing download engine (yt-dlp / ffmpeg).') 'err'
        if ($OfferInstall) {
            $ans = [System.Windows.Forms.MessageBox]::Show(
                (S 'MsgSetupRequired' 'Install yt-dlp + ffmpeg (+ Deno) once?'),
                (S 'MsgSetupTitle' 'Setup required'),
                'YesNo',
                'Question'
            )
            if ($ans -eq 'Yes') { Invoke-InstallDepsUi }
            else {
                Write-UiLog (S 'LogSetupSkipped' 'Setup skipped. Use Tools later.')
                Set-Status (S 'StatusNotReady' 'Not ready - use Tools to install deps.') 'warn'
            }
        }
        return $r
    }

    function Invoke-InstallDepsUi {
        try {
            Set-Busy $true
            Set-Status (S 'StatusInstallingDeps' 'Installing deps into vendor\ ...') 'info'
            Write-UiLog (S 'LogInstallingDeps' 'Installing deps...')
            Install-YtToFileDeps -Paths $Paths -OnLog { param($m) Write-UiLog $m }
            [void](Invoke-StartupChecks)
            if ($script:YgCanRun) {
                [System.Windows.Forms.MessageBox]::Show(
                    (S 'MsgSetupDone' 'Setup done.'),
                    (S 'MsgDoneTitle' 'YTtoFile'),
                    'OK', 'Information') | Out-Null
            }
        } catch {
            $err = $_.Exception.Message
            Write-UiLog "ERROR: $err"
            Set-Status $err 'err'
            try { $err | Set-Content -LiteralPath $Paths.LastError -Encoding UTF8 } catch {}
            [System.Windows.Forms.MessageBox]::Show($err, (S 'MsgSetupFailed' 'Setup failed'), 'OK', 'Error') | Out-Null
        } finally {
            Set-Busy $false
            $btnDownload.Enabled = $script:YgCanRun
        }
    }

    function Invoke-InstallDenoUi {
        try {
            Set-Busy $true
            Set-Status (S 'StatusInstallingDeno' 'Installing Deno...') 'info'
            Write-UiLog (S 'LogInstallingDeno' 'Installing Deno...')
            Install-YtToFileDeno -Paths $Paths -OnLog { param($m) Write-UiLog $m }
            [void](Invoke-StartupChecks)
        } catch {
            $err = $_.Exception.Message
            Write-UiLog "ERROR: $err"
            Set-Status $err 'err'
            try { $err | Set-Content -LiteralPath $Paths.LastError -Encoding UTF8 } catch {}
            [System.Windows.Forms.MessageBox]::Show($err, (S 'MsgDenoFailed' 'Deno install failed'), 'OK', 'Error') | Out-Null
        } finally {
            Set-Busy $false
            $btnDownload.Enabled = $script:YgCanRun
        }
    }

    function Invoke-UpdateYtDlpUi {
        try {
            Set-Busy $true
            Set-Status (S 'StatusUpdatingYtdlp' 'Updating yt-dlp...') 'info'
            Write-UiLog (S 'LogUpdatingYtdlp' 'Updating yt-dlp...')
            [void](Update-YtDlp -Paths $Paths -OnLog { param($m) Write-UiLog $m })
            [void](Invoke-StartupChecks)
        } catch {
            Write-UiLog "ERROR: $($_.Exception.Message)"
            Set-Status $_.Exception.Message 'err'
        } finally {
            Set-Busy $false
            $btnDownload.Enabled = $script:YgCanRun
        }
    }

    # ========== LEFT ==========
    $lblTitle = New-Object System.Windows.Forms.Label
    $lblTitle.Text = ("{0}  v{1}" -f (S 'AppTitle' 'YTtoFile'), $Version)
    $lblTitle.Font = New-Object System.Drawing.Font('Segoe UI Semibold', 15)
    $lblTitle.Location = New-Object System.Drawing.Point($leftX, 12)
    $lblTitle.AutoSize = $true
    $form.Controls.Add($lblTitle)

    $lblSub = New-Object System.Windows.Forms.Label
    $lblSub.Text = (S 'AppSubtitle' 'YouTube / Shorts / Music  ->  MP3 or MP4')
    $lblSub.ForeColor = $muted
    $lblSub.Location = New-Object System.Drawing.Point(($leftX + 2), 40)
    $lblSub.AutoSize = $true
    $form.Controls.Add($lblSub)

    $pnlStatus = New-Object System.Windows.Forms.Panel
    $pnlStatus.Location = New-Object System.Drawing.Point($leftX, 68)
    $pnlStatus.Size = New-Object System.Drawing.Size(728, 40)
    $pnlStatus.BackColor = $panelBg
    $pnlStatus.Anchor = 'Top,Left,Right'
    $form.Controls.Add($pnlStatus)

    $lblStatus = New-Object System.Windows.Forms.Label
    $lblStatus.Location = New-Object System.Drawing.Point(10, 10)
    $lblStatus.Size = New-Object System.Drawing.Size(700, 22)
    $lblStatus.Anchor = 'Top,Left,Right'
    $lblStatus.Text = (S 'StatusStarting' 'Starting...')
    $pnlStatus.Controls.Add($lblStatus)

    $grp = New-Object System.Windows.Forms.GroupBox
    $grp.Text = (S 'SectionDownload' 'Download')
    $grp.ForeColor = $fg
    $grp.Location = New-Object System.Drawing.Point($leftX, 120)
    $grp.Size = New-Object System.Drawing.Size($leftW, 250)
    $grp.Anchor = 'Top,Left'
    $form.Controls.Add($grp)

    $lblUrl = New-Object System.Windows.Forms.Label
    $lblUrl.Text = (S 'LabelUrl' 'URL')
    $lblUrl.Location = New-Object System.Drawing.Point(12, 22)
    $lblUrl.AutoSize = $true
    $grp.Controls.Add($lblUrl)

    $txtUrl = New-Object System.Windows.Forms.TextBox
    $txtUrl.Location = New-Object System.Drawing.Point(12, 42)
    $txtUrl.Size = New-Object System.Drawing.Size(($leftW - 28), 24)
    $txtUrl.BackColor = $inputBg
    $txtUrl.ForeColor = $fg
    $txtUrl.BorderStyle = 'FixedSingle'
    $grp.Controls.Add($txtUrl)

    $lblFmt = New-Object System.Windows.Forms.Label
    $lblFmt.Text = (S 'LabelFormat' 'Format')
    $lblFmt.Location = New-Object System.Drawing.Point(12, 78)
    $lblFmt.AutoSize = $true
    $grp.Controls.Add($lblFmt)

    $cmbFormat = New-Object System.Windows.Forms.ComboBox
    $cmbFormat.DropDownStyle = 'DropDownList'
    $cmbFormat.Location = New-Object System.Drawing.Point(12, 98)
    $cmbFormat.Size = New-Object System.Drawing.Size(100, 24)
    $cmbFormat.BackColor = $inputBg
    $cmbFormat.ForeColor = $fg
    [void]$cmbFormat.Items.Add('mp3')
    [void]$cmbFormat.Items.Add('mp4')
    $cmbFormat.SelectedIndex = 0
    $grp.Controls.Add($cmbFormat)

    $lblQ = New-Object System.Windows.Forms.Label
    $lblQ.Text = (S 'LabelQuality' 'Quality')
    $lblQ.Location = New-Object System.Drawing.Point(128, 78)
    $lblQ.AutoSize = $true
    $grp.Controls.Add($lblQ)

    $cmbQuality = New-Object System.Windows.Forms.ComboBox
    $cmbQuality.DropDownStyle = 'DropDownList'
    $cmbQuality.Location = New-Object System.Drawing.Point(128, 98)
    $cmbQuality.Size = New-Object System.Drawing.Size(140, 24)
    $cmbQuality.BackColor = $inputBg
    $cmbQuality.ForeColor = $fg
    $grp.Controls.Add($cmbQuality)

    function Refresh-QualityItems {
        $cmbQuality.Items.Clear()
        if ($cmbFormat.SelectedItem -eq 'mp3') {
            [void]$cmbQuality.Items.Add('audio-high')
            [void]$cmbQuality.Items.Add('audio-medium')
            $cmbQuality.SelectedIndex = 0
        } else {
            [void]$cmbQuality.Items.Add('best')
            [void]$cmbQuality.Items.Add('1080')
            [void]$cmbQuality.Items.Add('720')
            [void]$cmbQuality.Items.Add('480')
            $cmbQuality.SelectedIndex = 0
        }
    }
    $cmbFormat.Add_SelectedIndexChanged({ Refresh-QualityItems })
    Refresh-QualityItems

    $lblOut = New-Object System.Windows.Forms.Label
    $lblOut.Text = (S 'LabelSaveTo' 'Save to')
    $lblOut.Location = New-Object System.Drawing.Point(12, 136)
    $lblOut.AutoSize = $true
    $grp.Controls.Add($lblOut)

    $txtOut = New-Object System.Windows.Forms.TextBox
    $txtOut.Location = New-Object System.Drawing.Point(12, 156)
    $txtOut.Size = New-Object System.Drawing.Size(($leftW - 120), 24)
    $txtOut.BackColor = $inputBg
    $txtOut.ForeColor = $fg
    $txtOut.BorderStyle = 'FixedSingle'
    $txtOut.Text = $Paths.Output
    $grp.Controls.Add($txtOut)

    $btnBrowse = New-Object System.Windows.Forms.Button
    $btnBrowse.Text = (S 'BtnBrowse' 'Browse...')
    $btnBrowse.Location = New-Object System.Drawing.Point(($leftW - 100), 154)
    $btnBrowse.Size = New-Object System.Drawing.Size(84, 28)
    $btnBrowse.FlatStyle = 'Flat'
    $btnBrowse.BackColor = $panelBg
    $btnBrowse.ForeColor = $fg
    $grp.Controls.Add($btnBrowse)
    $btnBrowse.Add_Click({
        $fb = New-Object System.Windows.Forms.FolderBrowserDialog
        $fb.Description = (S 'BrowseFolderTitle' 'Choose output folder')
        $fb.SelectedPath = $txtOut.Text
        if ($fb.ShowDialog() -eq 'OK') { $txtOut.Text = $fb.SelectedPath }
    })

    $btnOpenOut = New-Object System.Windows.Forms.Button
    $btnOpenOut.Text = (S 'BtnOpenFolder' 'Open folder')
    $btnOpenOut.Location = New-Object System.Drawing.Point(12, 200)
    $btnOpenOut.Size = New-Object System.Drawing.Size(100, 32)
    $btnOpenOut.FlatStyle = 'Flat'
    $btnOpenOut.BackColor = $panelBg
    $btnOpenOut.ForeColor = $fg
    $grp.Controls.Add($btnOpenOut)

    $btnDownload = New-Object System.Windows.Forms.Button
    $btnDownload.Text = (S 'BtnDownload' 'Download')
    $btnDownload.Location = New-Object System.Drawing.Point(120, 200)
    $btnDownload.Size = New-Object System.Drawing.Size(($leftW - 136), 32)
    $btnDownload.FlatStyle = 'Flat'
    $btnDownload.BackColor = $accent
    $btnDownload.ForeColor = [System.Drawing.Color]::White
    $btnDownload.Font = New-Object System.Drawing.Font('Segoe UI Semibold', 10)
    $btnDownload.Enabled = $false
    $grp.Controls.Add($btnDownload)

    $btnTools = New-Object System.Windows.Forms.Button
    $btnTools.Text = (S 'BtnTools' 'Tools')
    $btnTools.Location = New-Object System.Drawing.Point($leftX, 384)
    $btnTools.Size = New-Object System.Drawing.Size(100, 28)
    $btnTools.FlatStyle = 'Flat'
    $btnTools.BackColor = $panelBg
    $btnTools.ForeColor = $muted
    $btnTools.Font = New-Object System.Drawing.Font('Segoe UI', 8)
    $form.Controls.Add($btnTools)

    $lblCredit = New-Object System.Windows.Forms.Label
    $lblCredit.Text = ((S 'CreditLine' 'v{0}  |  Luckisugar') -f $Version)
    $lblCredit.ForeColor = $muted
    $lblCredit.Font = New-Object System.Drawing.Font('Segoe UI', 8)
    $lblCredit.AutoSize = $true
    $lblCredit.Location = New-Object System.Drawing.Point(($leftX + 110), 390)
    $form.Controls.Add($lblCredit)

    $menuTools = New-Object System.Windows.Forms.ContextMenuStrip
    $miUpdate = $menuTools.Items.Add((S 'MenuUpdateYtdlp' 'Update yt-dlp'))
    $miDeno = $menuTools.Items.Add((S 'MenuInstallDeno' 'Install Deno (JS runtime)'))
    $miRepair = $menuTools.Items.Add((S 'MenuRepairDeps' 'Install / repair all deps'))
    $miRecheck = $menuTools.Items.Add((S 'MenuRecheck' 'Re-check readiness'))
    $miLang = $menuTools.Items.Add((S 'MenuChangeLanguage' 'Change language...'))
    $btnTools.Add_Click({ $menuTools.Show($btnTools, 0, $btnTools.Height) })
    $miUpdate.Add_Click({ if (-not $script:YgBusy) { Invoke-UpdateYtDlpUi } })
    $miDeno.Add_Click({
        if ($script:YgBusy) { return }
        if ([System.Windows.Forms.MessageBox]::Show(
                (S 'MsgInstallDenoShort' 'Install portable Deno into vendor\deno.exe ?'),
                (S 'MsgInstallDenoTitle' 'Install Deno'), 'YesNo', 'Question') -eq 'Yes') {
            Invoke-InstallDenoUi
        }
    })
    $miRepair.Add_Click({
        if ($script:YgBusy) { return }
        if ([System.Windows.Forms.MessageBox]::Show(
                (S 'MsgRepairDeps' 'Re-download yt-dlp + ffmpeg + Deno into vendor\ ?'),
                (S 'MsgRepairTitle' 'Install / repair deps'), 'YesNo', 'Question') -eq 'Yes') {
            Invoke-InstallDepsUi
        }
    })
    $miRecheck.Add_Click({
        if ($script:YgBusy) { return }
        try { Set-Busy $true; [void](Invoke-StartupChecks) }
        finally { Set-Busy $false; $btnDownload.Enabled = $script:YgCanRun }
    })
    $miLang.Add_Click({
        if ($script:YgBusy) { return }
        $tag = Show-YtToFileLanguagePicker -Root $Root
        [System.Windows.Forms.MessageBox]::Show(
            (S 'MsgLangRestart' 'Language saved. Close and reopen YTtoFile to apply.'),
            (S 'MsgDoneTitle' 'YTtoFile'),
            'OK',
            'Information'
        ) | Out-Null
        # tag saved by picker; user must restart for full UI swap
        [void]$tag
    })

    $btnExpandDock = New-Object System.Windows.Forms.Button
    $btnExpandDock.Text = (S 'BtnShowLog' '>>  Show Log')
    $btnExpandDock.Location = New-Object System.Drawing.Point($leftX, 430)
    $btnExpandDock.Size = New-Object System.Drawing.Size($leftW, 30)
    $btnExpandDock.FlatStyle = 'Flat'
    $btnExpandDock.BackColor = $accent
    $btnExpandDock.ForeColor = [System.Drawing.Color]::White
    $btnExpandDock.Font = New-Object System.Drawing.Font('Segoe UI Semibold', 9)
    $btnExpandDock.Visible = $false
    $form.Controls.Add($btnExpandDock)

    # ========== RIGHT: Log dock ==========
    $grpLog = New-Object System.Windows.Forms.GroupBox
    $grpLog.Text = (S 'SectionLog' 'Log')
    $grpLog.ForeColor = $fg
    $grpLog.Location = New-Object System.Drawing.Point(($leftX + $leftW + $gap), 120)
    $grpLog.Size = New-Object System.Drawing.Size(356, 360)
    $grpLog.Anchor = 'None'
    $form.Controls.Add($grpLog)

    $txtLog = New-Object System.Windows.Forms.TextBox
    $txtLog.Multiline = $true
    $txtLog.ScrollBars = 'Vertical'
    $txtLog.ReadOnly = $true
    $txtLog.Location = New-Object System.Drawing.Point(10, 22)
    $txtLog.Size = New-Object System.Drawing.Size(334, 292)
    $txtLog.BackColor = [System.Drawing.Color]::FromArgb(22, 22, 26)
    $txtLog.ForeColor = $fg
    $txtLog.Font = New-Object System.Drawing.Font('Consolas', 8.5)
    $txtLog.BorderStyle = 'FixedSingle'
    $txtLog.WordWrap = $true
    $txtLog.Anchor = 'Top,Bottom,Left,Right'
    $grpLog.Controls.Add($txtLog)

    $btnClear = New-Object System.Windows.Forms.Button
    $btnClear.Text = (S 'BtnClear' 'Clear')
    $btnClear.Location = New-Object System.Drawing.Point(10, 322)
    $btnClear.Size = New-Object System.Drawing.Size(72, 28)
    $btnClear.FlatStyle = 'Flat'
    $btnClear.BackColor = $panelBg
    $btnClear.ForeColor = $fg
    $btnClear.Anchor = 'Bottom,Left'
    $grpLog.Controls.Add($btnClear)
    $btnClear.Add_Click({ $txtLog.Clear(); Write-UiLog (S 'LogCleared' 'Log cleared.') })

    $btnCollapse = New-Object System.Windows.Forms.Button
    $btnCollapse.Text = (S 'BtnCollapse' 'Collapse')
    $btnCollapse.Location = New-Object System.Drawing.Point(90, 322)
    $btnCollapse.Size = New-Object System.Drawing.Size(80, 28)
    $btnCollapse.FlatStyle = 'Flat'
    $btnCollapse.BackColor = $panelBg
    $btnCollapse.ForeColor = $fg
    $btnCollapse.Anchor = 'Bottom,Left'
    $grpLog.Controls.Add($btnCollapse)

    function Update-LayoutGeometry {
        $margin = 16
        $cw = [Math]::Max(320, $form.ClientSize.Width)
        $ch = [Math]::Max(400, $form.ClientSize.Height)

        if ($script:YgLogCollapsed) {
            $lw = [Math]::Max(300, $cw - 32)
            $script:leftW = $lw
            $grp.Left = $leftX
            $grp.Width = $lw
            $txtUrl.Width = $lw - 28
            $txtOut.Width = $lw - 120
            $btnBrowse.Left = $lw - 100
            $btnDownload.Width = $lw - 136
            $pnlStatus.Left = $leftX
            $pnlStatus.Width = $lw
            $lblStatus.Width = [Math]::Max(80, $lw - 20)
            $btnExpandDock.Visible = $true
            $btnExpandDock.Left = $leftX
            $btnExpandDock.Top = $grp.Bottom + 12
            $btnExpandDock.Width = $lw
            $btnTools.Top = $btnExpandDock.Bottom + 12
            $lblCredit.Top = $btnTools.Top + 6
            $lblCredit.Left = $leftX + 110
            return
        }

        $lw = [Math]::Max(300, [Math]::Min(400, [int]($cw * 0.42)))
        $termLeft = $leftX + $lw + $gap
        if ($termLeft + 180 -gt $cw - $margin) {
            $lw = [Math]::Max(280, $cw - $margin - $gap - 180 - $leftX)
            $termLeft = $leftX + $lw + $gap
        }
        $script:leftW = $lw

        $grp.Left = $leftX
        $grp.Width = $lw
        $txtUrl.Width = $lw - 28
        $txtOut.Width = $lw - 120
        $btnBrowse.Left = $lw - 100
        $btnDownload.Width = $lw - 136

        $pnlStatus.Left = $leftX
        $pnlStatus.Width = [Math]::Max(200, $cw - 32)
        $lblStatus.Width = [Math]::Max(100, $pnlStatus.Width - 20)

        $grpLog.Left = $termLeft
        $grpLog.Top = 120
        $grpLog.Width = [Math]::Max(160, $cw - $termLeft - 16)
        $grpLog.Height = [Math]::Max(200, $ch - $grpLog.Top - 28)

        $btnRowY = [Math]::Max(40, $grpLog.ClientSize.Height - 38)
        $txtLog.Width = [Math]::Max(100, $grpLog.ClientSize.Width - 20)
        $txtLog.Height = [Math]::Max(60, $btnRowY - 28)
        $btnClear.Top = $btnRowY
        $btnCollapse.Top = $btnRowY

        $btnTools.Top = $grp.Bottom + 14
        $lblCredit.Top = $btnTools.Top + 6
        $lblCredit.Left = $leftX + 110
        $btnExpandDock.Visible = $false
    }

    function Set-LogCollapsed([bool]$Collapse) {
        $form.SuspendLayout()
        try {
            if ($Collapse) {
                if (-not $script:YgLogCollapsed) {
                    $script:YgExpandedClient = $form.ClientSize
                    $script:YgExpandedMin = $form.MinimumSize
                }
                $grpLog.Visible = $false
                $btnExpandDock.Visible = $true
                $form.MinimumSize = New-Object System.Drawing.Size(($leftOuter + 8), 460)
                $form.ClientSize = New-Object System.Drawing.Size($leftOuter, 500)
                $script:YgLogCollapsed = $true
                Update-LayoutGeometry
            } else {
                $grpLog.Visible = $true
                $btnExpandDock.Visible = $false
                if ($script:YgExpandedClient -and $script:YgExpandedClient.Width -gt 500) {
                    $form.MinimumSize = if ($script:YgExpandedMin -and $script:YgExpandedMin.Width -gt 0) {
                        $script:YgExpandedMin
                    } else {
                        New-Object System.Drawing.Size(720, 480)
                    }
                    $form.ClientSize = $script:YgExpandedClient
                } else {
                    $form.MinimumSize = New-Object System.Drawing.Size(720, 480)
                    $form.ClientSize = New-Object System.Drawing.Size(760, 520)
                }
                $script:YgLogCollapsed = $false
                Update-LayoutGeometry
            }
        } finally {
            $form.ResumeLayout($true)
        }
    }

    $form.Add_Resize({ Update-LayoutGeometry })

    $btnCollapse.Add_Click({
        Set-LogCollapsed $true
        Write-UiLog (S 'LogCollapsed' 'Log collapsed.')
    })
    $btnExpandDock.Add_Click({
        Set-LogCollapsed $false
        Write-UiLog (S 'LogExpanded' 'Log expanded.')
    })

    $btnOpenOut.Add_Click({
        $dir = $txtOut.Text.Trim()
        if (-not (Test-Path -LiteralPath $dir)) {
            New-Item -ItemType Directory -Path $dir -Force | Out-Null
        }
        Start-Process explorer.exe -ArgumentList "`"$dir`""
    })

    $btnDownload.Add_Click({
        if ($script:YgBusy) { return }
        if (-not $script:YgCanRun) {
            [System.Windows.Forms.MessageBox]::Show(
                (S 'MsgNotReady' 'Not ready. Use Tools -> Install / repair deps.'),
                (S 'MsgDoneTitle' 'YTtoFile'), 'OK', 'Warning') | Out-Null
            return
        }
        $url = $txtUrl.Text.Trim()
        if (-not $url) {
            [System.Windows.Forms.MessageBox]::Show(
                (S 'MsgPasteUrl' 'Paste a URL first.'),
                (S 'MsgDoneTitle' 'YTtoFile'), 'OK', 'Warning') | Out-Null
            return
        }
        $fmt = [string]$cmbFormat.SelectedItem
        $q = [string]$cmbQuality.SelectedItem
        $outDir = $txtOut.Text.Trim()
        if (-not $outDir) { $outDir = $Paths.Output }

        $preview = ((S 'MsgConfirmDownload' 'Download as .{0}`nQuality: {1}`nTo: {2}`n`n{3}') -f $fmt, $q, $outDir, $url)
        if ([System.Windows.Forms.MessageBox]::Show(
                $preview,
                (S 'MsgConfirmTitle' 'Confirm download'),
                'OKCancel', 'Question') -ne 'OK') {
            return
        }

        # Log stays collapsed unless user already opened it - NO auto-expand

        try {
            Set-Busy $true
            Set-Status ((S 'StatusDownloading' 'Downloading ({0})...') -f $fmt) 'info'
            Write-UiLog ((S 'LogDownloadStart' 'Download: .{0} / {1}') -f $fmt, $q)
            $result = Invoke-YtToFileDownload -Paths $Paths -Url $url -Format $fmt -Quality $q -OutputDir $outDir `
                -OnLog { param($m) Write-DownloadLog $m }
            $fileMsg = if ($result.Files -and $result.Files.Count) {
                ($result.Files | ForEach-Object { Short-PathText $_ }) -join "`n"
            } else { Short-PathText $outDir }
            Set-Status (S 'StatusDownloadDone' 'Download finished.') 'ok'
            Write-UiLog (S 'LogDone' 'Done.')
            [System.Windows.Forms.MessageBox]::Show(
                ((S 'MsgDoneBody' 'Done.`n`n{0}') -f $fileMsg),
                (S 'MsgDoneTitle' 'YTtoFile'),
                'OK', 'Information') | Out-Null
        } catch {
            $err = $_.Exception.Message
            Write-UiLog "ERROR: $(Short-PathText $err)"
            Set-Status (S 'StatusDownloadFail' 'Download failed - see Log') 'err'
            # Still no auto-expand - user opens Log if they want detail
            try { $err | Set-Content -LiteralPath $Paths.LastError -Encoding UTF8 } catch {}
            [System.Windows.Forms.MessageBox]::Show($err, (S 'MsgDownloadFailed' 'Download failed'), 'OK', 'Error') | Out-Null
        } finally {
            Set-Busy $false
            $btnDownload.Enabled = $script:YgCanRun
        }
    })

    $form.Add_Shown({
        try {
            Set-LogCollapsed $true
            Write-UiLog ((S 'LogStarted' 'YTtoFile v{0}') -f $Version)
            [void](Invoke-StartupChecks -OfferInstall)
        } catch {
            Write-UiLog ((S 'LogStartupError' 'Startup error: {0}') -f $_.Exception.Message)
            Set-Status $_.Exception.Message 'err'
        }
    })

    [void]$form.ShowDialog()
}
