function Show-WinKBLangMainForm {
    param(
        [string]$Root,
        [hashtable]$Strings,
        [string]$Version = '0.3.0',
        [string]$UiLanguage = 'en-US'
    )

    Add-Type -AssemblyName System.Windows.Forms
    Add-Type -AssemblyName System.Drawing
    [System.Windows.Forms.Application]::EnableVisualStyles()

    $script:WklRoot = $Root
    $script:WklS = $Strings
    $script:WklVersion = $Version
    $script:WklUiLanguage = $UiLanguage
    $script:WklLastPlan = $null
    $script:WklLoadedPreset = '(None)'
    $script:WklFormDirty = $false
    $script:WklTermCollapsed = $false
    $script:WklSuppressDirty = $false
    function S([string]$Key, [string]$Fallback) {
        if ($script:WklS -and $script:WklS.ContainsKey($Key) -and $script:WklS[$Key]) { return [string]$script:WklS[$Key] }
        return $Fallback
    }

    # --- colors ---
    $bg       = [System.Drawing.Color]::FromArgb(30, 30, 34)
    $panelBg  = [System.Drawing.Color]::FromArgb(40, 40, 46)
    $fg       = [System.Drawing.Color]::FromArgb(230, 230, 235)
    $muted    = [System.Drawing.Color]::FromArgb(160, 160, 170)
    $accent   = [System.Drawing.Color]::FromArgb(70, 130, 220)
    $danger   = [System.Drawing.Color]::FromArgb(200, 70, 70)
    $okColor  = [System.Drawing.Color]::FromArgb(70, 160, 90)
    $warnColor= [System.Drawing.Color]::FromArgb(200, 150, 50)

    $form = New-Object System.Windows.Forms.Form
    $form.Text = $Strings.AppTitle
    $form.Size = New-Object System.Drawing.Size(760, 700)
    $form.StartPosition = 'CenterScreen'
    $form.BackColor = $bg
    $form.ForeColor = $fg
    $form.Font = New-Object System.Drawing.Font('Segoe UI', 9)
    $form.MinimumSize = New-Object System.Drawing.Size(700, 640)

    # Title
    $lblTitle = New-Object System.Windows.Forms.Label
    $lblTitle.Text = "$($Strings.AppTitle)  v$Version"
    $lblTitle.Font = New-Object System.Drawing.Font('Segoe UI Semibold', 16)
    $lblTitle.Location = New-Object System.Drawing.Point(16, 12)
    $lblTitle.AutoSize = $true
    $form.Controls.Add($lblTitle)

    $lblSub = New-Object System.Windows.Forms.Label
    $lblSub.Text = $Strings.AppSubtitle
    $lblSub.ForeColor = $muted
    $lblSub.Location = New-Object System.Drawing.Point(18, 42)
    $lblSub.AutoSize = $true
    $form.Controls.Add($lblSub)

    $lblVer = New-Object System.Windows.Forms.Label
    $lblVer.Text = ((S 'CreditLine' 'v{0}  |  credit: github.com/Luckisugar') -f $Version)
    $lblVer.ForeColor = $muted
    $lblVer.Font = New-Object System.Drawing.Font('Segoe UI', 8)
    $lblVer.AutoSize = $true
    $lblVer.Anchor = 'Bottom,Left'
    $lblVer.Location = New-Object System.Drawing.Point(16, 652)
    $form.Controls.Add($lblVer)

    # Left column metrics (also used when collapsing terminal to slim width)
    $leftX = 16
    $leftW = 340
    $leftColumnOuterW = $leftX + $leftW + 16   # form client width when terminal hidden

    # Elevate / admin - top-right when expanded; docks under title on left when collapsed
    $btnAdmin = New-Object System.Windows.Forms.Button
    $btnAdmin.Size = New-Object System.Drawing.Size(150, 36)
    $btnAdmin.Location = New-Object System.Drawing.Point(580, 14)
    $btnAdmin.Anchor = 'Top,Right'
    $btnAdmin.FlatStyle = 'Flat'
    $btnAdmin.Font = New-Object System.Drawing.Font('Segoe UI Semibold', 9)
    $form.Controls.Add($btnAdmin)
    $script:WklAdminExpandedLoc = $btnAdmin.Location
    $script:WklAdminExpandedAnchor = $btnAdmin.Anchor

    # Status strip banner
    $pnlStatus = New-Object System.Windows.Forms.Panel
    $pnlStatus.Location = New-Object System.Drawing.Point(16, 70)
    $pnlStatus.Size = New-Object System.Drawing.Size(712, 48)
    $pnlStatus.BackColor = $panelBg
    $pnlStatus.Anchor = ([System.Windows.Forms.AnchorStyles]::Top -bor [System.Windows.Forms.AnchorStyles]::Left -bor [System.Windows.Forms.AnchorStyles]::Right)
    $form.Controls.Add($pnlStatus)
    $script:WklStatusExpandedW = $pnlStatus.Width

    $lblStatus = New-Object System.Windows.Forms.Label
    $lblStatus.Location = New-Object System.Drawing.Point(10, 8)
    $lblStatus.Size = New-Object System.Drawing.Size(692, 32)
    $lblStatus.Anchor = ([System.Windows.Forms.AnchorStyles]::Top -bor [System.Windows.Forms.AnchorStyles]::Left -bor [System.Windows.Forms.AnchorStyles]::Right)
    $lblStatus.ForeColor = $fg
    $lblStatus.Text = (S 'MsgStarting' 'Starting...')
    $pnlStatus.Controls.Add($lblStatus)
    $script:WklStatusLblExpandedW = $lblStatus.Width

    # Goal: only the mode radios
    $grpGoal = New-Object System.Windows.Forms.GroupBox
    $grpGoal.Text = $Strings.SectionGoal
    $grpGoal.ForeColor = $fg
    $grpGoal.Location = New-Object System.Drawing.Point($leftX, 128)
    $grpGoal.Size = New-Object System.Drawing.Size($leftW, 138)
    $grpGoal.Anchor = 'Top,Left'
    $form.Controls.Add($grpGoal)

    $rbSingle = New-Object System.Windows.Forms.RadioButton
    $rbSingle.Text = $Strings.GoalSingle
    $rbSingle.Location = New-Object System.Drawing.Point(12, 20)
    $rbSingle.AutoSize = $true
    $rbSingle.Checked = $true
    $rbSingle.ForeColor = $fg
    $grpGoal.Controls.Add($rbSingle)

    $rbMulti = New-Object System.Windows.Forms.RadioButton
    $rbMulti.Text = $Strings.GoalMulti
    $rbMulti.Location = New-Object System.Drawing.Point(12, 40)
    $rbMulti.AutoSize = $true
    $rbMulti.ForeColor = $fg
    $grpGoal.Controls.Add($rbMulti)

    $rbHotkeys = New-Object System.Windows.Forms.RadioButton
    $rbHotkeys.Text = $Strings.GoalHotkeysOnly
    $rbHotkeys.Location = New-Object System.Drawing.Point(12, 60)
    $rbHotkeys.AutoSize = $true
    $rbHotkeys.ForeColor = $fg
    $grpGoal.Controls.Add($rbHotkeys)

    $rbRestore = New-Object System.Windows.Forms.RadioButton
    $rbRestore.Text = $Strings.GoalRestore
    $rbRestore.Location = New-Object System.Drawing.Point(12, 80)
    $rbRestore.AutoSize = $true
    $rbRestore.ForeColor = $fg
    $grpGoal.Controls.Add($rbRestore)

    $rbWinDef = New-Object System.Windows.Forms.RadioButton
    $rbWinDef.Text = if ($Strings.GoalWindowsDefault) { $Strings.GoalWindowsDefault } else { 'Windows defaults (auto-detect)' }
    $rbWinDef.Location = New-Object System.Drawing.Point(12, 100)
    $rbWinDef.AutoSize = $true
    $rbWinDef.ForeColor = $fg
    $grpGoal.Controls.Add($rbWinDef)

    # Layout: language + keyboard (own panel)
    $grpLayout = New-Object System.Windows.Forms.GroupBox
    $grpLayout.Text = if ($Strings.SectionLayout) { $Strings.SectionLayout } else { 'Language and keyboard' }
    $grpLayout.ForeColor = $fg
    $grpLayout.Location = New-Object System.Drawing.Point($leftX, 272)
    $grpLayout.Size = New-Object System.Drawing.Size($leftW, 148)
    $grpLayout.Anchor = 'Top,Left'
    $form.Controls.Add($grpLayout)

    $lblLang = New-Object System.Windows.Forms.Label
    $lblLang.Text = $Strings.LblLanguage
    $lblLang.Location = New-Object System.Drawing.Point(12, 22)
    $lblLang.AutoSize = $true
    $grpLayout.Controls.Add($lblLang)

    $cmbLang = New-Object System.Windows.Forms.ComboBox
    $cmbLang.DropDownStyle = 'DropDownList'
    $cmbLang.Location = New-Object System.Drawing.Point(12, 42)
    $cmbLang.Size = New-Object System.Drawing.Size(312, 24)
    $cmbLang.BackColor = $panelBg
    $cmbLang.ForeColor = $fg
    $grpLayout.Controls.Add($cmbLang)

    $lblKb = New-Object System.Windows.Forms.Label
    $lblKb.Text = $Strings.LblKeyboard
    $lblKb.Location = New-Object System.Drawing.Point(12, 74)
    $lblKb.AutoSize = $true
    $grpLayout.Controls.Add($lblKb)

    $cmbKb = New-Object System.Windows.Forms.ComboBox
    $cmbKb.DropDownStyle = 'DropDownList'
    $cmbKb.Location = New-Object System.Drawing.Point(12, 94)
    $cmbKb.Size = New-Object System.Drawing.Size(312, 24)
    $cmbKb.BackColor = $panelBg
    $cmbKb.ForeColor = $fg
    $grpLayout.Controls.Add($cmbKb)

    $clbMulti = New-Object System.Windows.Forms.CheckedListBox
    $clbMulti.Location = New-Object System.Drawing.Point(12, 42)
    $clbMulti.Size = New-Object System.Drawing.Size(312, 90)
    $clbMulti.BackColor = $panelBg
    $clbMulti.ForeColor = $fg
    $clbMulti.CheckOnClick = $true
    $clbMulti.Visible = $false
    $grpLayout.Controls.Add($clbMulti)

    $cmbBackup = New-Object System.Windows.Forms.ComboBox
    $cmbBackup.DropDownStyle = 'DropDownList'
    $cmbBackup.Location = New-Object System.Drawing.Point(12, 42)
    $cmbBackup.Size = New-Object System.Drawing.Size(312, 24)
    $cmbBackup.BackColor = $panelBg
    $cmbBackup.ForeColor = $fg
    $cmbBackup.Visible = $false
    $grpLayout.Controls.Add($cmbBackup)

    # Options - fixed-width checkboxes so text never escapes the group box
    $grpOpt = New-Object System.Windows.Forms.GroupBox
    $grpOpt.Text = $Strings.SectionOptions
    $grpOpt.ForeColor = $fg
    $grpOpt.Location = New-Object System.Drawing.Point($leftX, 426)
    $grpOpt.Size = New-Object System.Drawing.Size($leftW, 140)
    $grpOpt.Anchor = 'Top,Left'
    $form.Controls.Add($grpOpt)

    $optPadL = 10
    $optPadR = 8
    $optTipW = 24
    # Full width for rows without [?]; leave room for [?] on tip rows
    $optChkWFull = $leftW - $optPadL - $optPadR - 12
    $optChkWTip  = $leftW - $optPadL - $optPadR - $optTipW - 12
    $optRowH = 24
    $optY = 22

    function New-WklOptionCheck {
        param(
            [string]$Text,
            [bool]$Checked,
            [int]$Y,
            [switch]$WithTip
        )
        $w = if ($WithTip) { $optChkWTip } else { $optChkWFull }
        $chk = New-Object System.Windows.Forms.CheckBox
        $chk.Text = $Text
        $chk.Location = New-Object System.Drawing.Point($optPadL, $Y)
        $chk.Size = New-Object System.Drawing.Size($w, $optRowH)
        $chk.AutoSize = $false
        $chk.Checked = $Checked
        $chk.ForeColor = $fg
        $chk.UseCompatibleTextRendering = $true
        # Ellipsis only if still too long - prefer full words like "Admin"
        $chk.TextAlign = [System.Drawing.ContentAlignment]::MiddleLeft
        $grpOpt.Controls.Add($chk)
        $tipLbl = $null
        if ($WithTip) {
            $tipLbl = New-Object System.Windows.Forms.Label
            $tipLbl.Text = '[?]'
            $tipLbl.ForeColor = $accent
            $tipLbl.Font = New-Object System.Drawing.Font('Segoe UI Semibold', 9)
            $tipLbl.AutoSize = $true
            $tipLbl.Location = New-Object System.Drawing.Point(($leftW - $optPadR - $optTipW), ($Y + 3))
            $tipLbl.Cursor = [System.Windows.Forms.Cursors]::Help
            $grpOpt.Controls.Add($tipLbl)
        }
        return [pscustomobject]@{ Check = $chk; TipLabel = $tipLbl }
    }

    $tip = New-Object System.Windows.Forms.ToolTip
    $tip.AutoPopDelay = 22000
    $tip.InitialDelay = 350
    $tip.ReshowDelay = 200
    $tip.ShowAlways = $true

    function Set-WklOptionTip($checkObj, [string]$tipText) {
        if (-not $tipText) { return }
        $tip.SetToolTip($checkObj.Check, $tipText)
        if ($checkObj.TipLabel) { $tip.SetToolTip($checkObj.TipLabel, $tipText) }
    }

    # Every option gets [?] + tooltip (all tip rows use same width)
    $oHot = New-WklOptionCheck -Text $Strings.OptDisableHotkeys -Checked $true -Y $optY -WithTip
    $chkHotkeys = $oHot.Check
    Set-WklOptionTip $oHot $(if ($Strings.TipDisableHotkeys) { $Strings.TipDisableHotkeys } else {
            'Turns off Win+Space / Alt+Shift style layout switching. Does not remove keyboards by itself.'
        })
    $optY += $optRowH + 2

    $oDef = New-WklOptionCheck -Text $Strings.OptFixDefault -Checked $true -Y $optY -WithTip
    $chkDefault = $oDef.Check
    Set-WklOptionTip $oDef $(if ($Strings.TipFixDefault) { $Strings.TipFixDefault } else {
            'Cleans login-session (.DEFAULT) keyboard list so ghosts do not return after reboot. Needs Admin.'
        })
    $optY += $optRowH + 2

    $oSub = New-WklOptionCheck -Text $Strings.OptClearSubstitutes -Checked $true -Y $optY -WithTip
    $chkSubst = $oSub.Check
    Set-WklOptionTip $oSub $(if ($Strings.TipClearSubstitutes) { $Strings.TipClearSubstitutes } else {
            'Clears registry keyboard Substitutes remaps that can confuse the tray. Recommended ON.'
        })
    $optY += $optRowH + 2

    $hideText = if ($Strings.OptHideIndicator) { $Strings.OptHideIndicator } else { 'Hide input indicator (cosmetic only)' }
    $oHide = New-WklOptionCheck -Text $hideText -Checked $false -Y $optY -WithTip
    $chkHideInd = $oHide.Check
    $lblTipHide = $oHide.TipLabel
    Set-WklOptionTip $oHide $(if ($Strings.TipHideIndicator) { $Strings.TipHideIndicator } else {
            'COSMETIC ONLY. Hides the tray badge. Does not change keyboards. If Windows re-adds a layout you may not notice.'
        })
    $optY += $optRowH + 2

    $purgeText = if ($Strings.OptPurgeTray) { $Strings.OptPurgeTray } else { 'Purge tray ghost on Apply' }
    $oPurge = New-WklOptionCheck -Text $purgeText -Checked $true -Y $optY -WithTip
    $chkPurge = $oPurge.Check
    $lblTipPurge = $oPurge.TipLabel
    Set-WklOptionTip $oPurge $(if ($Strings.TipPurgeTray) { $Strings.TipPurgeTray } else {
            'REAL fix: re-add language default keyboard then remove it (manual Settings trick).'
        })
    $optY += $optRowH + 10

    # Auto-fit Options group height to last control + padding
    $grpOpt.Height = $optY + 8

    # Preset + Actions sit under Options (auto Y)
    $stackY = $grpOpt.Bottom + 8

    # Preset: bottom of left stack, right above Actions
    $grpPreset = New-Object System.Windows.Forms.GroupBox
    $grpPreset.Text = $Strings.LblPreset
    $grpPreset.ForeColor = $fg
    $grpPreset.Location = New-Object System.Drawing.Point($leftX, $stackY)
    $grpPreset.Size = New-Object System.Drawing.Size($leftW, 56)
    $grpPreset.Anchor = 'Top,Left'
    $form.Controls.Add($grpPreset)

    $cmbPreset = New-Object System.Windows.Forms.ComboBox
    $cmbPreset.DropDownStyle = 'DropDownList'
    $cmbPreset.Location = New-Object System.Drawing.Point(12, 22)
    $cmbPreset.Size = New-Object System.Drawing.Size(150, 24)
    $cmbPreset.BackColor = $panelBg
    $cmbPreset.ForeColor = $fg
    $grpPreset.Controls.Add($cmbPreset)

    $btnPreset = New-Object System.Windows.Forms.Button
    $btnPreset.Text = $Strings.BtnLoadPreset
    $btnPreset.Location = New-Object System.Drawing.Point(168, 20)
    $btnPreset.Size = New-Object System.Drawing.Size(80, 26)
    $btnPreset.BackColor = $accent
    $btnPreset.ForeColor = [System.Drawing.Color]::White
    $btnPreset.FlatStyle = 'Flat'
    $grpPreset.Controls.Add($btnPreset)

    $btnSavePreset = New-Object System.Windows.Forms.Button
    $btnSavePreset.Text = $Strings.BtnSavePreset
    $btnSavePreset.Location = New-Object System.Drawing.Point(252, 20)
    $btnSavePreset.Size = New-Object System.Drawing.Size(76, 26)
    $btnSavePreset.BackColor = $okColor
    $btnSavePreset.ForeColor = [System.Drawing.Color]::White
    $btnSavePreset.FlatStyle = 'Flat'
    $grpPreset.Controls.Add($btnSavePreset)

    # Actions (under preset)
    $grpAct = New-Object System.Windows.Forms.GroupBox
    $grpAct.Text = $Strings.SectionActions
    $grpAct.ForeColor = $fg
    $grpAct.Location = New-Object System.Drawing.Point($leftX, ($grpPreset.Bottom + 8))
    $grpAct.Size = New-Object System.Drawing.Size($leftW, 44)
    $grpAct.Anchor = 'Top,Left'
    $form.Controls.Add($grpAct)

    # Keep footer under the left stack (terminal height synced after Terminal is built)
    $lblVer.Location = New-Object System.Drawing.Point(16, ($grpAct.Bottom + 8))
    $needH = $grpAct.Bottom + 48
    if ($form.ClientSize.Height -lt $needH) {
        $form.ClientSize = New-Object System.Drawing.Size($form.ClientSize.Width, $needH)
    }

    function Update-WklAdminButton {
        # ASCII-only labels (no emoji - breaks WinForms on some PS hosts)
        if (Get-WinKBLangIsAdmin) {
            $btnAdmin.Text = $script:WklS.BtnElevated
            $btnAdmin.BackColor = [System.Drawing.Color]::FromArgb(45, 55, 48)
            $btnAdmin.ForeColor = $muted
            $btnAdmin.Enabled = $false
            $btnAdmin.FlatAppearance.BorderColor = [System.Drawing.Color]::FromArgb(70, 90, 70)
        } else {
            $btnAdmin.Text = $script:WklS.BtnElevate
            $btnAdmin.BackColor = [System.Drawing.Color]::FromArgb(180, 120, 40)
            $btnAdmin.ForeColor = [System.Drawing.Color]::White
            $btnAdmin.Enabled = $true
        }
    }

    $btnApply = New-Object System.Windows.Forms.Button
    $btnApply.Text = $Strings.BtnApply
    $btnApply.Location = New-Object System.Drawing.Point(12, 14)
    $btnApply.Size = New-Object System.Drawing.Size(150, 24)
    $btnApply.BackColor = $danger
    $btnApply.ForeColor = [System.Drawing.Color]::White
    $btnApply.FlatStyle = 'Flat'
    $btnApply.Font = New-Object System.Drawing.Font('Segoe UI Semibold', 9)
    $grpAct.Controls.Add($btnApply)

    $btnVerify = New-Object System.Windows.Forms.Button
    $btnVerify.Text = $Strings.BtnVerify
    $btnVerify.Location = New-Object System.Drawing.Point(174, 14)
    $btnVerify.Size = New-Object System.Drawing.Size(150, 24)
    $btnVerify.BackColor = $okColor
    $btnVerify.ForeColor = [System.Drawing.Color]::White
    $btnVerify.FlatStyle = 'Flat'
    $grpAct.Controls.Add($btnVerify)

    # Right: single tall Terminal (Diagnose first, then Log appends below)
    $termTitle = if ($Strings.SectionTerminal) { $Strings.SectionTerminal } else { 'Terminal' }
    $grpTerm = New-Object System.Windows.Forms.GroupBox
    $grpTerm.Text = $termTitle
    $grpTerm.ForeColor = $fg
    $grpTerm.Location = New-Object System.Drawing.Point(($leftX + $leftW + 12), 128)
    $grpTerm.Size = New-Object System.Drawing.Size(360, 518)
    # Geometry driven by Update-WklLayoutGeometry on resize (anchors alone fight collapse slim mode)
    $grpTerm.Anchor = [System.Windows.Forms.AnchorStyles]::None
    $form.Controls.Add($grpTerm)

    $txtTerm = New-Object System.Windows.Forms.TextBox
    $txtTerm.Multiline = $true
    $txtTerm.ScrollBars = 'Vertical'
    $txtTerm.ReadOnly = $true
    $txtTerm.Location = New-Object System.Drawing.Point(10, 22)
    $txtTerm.Size = New-Object System.Drawing.Size(338, 452)
    $txtTerm.BackColor = [System.Drawing.Color]::FromArgb(24, 24, 28)
    $txtTerm.ForeColor = $fg
    $txtTerm.Font = New-Object System.Drawing.Font('Consolas', 8.5)
    $txtTerm.Anchor = ([System.Windows.Forms.AnchorStyles]::Top -bor [System.Windows.Forms.AnchorStyles]::Bottom -bor [System.Windows.Forms.AnchorStyles]::Left -bor [System.Windows.Forms.AnchorStyles]::Right)
    $txtTerm.WordWrap = $true
    $grpTerm.Controls.Add($txtTerm)

    $btnDiag = New-Object System.Windows.Forms.Button
    $btnDiag.Text = if ($Strings.BtnRefreshDiagnose) { $Strings.BtnRefreshDiagnose } else { 'Re-diagnose' }
    $btnDiag.Location = New-Object System.Drawing.Point(10, 480)
    $btnDiag.Size = New-Object System.Drawing.Size(100, 28)
    $btnDiag.BackColor = $accent
    $btnDiag.ForeColor = [System.Drawing.Color]::White
    $btnDiag.FlatStyle = 'Flat'
    $btnDiag.Anchor = ([System.Windows.Forms.AnchorStyles]::Bottom -bor [System.Windows.Forms.AnchorStyles]::Left)
    $grpTerm.Controls.Add($btnDiag)

    $btnClearTerm = New-Object System.Windows.Forms.Button
    $btnClearTerm.Text = if ($Strings.BtnClearTerminal) { $Strings.BtnClearTerminal } else { 'Clear' }
    $btnClearTerm.Location = New-Object System.Drawing.Point(116, 480)
    $btnClearTerm.Size = New-Object System.Drawing.Size(72, 28)
    $btnClearTerm.BackColor = $panelBg
    $btnClearTerm.ForeColor = $fg
    $btnClearTerm.FlatStyle = 'Flat'
    $btnClearTerm.Anchor = ([System.Windows.Forms.AnchorStyles]::Bottom -bor [System.Windows.Forms.AnchorStyles]::Left)
    $grpTerm.Controls.Add($btnClearTerm)

    $btnCollapse = New-Object System.Windows.Forms.Button
    $btnCollapse.Text = if ($Strings.BtnCollapseTerm) { $Strings.BtnCollapseTerm } else { 'Collapse' }
    $btnCollapse.Location = New-Object System.Drawing.Point(194, 480)
    $btnCollapse.Size = New-Object System.Drawing.Size(72, 28)
    $btnCollapse.BackColor = $panelBg
    $btnCollapse.ForeColor = $fg
    $btnCollapse.FlatStyle = 'Flat'
    $btnCollapse.Anchor = ([System.Windows.Forms.AnchorStyles]::Bottom -bor [System.Windows.Forms.AnchorStyles]::Left)
    $grpTerm.Controls.Add($btnCollapse)

    $btnBackups = New-Object System.Windows.Forms.Button
    $btnBackups.Text = $Strings.BtnOpenBackupFolder
    $btnBackups.Location = New-Object System.Drawing.Point(272, 480)
    $btnBackups.Size = New-Object System.Drawing.Size(76, 28)
    $btnBackups.BackColor = $panelBg
    $btnBackups.ForeColor = $fg
    $btnBackups.FlatStyle = 'Flat'
    $btnBackups.Anchor = ([System.Windows.Forms.AnchorStyles]::Bottom -bor [System.Windows.Forms.AnchorStyles]::Left)
    $grpTerm.Controls.Add($btnBackups)

    function Update-WklInnerLeftWidths([int]$lw) {
        # Grow/shrink combos, list, option rows with the left "white" panels
        $inner = [Math]::Max(120, $lw - 28)
        $cmbLang.Width = $inner
        $cmbKb.Width = $inner
        $clbMulti.Width = $inner
        $cmbBackup.Width = $inner
        $cmbPreset.Width = [Math]::Max(80, $lw - 190)
        $btnPreset.Left = $cmbPreset.Right + 6
        $btnSavePreset.Left = $btnPreset.Right + 6
        if ($btnSavePreset.Right -gt ($lw - 10)) {
            $btnSavePreset.Left = [Math]::Max($btnPreset.Right + 4, $lw - 10 - $btnSavePreset.Width)
        }
        $btnApply.Width = [Math]::Max(90, [int](($lw - 36) / 2))
        $btnVerify.Left = $btnApply.Right + 8
        $btnVerify.Width = [Math]::Max(90, $lw - 20 - $btnVerify.Left)

        $optPadL = 10
        $optTipW = 24
        $chkW = [Math]::Max(100, $lw - $optPadL - 12 - $optTipW - 8)
        foreach ($chk in @($chkHotkeys, $chkDefault, $chkSubst, $chkHideInd, $chkPurge)) {
            if ($chk) { $chk.Width = $chkW }
        }
        $tipX = $lw - 10 - $optTipW
        if ($lblTipHide) { $lblTipHide.Left = $tipX }
        if ($lblTipPurge) { $lblTipPurge.Left = $tipX }
        # tip labels for hotkeys/default/subst if present as siblings - find [?] labels
        foreach ($c in $grpOpt.Controls) {
            if ($c -is [System.Windows.Forms.Label] -and $c.Text -eq '[?]') {
                $c.Left = $tipX
            }
        }
    }

    function Update-WklLayoutGeometry {
        # Left panels + Terminal both reflow with the window
        $margin = 16
        $gap = 12
        $cw = [Math]::Max(320, $form.ClientSize.Width)
        $ch = [Math]::Max(400, $form.ClientSize.Height)

        if ($script:WklTermCollapsed) {
            $lw = [Math]::Max(300, $cw - 32)
            foreach ($g in @($grpGoal, $grpLayout, $grpOpt, $grpPreset, $grpAct)) {
                $g.Left = $leftX
                $g.Width = $lw
            }
            Update-WklInnerLeftWidths $lw
            $pnlStatus.Left = $leftX
            $pnlStatus.Width = $lw
            $lblStatus.Width = [Math]::Max(80, $lw - 20)
            $btnExpandDock.Visible = $true
            $btnExpandDock.Location = New-Object System.Drawing.Point($leftX, ($grpAct.Bottom + 8))
            $btnExpandDock.Width = $lw
            $lblVer.Location = New-Object System.Drawing.Point($leftX, ($btnExpandDock.Bottom + 10))
            if ($btnAdmin.Anchor -band [System.Windows.Forms.AnchorStyles]::Left) {
                $btnAdmin.Left = $leftX + $lw - $btnAdmin.Width
            }
            return
        }

        # Expanded: left column ~40% width (clamped), terminal fills the rest
        $lw = [Math]::Max(300, [Math]::Min(520, [int]($cw * 0.42)))
        $termLeft = $leftX + $lw + $gap
        if ($termLeft + 180 -gt $cw - $margin) {
            $lw = [Math]::Max(280, $cw - $margin - $gap - 180 - $leftX)
            $termLeft = $leftX + $lw + $gap
        }

        foreach ($g in @($grpGoal, $grpLayout, $grpOpt, $grpPreset, $grpAct)) {
            $g.Left = $leftX
            $g.Width = $lw
        }
        Update-WklInnerLeftWidths $lw

        # Vertical stack with flex for Layout + Options
        $y = 128
        $goalH = 138
        $presetH = 56
        $actH = 44
        $gaps = 6 * 4
        $bottomReserve = 28
        $avail = $ch - $y - $goalH - $presetH - $actH - $gaps - $bottomReserve
        if ($avail -lt 260) { $avail = 260 }
        $layoutH = [Math]::Max(130, [int]($avail * 0.42))
        $optH = [Math]::Max(120, $avail - $layoutH)

        $grpGoal.Top = $y
        $grpGoal.Height = $goalH
        $y = $grpGoal.Bottom + 6

        $grpLayout.Top = $y
        $grpLayout.Height = $layoutH
        $y = $grpLayout.Bottom + 6

        $grpOpt.Top = $y
        $grpOpt.Height = $optH
        $y = $grpOpt.Bottom + 6

        $grpPreset.Top = $y
        $grpPreset.Height = $presetH
        $y = $grpPreset.Bottom + 6

        $grpAct.Top = $y
        $grpAct.Height = $actH

        # Option rows: redistribute vertically inside Options
        $optInner = $grpOpt.ClientSize.Height - 16
        $rowStep = [Math]::Max(20, [int]($optInner / 5))
        $oy = 20
        $checks = @($chkHotkeys, $chkDefault, $chkSubst, $chkHideInd, $chkPurge)
        foreach ($chk in $checks) {
            if ($chk) {
                $chk.Top = $oy
                $chk.Height = [Math]::Min(24, $rowStep - 2)
            }
            $oy += $rowStep
        }
        foreach ($c in $grpOpt.Controls) {
            if ($c -is [System.Windows.Forms.Label] -and $c.Text -eq '[?]') {
                # align tip with nearest checkbox by Y
                $nearest = $checks | Sort-Object { [Math]::Abs($_.Top - $c.Top) } | Select-Object -First 1
                if ($nearest) { $c.Top = $nearest.Top + 2 }
            }
        }

        # Layout panel internals
        $cmbLang.Top = 42
        $cmbKb.Top = [Math]::Max(94, [int]($grpLayout.ClientSize.Height * 0.55))
        $lblKb.Top = $cmbKb.Top - 20
        $clbMulti.Height = [Math]::Max(60, $grpLayout.ClientSize.Height - 50)
        $clbMulti.Top = 42

        # Status + terminal
        $pnlStatus.Left = $leftX
        $pnlStatus.Width = [Math]::Max(200, $cw - 32)
        $lblStatus.Width = [Math]::Max(100, $pnlStatus.Width - 20)

        $grpTerm.Left = $termLeft
        $grpTerm.Top = 128
        $grpTerm.Width = [Math]::Max(160, $cw - $termLeft - 16)
        $grpTerm.Height = [Math]::Max(200, $ch - $grpTerm.Top - 28)
        $btnRowY = [Math]::Max(40, $grpTerm.ClientSize.Height - 38)
        $txtTerm.Height = [Math]::Max(60, $btnRowY - 28)
        $txtTerm.Width = [Math]::Max(100, $grpTerm.ClientSize.Width - 20)
        $btnDiag.Top = $btnRowY
        $btnClearTerm.Top = $btnRowY
        $btnCollapse.Top = $btnRowY
        $btnBackups.Top = $btnRowY

        $lblVer.Location = New-Object System.Drawing.Point($leftX, ($ch - 22))
        $script:WklTermExpandedH = $grpTerm.Height
        $script:WklTermTxtH = $txtTerm.Height
        $script:WklTermBtnY = $btnDiag.Top
        $script:leftW = $lw
    }

    Update-WklLayoutGeometry

    # Saved terminal layout for collapse/expand
    $script:WklTermExpandedH = $grpTerm.Height
    $script:WklTermTxtH = $txtTerm.Height
    $script:WklTermBtnY = $btnDiag.Top

    # Terminal state: diagnose block sits on top; log lines append below (diagnose scrolls up)
    $script:WklDiagBlock = ''
    $script:WklLogBlock = New-Object System.Text.StringBuilder

    function Update-WklTerminalDisplay {
        param([switch]$ScrollToEnd)
        $sep = '---------- Log ----------'
        $diag = [string]$script:WklDiagBlock
        $log = $script:WklLogBlock.ToString()
        if ($diag -and $log) {
            $txtTerm.Text = $diag.TrimEnd() + [Environment]::NewLine + [Environment]::NewLine + $sep + [Environment]::NewLine + $log
        } elseif ($diag) {
            $txtTerm.Text = $diag
        } elseif ($log) {
            $txtTerm.Text = $sep + [Environment]::NewLine + $log
        } else {
            $txtTerm.Text = ''
        }
        if ($ScrollToEnd -or $log) {
            $txtTerm.SelectionStart = $txtTerm.Text.Length
            $txtTerm.ScrollToCaret()
        } else {
            $txtTerm.SelectionStart = 0
            $txtTerm.ScrollToCaret()
        }
    }

    function Write-WklLog([string]$msg) {
        $line = '[{0}] {1}' -f (Get-Date -Format 'HH:mm:ss'), $msg
        [void]$script:WklLogBlock.AppendLine($line)
        Update-WklTerminalDisplay -ScrollToEnd
    }

    function Clear-WklTerminal {
        $script:WklDiagBlock = ''
        $script:WklLogBlock = New-Object System.Text.StringBuilder
        $txtTerm.Clear()
        Set-WklStatus 'Terminal cleared.' 'info'
    }

    function Set-WklStatus([string]$msg, [string]$level = 'info') {
        $lblStatus.Text = $msg
        switch ($level) {
            'ok'   { $lblStatus.ForeColor = $okColor; $pnlStatus.BackColor = [System.Drawing.Color]::FromArgb(35, 55, 40) }
            'warn' { $lblStatus.ForeColor = $warnColor; $pnlStatus.BackColor = [System.Drawing.Color]::FromArgb(55, 50, 30) }
            'err'  { $lblStatus.ForeColor = [System.Drawing.Color]::FromArgb(255, 140, 140); $pnlStatus.BackColor = [System.Drawing.Color]::FromArgb(55, 30, 30) }
            default { $lblStatus.ForeColor = $fg; $pnlStatus.BackColor = $panelBg }
        }
    }

    function Initialize-WklCombos {
        $cmbLang.Items.Clear()
        foreach ($l in (Get-WinKBLangLanguageCatalog)) {
            [void]$cmbLang.Items.Add("$($l.Name)  [$($l.Tag)]")
        }
        $idx = 0
        for ($i = 0; $i -lt (Get-WinKBLangLanguageCatalog).Count; $i++) {
            if ((Get-WinKBLangLanguageCatalog)[$i].Tag -eq 'en-US') { $idx = $i; break }
        }
        if ($cmbLang.Items.Count) { $cmbLang.SelectedIndex = $idx }

        $cmbKb.Items.Clear()
        $clbMulti.Items.Clear()
        $layouts = @(Get-WinKBLangLayoutCatalog)
        $kbIdx = 0
        for ($i = 0; $i -lt $layouts.Count; $i++) {
            $text = "$($layouts[$i].Name)  [$($layouts[$i].Id)]"
            [void]$cmbKb.Items.Add($text)
            [void]$clbMulti.Items.Add($text, $false)
            if ($layouts[$i].Id -eq '00000416') { $kbIdx = $i }
        }
        if ($cmbKb.Items.Count) { $cmbKb.SelectedIndex = $kbIdx }

        $script:WklSuppressPresetEvent = $true
        try {
            $prev = $null
            if ($cmbPreset.SelectedIndex -ge 0) { $prev = [string]$cmbPreset.SelectedItem }
            $cmbPreset.Items.Clear()
            [void]$cmbPreset.Items.Add('(None)')
            foreach ($f in (Get-WinKBLangPresetFiles -Root $script:WklRoot)) {
                [void]$cmbPreset.Items.Add($f.BaseName)
            }
            $idx = 0
            if ($prev -and $prev -ne '(None)') {
                for ($i = 0; $i -lt $cmbPreset.Items.Count; $i++) {
                    if ([string]$cmbPreset.Items[$i] -eq $prev) { $idx = $i; break }
                }
            }
            $cmbPreset.SelectedIndex = $idx
        } finally {
            $script:WklSuppressPresetEvent = $false
        }

        Refresh-WklBackups
        Update-WklAdminButton
    }

    function Apply-WklPresetSelection {
        param([string]$Name, [switch]$Silent)
        if ([string]::IsNullOrWhiteSpace($Name) -or $Name -eq '(None)') {
            if (-not $Silent) {
                Write-WklLog (S 'MsgPresetNone' 'Preset: (None) - form left as-is.')
                $script:WklLoadedPreset = '(None)'
                Set-WklStatus (S 'MsgNoPreset' 'No preset selected.') 'info'
            }
            return
        }
        $path = Join-Path $script:WklRoot "presets\$Name.json"
        if (-not (Test-Path -LiteralPath $path)) {
            Write-WklLog "Preset file missing: $Name"
            Set-WklStatus "Preset not found: $Name" 'err'
            return
        }
        $p = Read-WinKBLangPreset -Path $path
        $script:WklSuppressDirty = $true
        $mode = [string]$p.Mode
        if ($mode -eq 'Multi') { $rbMulti.Checked = $true }
        elseif ($mode -eq 'HotkeysOnly') { $rbHotkeys.Checked = $true }
        elseif ($mode -eq 'WindowsDefault') { $rbWinDef.Checked = $true }
        elseif ($mode -eq 'Restore') { $rbRestore.Checked = $true }
        else { $rbSingle.Checked = $true }
        Update-WklGoalUi
        if ($mode -eq 'WindowsDefault') {
            $script:WklLoadedPreset = $Name
            $script:WklFormDirty = $false
            $script:WklSuppressDirty = $false
            try {
                $det = Get-WinKBLangDetectedSystemDefault
                Write-WklLog "Preset: Windows defaults - will use $($det.Summary)"
                Set-WklStatus ((S 'MsgWinDefReady' 'Windows defaults ready: {0}') -f $det.Summary) 'ok'
            } catch {
                Write-WklLog (S 'MsgWinDefDetectApply' 'Windows defaults preset loaded - detect on Apply.')
                Set-WklStatus (S 'MsgWinDefDetectApply' 'Windows defaults preset loaded - detect on Apply.') 'info'
            }
            return
        }

        $langTag = if ($p.LanguageTag) { [string]$p.LanguageTag } elseif ($p.LanguageTags) { [string]@($p.LanguageTags)[0] } else { $null }
        $langs = @(Get-WinKBLangLanguageCatalog)
        if ($langTag) {
            for ($i = 0; $i -lt $langs.Count; $i++) {
                if ($langs[$i].Tag -eq $langTag) { $cmbLang.SelectedIndex = $i; break }
            }
        }

        $layouts = @(Get-WinKBLangLayoutCatalog)
        $ids = @()
        if ($p.KeyboardLayoutIds) { $ids = @($p.KeyboardLayoutIds | ForEach-Object { [string]$_ }) }
        elseif ($p.KeyboardLayoutId) { $ids = @([string]$p.KeyboardLayoutId) }

        if ($rbMulti.Checked) {
            for ($i = 0; $i -lt $layouts.Count; $i++) {
                $clbMulti.SetItemChecked($i, ($ids -contains $layouts[$i].Id))
            }
        } elseif ($rbSingle.Checked -and $ids.Count -gt 0) {
            $want = $ids | Select-Object -First 1
            for ($i = 0; $i -lt $layouts.Count; $i++) {
                if ($layouts[$i].Id -eq $want) { $cmbKb.SelectedIndex = $i; break }
            }
        }

        if ($null -ne $p.DisableHotkeys) { $chkHotkeys.Checked = [bool]$p.DisableHotkeys }
        if ($null -ne $p.ClearSubstitutes) { $chkSubst.Checked = [bool]$p.ClearSubstitutes }
        if ($null -ne $p.FixDefault) { $chkDefault.Checked = [bool]$p.FixDefault }

        $label = if ($p.Name) { [string]$p.Name } else { $Name }
        Write-WklLog "Preset applied to form: $Name ($label)"
        if ($p.Description) { Write-WklLog "  $($p.Description)" }
        $script:WklLoadedPreset = $Name
        $script:WklFormDirty = $false
        $script:WklSuppressDirty = $false
        Set-WklStatus "Preset loaded: $label" 'ok'
        [System.Windows.Forms.Application]::DoEvents()
    }

    function Refresh-WklBackups {
        $cmbBackup.Items.Clear()
        foreach ($f in (Get-WinKBLangBackupFiles -Root $script:WklRoot)) {
            [void]$cmbBackup.Items.Add($f.Name)
        }
        if ($cmbBackup.Items.Count) { $cmbBackup.SelectedIndex = 0 }
    }

    function Update-WklGoalUi {
        $single = $rbSingle.Checked
        $multi = $rbMulti.Checked
        $restore = $rbRestore.Checked
        $hot = $rbHotkeys.Checked
        $winDef = $rbWinDef.Checked

        $lblLang.Visible = ($single -or $multi)
        $cmbLang.Visible = ($single -or $multi)
        $lblKb.Visible = $single
        $cmbKb.Visible = $single
        $clbMulti.Visible = $multi
        $cmbBackup.Visible = $restore
        $grpLayout.Enabled = -not $winDef
        $chkHotkeys.Enabled = -not $winDef
        $chkDefault.Enabled = (-not $hot) -and (-not $winDef)
        $chkSubst.Enabled = (-not $hot) -and (-not $winDef)
        $chkHideInd.Enabled = -not $winDef
        $chkPurge.Enabled = -not $winDef
    }

    function Get-WklSelectedLanguageTag {
        if ($cmbLang.SelectedIndex -lt 0) { return $null }
        return (Get-WinKBLangLanguageCatalog)[$cmbLang.SelectedIndex].Tag
    }

    function Get-WklSelectedKlid {
        if ($cmbKb.SelectedIndex -lt 0) { return $null }
        return (Get-WinKBLangLayoutCatalog)[$cmbKb.SelectedIndex].Id
    }

    function Get-WklMultiKlids {
        $layouts = @(Get-WinKBLangLayoutCatalog)
        $ids = @()
        for ($i = 0; $i -lt $clbMulti.Items.Count; $i++) {
            if ($clbMulti.GetItemChecked($i)) { $ids += $layouts[$i].Id }
        }
        return $ids
    }

    function Build-WklPlan {
        if ($rbWinDef.Checked) {
            return New-WinKBLangPlan -Mode WindowsDefault -LanguageTags @() -InputMethodTips @() -PreloadIds @() `
                -DisableHotkeys $false -ClearSubstitutes $true -FixDefault $false `
                -HideIndicator $false -PurgeTray $false
        }
        if ($rbHotkeys.Checked) {
            return New-WinKBLangPlan -Mode HotkeysOnly -LanguageTags @() -InputMethodTips @() -PreloadIds @() `
                -DisableHotkeys $chkHotkeys.Checked -ClearSubstitutes $false -FixDefault $false `
                -HideIndicator $chkHideInd.Checked -PurgeTray $chkPurge.Checked
        }
        if ($rbRestore.Checked) {
            if ($cmbBackup.SelectedIndex -lt 0) { throw 'No backup selected.' }
            $name = $cmbBackup.SelectedItem.ToString()
            $path = Join-Path (Get-WinKBLangBackupDir -Root $script:WklRoot) $name
            return New-WinKBLangPlan -Mode Restore -LanguageTags @() -InputMethodTips @() -PreloadIds @() `
                -DisableHotkeys $false -ClearSubstitutes $false -FixDefault $false -RestorePath $path `
                -HideIndicator $false -PurgeTray $false
        }
        if ($rbMulti.Checked) {
            $tag = Get-WklSelectedLanguageTag
            $ids = @(Get-WklMultiKlids)
            if (-not $tag -or $ids.Count -eq 0) { throw $script:WklS.MsgSelectAtLeastOne }
            return New-WinKBLangPlanFromMulti -PrimaryLanguageTag $tag -KeyboardLayoutIds $ids `
                -DisableHotkeys $chkHotkeys.Checked -ClearSubstitutes $chkSubst.Checked -FixDefault $chkDefault.Checked `
                -HideIndicator $chkHideInd.Checked -PurgeTray $chkPurge.Checked
        }
        # Single
        $tag = Get-WklSelectedLanguageTag
        $klid = Get-WklSelectedKlid
        if (-not $tag -or -not $klid) { throw $script:WklS.MsgSelectLayout }
        return New-WinKBLangPlanFromSingle -LanguageTag $tag -KeyboardLayoutId $klid `
            -DisableHotkeys $chkHotkeys.Checked -ClearSubstitutes $chkSubst.Checked -FixDefault $chkDefault.Checked `
            -HideIndicator $chkHideInd.Checked -PurgeTray $chkPurge.Checked
    }

    function Set-WklFormDirty {
        if ($script:WklSuppressDirty) { return }
        $script:WklFormDirty = $true
        Set-WklStatus (S 'MsgCustomUnsaved' 'Custom (unsaved) - form differs from last preset.') 'warn'
    }

    function Invoke-WklDiagnoseUi {
        try {
            $pf = Invoke-WinKBLangPreflight -Root $script:WklRoot
            $fail = @($pf.Checks | Where-Object Status -eq 'Fail')
            $warn = @($pf.Checks | Where-Object Status -eq 'Warn')
            # Short preflight: counts + only Fail/Warn lines (skip Pass spam)
            Write-WklLog "Preflight: $($fail.Count) fail, $($warn.Count) warn (of $($pf.Checks.Count))"
            foreach ($c in ($fail + $warn)) {
                $short = $c.Detail
                if ($short.Length -gt 90) { $short = $short.Substring(0, 87) + '...' }
                Write-WklLog ("  {0}: {1}" -f $c.Name, $short)
            }
            Update-WklAdminButton
            if (-not $pf.CanRun) {
                Set-WklStatus (S 'MsgPreflightFail' 'Preflight failed - fix blocking issues before applying.') 'err'
            }

            $diag = Get-WinKBLangDiagnose
            $script:WklDiagBlock = Format-WinKBLangDiagnoseText -Diag $diag
            Update-WklTerminalDisplay -ScrollToEnd

            $health = Test-WinKBLangTrayHealth -Diag $diag
            Write-WklLog $health.Summary

            $cmp = Compare-WinKBLangLastApply -Root $script:WklRoot -Diag $diag
            switch ($cmp.Status) {
                'Good' {
                    if ($script:WklFormDirty) {
                        Set-WklStatus ("Custom (unsaved). " + $cmp.Message) 'warn'
                    } else {
                        Set-WklStatus $cmp.Message 'ok'
                    }
                    Write-WklLog $cmp.Message
                }
                'Drifted' {
                    Set-WklStatus $cmp.Message 'warn'
                    Write-WklLog $cmp.Message
                    Write-WklLog '  Fix: Apply your preset (or Purge tray).'
                }
                default {
                    if ($script:WklFormDirty) {
                        Set-WklStatus (S 'MsgCustomUnsavedShort' 'Custom (unsaved).') 'warn'
                    } elseif ($pf.CanRun) {
                        Set-WklStatus $cmp.Message 'info'
                    }
                    Write-WklLog $cmp.Message
                }
            }
            Refresh-WklBackups
        } catch {
            Set-WklStatus "Diagnose error: $($_.Exception.Message)" 'err'
            Write-WklLog "ERROR: $($_.Exception.Message)"
        }
    }

    # Events
    $rbSingle.Add_CheckedChanged({ Update-WklGoalUi; Set-WklFormDirty })
    $rbMulti.Add_CheckedChanged({ Update-WklGoalUi; Set-WklFormDirty })
    $rbHotkeys.Add_CheckedChanged({ Update-WklGoalUi; Set-WklFormDirty })
    $rbRestore.Add_CheckedChanged({ Update-WklGoalUi; Set-WklFormDirty })
    $rbWinDef.Add_CheckedChanged({ Update-WklGoalUi; Set-WklFormDirty })
    $cmbLang.Add_SelectedIndexChanged({ Set-WklFormDirty })
    $cmbKb.Add_SelectedIndexChanged({ Set-WklFormDirty })
    $chkHotkeys.Add_CheckedChanged({ Set-WklFormDirty })
    $chkDefault.Add_CheckedChanged({ Set-WklFormDirty })
    $chkSubst.Add_CheckedChanged({ Set-WklFormDirty })
    $chkHideInd.Add_CheckedChanged({ Set-WklFormDirty })
    $chkPurge.Add_CheckedChanged({ Set-WklFormDirty })

    $btnDiag.Add_Click({ Invoke-WklDiagnoseUi })
    $btnClearTerm.Add_Click({
            Clear-WklTerminal
            Write-WklLog 'Terminal cleared by user.'
        })
    # Slim "show terminal" bar - only visible when collapsed (avoids Admin colliding with title)
    $btnExpandDock = New-Object System.Windows.Forms.Button
    $btnExpandDock.Text = (S 'BtnShowTerminal' '>>  Show Terminal')
    $btnExpandDock.Visible = $false
    $btnExpandDock.FlatStyle = 'Flat'
    $btnExpandDock.BackColor = $accent
    $btnExpandDock.ForeColor = [System.Drawing.Color]::White
    $btnExpandDock.Font = New-Object System.Drawing.Font('Segoe UI Semibold', 9)
    $btnExpandDock.Size = New-Object System.Drawing.Size($leftW, 30)
    $btnExpandDock.Location = New-Object System.Drawing.Point($leftX, ($grpAct.Bottom + 8))
    $btnExpandDock.Anchor = 'Top,Left'
    $form.Controls.Add($btnExpandDock)

    function Set-WklTerminalCollapsed([bool]$Collapse) {
        $form.SuspendLayout()
        try {
            if ($Collapse) {
                if (-not $script:WklTermCollapsed) {
                    $script:WklFormExpandedClient = $form.ClientSize
                    $script:WklFormExpandedMin = $form.MinimumSize
                    $script:WklTermExpandedH = $grpTerm.Height
                    $script:WklTermTxtH = $txtTerm.Height
                    $script:WklTermBtnY = $btnDiag.Top
                    $script:WklAdminExpandedLoc = $btnAdmin.Location
                    $script:WklAdminExpandedAnchor = $btnAdmin.Anchor
                }

                # Hide whole terminal panel - shrink window to left column only
                $grpTerm.Visible = $false
                $btnExpandDock.Visible = $true

                # Admin docks under subtitle on the LEFT (no Top-Right collision in slim mode)
                $btnAdmin.Anchor = [System.Windows.Forms.AnchorStyles]::Top -bor [System.Windows.Forms.AnchorStyles]::Left
                $btnAdmin.Location = New-Object System.Drawing.Point(($leftX + $leftW - $btnAdmin.Width), 12)
                $btnAdmin.Size = New-Object System.Drawing.Size(150, 28)

                $pnlStatus.Anchor = [System.Windows.Forms.AnchorStyles]::Top -bor [System.Windows.Forms.AnchorStyles]::Left

                $slimW = $leftColumnOuterW
                $form.MinimumSize = New-Object System.Drawing.Size(($slimW + 16), 500)
                $slimH = [Math]::Max(560, $grpAct.Bottom + 90)
                $form.ClientSize = New-Object System.Drawing.Size($slimW, $slimH)
                $script:WklTermCollapsed = $true
                Update-WklLayoutGeometry
            } else {
                $grpTerm.Visible = $true
                $btnExpandDock.Visible = $false
                $txtTerm.Visible = $true
                $btnDiag.Visible = $true
                $btnClearTerm.Visible = $true
                $btnBackups.Visible = $true
                $btnCollapse.Visible = $true
                $btnCollapse.Text = if ($script:WklS.BtnCollapseTerm) { $script:WklS.BtnCollapseTerm } else { 'Collapse' }

                # Admin back to top-right of wide window
                $btnAdmin.Anchor = [System.Windows.Forms.AnchorStyles]::Top -bor [System.Windows.Forms.AnchorStyles]::Right
                $btnAdmin.Size = New-Object System.Drawing.Size(150, 36)
                if ($script:WklFormExpandedClient -and $script:WklFormExpandedClient.Width -gt 400) {
                    $form.MinimumSize = if ($script:WklFormExpandedMin.Width -gt 0) { $script:WklFormExpandedMin } else { New-Object System.Drawing.Size(700, 640) }
                    $form.ClientSize = $script:WklFormExpandedClient
                } else {
                    $form.MinimumSize = New-Object System.Drawing.Size(700, 640)
                    $form.ClientSize = New-Object System.Drawing.Size(760, 700)
                }
                $btnAdmin.Location = New-Object System.Drawing.Point(($form.ClientSize.Width - $btnAdmin.Width - 16), 14)
                $pnlStatus.Anchor = [System.Windows.Forms.AnchorStyles]::Top -bor [System.Windows.Forms.AnchorStyles]::Left -bor [System.Windows.Forms.AnchorStyles]::Right

                $script:WklTermCollapsed = $false
                Update-WklLayoutGeometry
            }
            Update-WklAdminButton
        } finally {
            $form.ResumeLayout($true)
        }
    }

    $btnCollapse.Add_Click({
            try {
                if (-not $script:WklTermCollapsed) {
                    Set-WklTerminalCollapsed $true
                    try { Write-WklLog 'Terminal collapsed - window slimmed to controls only.' } catch { }
                } else {
                    Set-WklTerminalCollapsed $false
                    try { Write-WklLog 'Terminal expanded.' } catch { }
                }
            } catch {
                try { Set-WklTerminalCollapsed $false } catch { }
                $script:WklTermCollapsed = $false
                $grpTerm.Visible = $true
                $btnExpandDock.Visible = $false
            }
        })

    $btnExpandDock.Add_Click({
            try {
                Set-WklTerminalCollapsed $false
                try { Write-WklLog 'Terminal expanded.' } catch { }
            } catch { }
        })

    $cmbPreset.Add_SelectedIndexChanged({
            if ($script:WklSuppressPresetEvent) { return }
            try {
                if ($cmbPreset.SelectedIndex -lt 0) { return }
                Apply-WklPresetSelection -Name ([string]$cmbPreset.SelectedItem)
            } catch {
                Write-WklLog "Preset error: $($_.Exception.Message)"
                Set-WklStatus 'Failed to apply preset.' 'err'
            }
        })

    $btnPreset.Add_Click({
            try {
                if ($cmbPreset.SelectedIndex -lt 0) { return }
                Apply-WklPresetSelection -Name ([string]$cmbPreset.SelectedItem)
            } catch {
                Write-WklLog "Preset error: $($_.Exception.Message)"
                Set-WklStatus 'Failed to load preset.' 'err'
            }
        })

    $btnSavePreset.Add_Click({
            try {
                $plan = Build-WklPlan
                if ($plan.Mode -eq 'Restore') { throw 'Cannot save a Restore goal as a preset.' }
                $defaultName = if ($plan.Mode -eq 'Single') {
                    '{0}-{1}' -f $plan.LanguageTags[0], ($plan.PreloadIds[0])
                } else { 'my-preset' }
                $input = [Microsoft.VisualBasic.Interaction]::InputBox(
                    $script:WklS.MsgSavePresetPrompt,
                    $script:WklS.MsgSavePresetTitle,
                    $defaultName
                )
                if ([string]::IsNullOrWhiteSpace($input)) {
                    Write-WklLog 'Save preset cancelled.'
                    return
                }
                $path = Save-WinKBLangPreset -Root $script:WklRoot -FileName $input -Plan $plan `
                    -DisplayName $input -Description "Saved from WinKBLang UI on $((Get-Date).ToString('yyyy-MM-dd'))"
                Write-WklLog "$($script:WklS.MsgSavePresetDone): $path"
                Initialize-WklCombos
                $base = [IO.Path]::GetFileNameWithoutExtension($path)
                for ($i = 0; $i -lt $cmbPreset.Items.Count; $i++) {
                    if ($cmbPreset.Items[$i].ToString() -eq $base) { $cmbPreset.SelectedIndex = $i; break }
                }
                Set-WklStatus "$($script:WklS.MsgSavePresetDone): $base" 'ok'
            } catch {
                # Fallback if VisualBasic not available
                if ($_.Exception.Message -match 'VisualBasic') {
                    try {
                        $plan = Build-WklPlan
                        $name = 'custom-' + (Get-Date -Format 'yyyyMMdd-HHmmss')
                        $path = Save-WinKBLangPreset -Root $script:WklRoot -FileName $name -Plan $plan -DisplayName $name
                        Write-WklLog "$($script:WklS.MsgSavePresetDone): $path"
                        Initialize-WklCombos
                        Set-WklStatus "$($script:WklS.MsgSavePresetDone): $name" 'ok'
                        return
                    } catch {
                        Write-WklLog "Save preset error: $($_.Exception.Message)"
                        Set-WklStatus 'Failed to save preset.' 'err'
                        return
                    }
                }
                Write-WklLog "Save preset error: $($_.Exception.Message)"
                Set-WklStatus 'Failed to save preset.' 'err'
            }
        })

    $btnAdmin.Add_Click({
            try {
                if (Get-WinKBLangIsAdmin) { return }
                $ps = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
                $scriptPath = Join-Path $script:WklRoot 'WinKBLang.ps1'
                Write-WklLog $script:WklS.MsgElevateRestart
                Start-Process -FilePath $ps -Verb RunAs -ArgumentList @(
                    '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$scriptPath`""
                ) | Out-Null
                $form.Close()
            } catch {
                Write-WklLog "Elevate cancelled or failed: $($_.Exception.Message)"
                Set-WklStatus 'Elevation cancelled or failed.' 'warn'
            }
        })

    $btnApply.Add_Click({
            try {
                $plan = Build-WklPlan
                $script:WklLastPlan = $plan
                $preview = Format-WinKBLangPlanPreview -Plan $plan
                $confirmMsg = if ($plan.Mode -eq 'WindowsDefault') {
                    $m = if ($script:WklS.MsgWinDefaultConfirm) { $script:WklS.MsgWinDefaultConfirm } else {
                        'Soft-reset toward detected Windows defaults? No force on login-session.'
                    }
                    $m + [Environment]::NewLine + [Environment]::NewLine + $preview
                } else {
                    $script:WklS.MsgApplyConfirm + [Environment]::NewLine + [Environment]::NewLine + $preview
                }
                $confirm = [System.Windows.Forms.MessageBox]::Show(
                    $confirmMsg,
                    $script:WklS.BtnApply,
                    [System.Windows.Forms.MessageBoxButtons]::YesNo,
                    [System.Windows.Forms.MessageBoxIcon]::Warning)
                if ($confirm -ne [System.Windows.Forms.DialogResult]::Yes) {
                    Write-WklLog 'Apply cancelled.'
                    return
                }
                if ($plan.FixDefault -and $plan.Mode -ne 'HotkeysOnly' -and $plan.Mode -ne 'WindowsDefault' -and -not (Get-WinKBLangIsAdmin)) {
                    Write-WklLog $script:WklS.MsgNeedAdmin
                }
                Set-WklStatus $(if ($plan.Mode -eq 'WindowsDefault') { (S 'MsgResettingDefaults' 'Resetting toward Windows defaults...') } else { (S 'MsgApplying' 'Applying...') }) 'info'
                $form.UseWaitCursor = $true
                [System.Windows.Forms.Application]::DoEvents()
                $result = Invoke-WinKBLangApply -Plan $plan -Root $script:WklRoot
                foreach ($line in @($result.Log)) { if ($null -ne $line) { Write-WklLog $line } }
                if ($plan.Mode -ne 'WindowsDefault') {
                    Write-WklLog $script:WklS.MsgDisplayLangWarn
                }
                if ($result.Success) {
                    if ($result.Detected) {
                        Set-WklStatus "Defaults applied: $($result.Detected.Summary)" 'ok'
                        $script:WklLastPlan = $result.Plan
                    } else {
                        $hs = if ($result.Health -and -not $result.Health.Healthy) {
                            'Apply done with health warnings - see Terminal.'
                        } else { $script:WklS.MsgApplyDone }
                        Set-WklStatus $hs $(if ($result.Health -and -not $result.Health.Healthy) { 'warn' } else { 'ok' })
                    }
                    Write-WklLog $script:WklS.MsgDone
                    $doneTitle = (S 'MsgApplyFinishedTitle' 'WinKBLang - Apply')
                    $doneBody = if ($result.Detected) {
                        ((S 'MsgApplyDoneDefaults' "Done.`n`nWindows defaults soft-reset applied:`n{0}`n`nSee Terminal for details.") -f $result.Detected.Summary)
                    } else {
                        (S 'MsgApplyDoneBody' "Done.`n`nSee Terminal for details.")
                    }
                    [System.Windows.Forms.MessageBox]::Show(
                        $doneBody, $doneTitle,
                        [System.Windows.Forms.MessageBoxButtons]::OK,
                        [System.Windows.Forms.MessageBoxIcon]::Information
                    ) | Out-Null
                } else {
                    $errMsg = if ($result.Error) { [string]$result.Error } else { 'Nothing was applied (unknown failure).' }
                    Set-WklStatus "Apply failed: $errMsg" 'err'
                    Write-WklLog "Apply failed: $errMsg"
                    [System.Windows.Forms.MessageBox]::Show(
                        ((S 'MsgNothingDoneBody' "Nothing was changed (or Apply failed).`n`n{0}`n`nSee Terminal for details.") -f $errMsg),
                        (S 'MsgNothingDone' 'Nothing was changed'),
                        [System.Windows.Forms.MessageBoxButtons]::OK,
                        [System.Windows.Forms.MessageBoxIcon]::Warning
                    ) | Out-Null
                }

                # Heavy items only (e.g. .DEFAULT) - separate confirmation, no light spam
                if ($result.Success -and $result.HeavyPending -and @($result.HeavyPending).Count -gt 0) {
                    $heavy = @($result.HeavyPending)
                    $lines = New-Object System.Collections.Generic.List[string]
                    $lines.Add('Some settings need elevated force. This is not cosmetic.') | Out-Null
                    $lines.Add('') | Out-Null
                    foreach ($h in $heavy) {
                        $lines.Add("- $($h.Title)") | Out-Null
                        $lines.Add("  $($h.Reason)") | Out-Null
                        $lines.Add("  Risk: $($h.Risk)") | Out-Null
                        $lines.Add('') | Out-Null
                    }
                    $lines.Add('Continue with Administrator force for these items only?') | Out-Null
                    $heavyTitle = (S 'MsgHeavyForceTitle' 'Admin force required')
                    $heavyAsk = [System.Windows.Forms.MessageBox]::Show(
                        ($lines -join [Environment]::NewLine),
                        $heavyTitle,
                        [System.Windows.Forms.MessageBoxButtons]::YesNo,
                        [System.Windows.Forms.MessageBoxIcon]::Warning)
                    if ($heavyAsk -eq [System.Windows.Forms.DialogResult]::Yes) {
                        foreach ($h in $heavy) {
                            if ($h.Id -eq 'DefaultPreload' -and $result.Detected) {
                                Write-WklLog 'Forcing login-session (.DEFAULT) preload...'
                                $fr = Invoke-WinKBLangForceDefaultPreload -LayoutIds @($result.Detected.KeyboardLayoutId)
                                foreach ($line in $fr.Log) { Write-WklLog $line }
                                if ($fr.Success) { Write-WklLog 'Login preload force: OK' }
                                else { Write-WklLog 'Login preload force: failed or cancelled' }
                            }
                        }
                    } else {
                        Write-WklLog 'Skipped elevated force for login-session items.'
                    }
                }

                Invoke-WklDiagnoseUi
            } catch {
                $err = $_.Exception.Message
                Write-WklLog "Apply error: $err"
                Set-WklStatus $err 'err'
                try {
                    [System.Windows.Forms.MessageBox]::Show(
                        ((S 'MsgNothingDoneError' "Nothing was changed.`n`nError: {0}`n`nSee Terminal for details.") -f $err),
                        (S 'MsgNothingDone' 'Nothing was changed'),
                        [System.Windows.Forms.MessageBoxButtons]::OK,
                        [System.Windows.Forms.MessageBoxIcon]::Warning
                    ) | Out-Null
                } catch { }
            } finally {
                $form.UseWaitCursor = $false
            }
        })

    $btnVerify.Add_Click({
            try {
                Set-WklStatus (S 'MsgVerifying' 'Verifying + soft refresh...') 'info'
                $plan = $null
                try { $plan = Build-WklPlan } catch { $plan = $script:WklLastPlan }
                $ref = Invoke-WinKBLangSoftRefresh -PreloadIds $(if ($plan) { $plan.PreloadIds } else { @() }) `
                    -ClearSubstitutes $(if ($plan) { [bool]$plan.ClearSubstitutes } else { $true }) `
                    -SkipLanguageReapply:(-not $plan -or $plan.Mode -eq 'HotkeysOnly')
                foreach ($n in $ref.Notes) { Write-WklLog "Refresh: $n" }
                Write-WklLog $script:WklS.MsgSoftRefresh
                if ($plan) {
                    $script:WklLastPlan = $plan
                    $m = Test-WinKBLangPlanMatches -Plan $plan
                    $h = Test-WinKBLangTrayHealth -Plan $plan
                    Write-WklLog $h.Summary
                    foreach ($i in $h.Issues) { Write-WklLog "  health: $i" }
                    if ($m.AllMatch -and $h.Healthy) {
                        Set-WklStatus (S 'MsgVerifyOk' 'Verify OK - plan + tray health clean.') 'ok'
                        Write-WklLog (S 'MsgVerifyOk' 'Verify: all checks matched.')
                    } elseif ($m.AllMatch) {
                        Set-WklStatus (S 'MsgVerifyWarn' 'Verify: plan matches API, tray health has warnings.') 'warn'
                        Write-WklLog (S 'MsgVerifyWarn' 'Suggestion: Apply with Purge tray checked if dual ENG still shows.')
                    } else {
                        Set-WklStatus (S 'MsgVerifyMismatch' 'Verify: mismatch remains. See Terminal.') 'warn'
                        Write-WklLog "Verify tips=$($m.TipsMatch) preload=$($m.PreloadMatch) hotkeys=$($m.HotkeysMatch)"
                        Write-WklLog $script:WklS.MsgSuggestSignOut
                        Write-WklLog $script:WklS.MsgSuggestReboot
                    }
                } else {
                    Write-WklLog 'No plan available - re-diagnose only.'
                }
                Invoke-WklDiagnoseUi
            } catch {
                Write-WklLog "Verify error: $($_.Exception.Message)"
                Set-WklStatus $_.Exception.Message 'err'
            }
        })

    $btnBackups.Add_Click({
            $dir = Get-WinKBLangBackupDir -Root $script:WklRoot
            Start-Process explorer.exe -ArgumentList $dir
        })

    # Init
    try {
        Add-Type -AssemblyName Microsoft.VisualBasic -ErrorAction SilentlyContinue
    } catch { }
    $script:WklSuppressDirty = $true
    Initialize-WklCombos
    Update-WklGoalUi
    Update-WklAdminButton
    $script:WklSuppressDirty = $false
    Write-WklLog ((S 'MsgReady' 'WinKBLang v{0} ready.') -f $script:WklVersion)
    if (-not (Get-WinKBLangIsAdmin)) {
        Write-WklLog (S 'MsgNotAdminHint' 'Not admin (optional: top-right for .DEFAULT fixes).')
    }
    Invoke-WklDiagnoseUi

    # Live resize: grow Terminal + status with the window
    $form.Add_Resize({
            try { Update-WklLayoutGeometry } catch { }
        })

    # Default: terminal docked/collapsed (slim window) - user asked for this
    try {
        Set-WklTerminalCollapsed $true
    } catch { }

    [void]$form.ShowDialog()
}
