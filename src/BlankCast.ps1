param(
    [switch]$SelfTest,
    [string]$Lang
)

$ErrorActionPreference = "Stop"
$script:AppRoot = Split-Path $PSScriptRoot -Parent
Set-Location $script:AppRoot
. (Join-Path $PSScriptRoot "Lib\Core.ps1")

if ($SelfTest) {
    $code = Invoke-SelfTest -Root $script:AppRoot
    exit $code
}

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
try { $null = [System.Windows.Forms.Application]::SetHighDpiMode([System.Windows.Forms.HighDpiMode]::PerMonitorV2) } catch { }
[System.Windows.Forms.Application]::EnableVisualStyles()
[System.Windows.Forms.Application]::SetCompatibleTextRenderingDefault($false)

$Bg = [Drawing.Color]::FromArgb(22, 22, 24)
$Field = [Drawing.Color]::FromArgb(16, 16, 18)
$Text = [Drawing.Color]::FromArgb(236, 236, 236)
$Muted = [Drawing.Color]::FromArgb(160, 164, 172)
$Accent = [Drawing.Color]::FromArgb(232, 184, 96)
$Btn = [Drawing.Color]::FromArgb(46, 46, 52)
$OkBg = [Drawing.Color]::FromArgb(22, 48, 38)
$OkFg = [Drawing.Color]::FromArgb(190, 230, 200)
$WarnBg = [Drawing.Color]::FromArgb(48, 40, 22)
$WarnFg = [Drawing.Color]::FromArgb(240, 214, 160)
$BadBg = [Drawing.Color]::FromArgb(48, 28, 28)
$BadFg = [Drawing.Color]::FromArgb(255, 186, 186)
$Font = New-Object Drawing.Font("Segoe UI", 10)
$FontB = New-Object Drawing.Font("Segoe UI", 10, [Drawing.FontStyle]::Bold)
$FontS = New-Object Drawing.Font("Segoe UI", 9)
$FontM = New-Object Drawing.Font("Consolas", 9)

function S([string]$Key) {
    if ($script:Strings -and $script:Strings.ContainsKey($Key)) { return [string]$script:Strings[$Key] }
    return $Key
}

function Choose-Language {
    $dlg = New-Object Windows.Forms.Form
    $dlg.Text = "BlankCast"
    $dlg.FormBorderStyle = "FixedDialog"
    $dlg.StartPosition = "CenterScreen"
    $dlg.MaximizeBox = $false
    $dlg.MinimizeBox = $false
    $dlg.ClientSize = New-Object Drawing.Size(420, 150)
    $dlg.BackColor = $Bg
    $dlg.ForeColor = $Text
    $label = New-Object Windows.Forms.Label
    $label.Text = "English or Portugues?"
    $label.ForeColor = $Text
    $label.Font = $Font
    $label.Location = New-Object Drawing.Point(24, 24)
    $label.Size = New-Object Drawing.Size(360, 28)
    $en = New-Object Windows.Forms.Button
    $en.Text = "English"
    $en.Font = $FontB
    $en.FlatStyle = "Flat"
    $en.BackColor = $Accent
    $en.ForeColor = [Drawing.Color]::FromArgb(20, 20, 20)
    $en.Location = New-Object Drawing.Point(24, 72)
    $en.Size = New-Object Drawing.Size(170, 40)
    $en.DialogResult = "OK"
    $pt = New-Object Windows.Forms.Button
    $pt.Text = "Portugues (Brasil)"
    $pt.Font = $Font
    $pt.FlatStyle = "Flat"
    $pt.BackColor = $Btn
    $pt.ForeColor = $Text
    $pt.Location = New-Object Drawing.Point(210, 72)
    $pt.Size = New-Object Drawing.Size(180, 40)
    $pt.DialogResult = "Yes"
    $dlg.Controls.AddRange(@($label, $en, $pt))
    $dlg.AcceptButton = $en
    $pick = $dlg.ShowDialog()
    if ($pick -eq [Windows.Forms.DialogResult]::OK) { return "en-US" }
    if ($pick -eq [Windows.Forms.DialogResult]::Yes) { return "pt-BR" }
    return ""
}

$langFile = Join-Path $script:AppRoot "ui-language.txt"
$langCode = ""
if ($Lang -eq "en-US" -or $Lang -eq "pt-BR") { $langCode = $Lang }
elseif (Test-Path -LiteralPath $langFile) {
    $saved = ([IO.File]::ReadAllText($langFile)).Trim()
    if ($saved -eq "en-US" -or $saved -eq "pt-BR") { $langCode = $saved }
}
if (-not $langCode) {
    $langCode = Choose-Language
    if (-not $langCode) { exit 0 }
    [IO.File]::WriteAllText($langFile, $langCode, [Text.UTF8Encoding]::new($false))
}
$script:Strings = Import-PowerShellDataFile -Path (Join-Path $script:AppRoot "src\i18n\$langCode.psd1")

$script:Bus = New-Object System.Collections.Generic.List[object]
$script:Gate = New-Object object
$script:ProcSlot = @{ Proc = $null }
$script:Progress = @{ Percent = -1; Label = ""; Prefix = "" }
$script:Cancel = $null
$script:Busy = $false
$script:BusFault = $false
$script:Preview = $null
$script:Accounts = @()
$script:AudioSeconds = -1
$script:Ffmpeg = $null
$script:Ffprobe = $null
$script:Client = $null
$script:WatchUrl = ""
$script:LogOpen = $false
$script:MainW = 720
$script:MainH = 940
$script:LogW = 360
$script:WorkerText = [IO.File]::ReadAllText((Join-Path $PSScriptRoot "Worker.ps1"), [Text.UTF8Encoding]::new($false))

function Write-Log([string]$Message) {
    $line = "[{0}] {1}" -f (Get-Date -Format "HH:mm:ss"), $Message
    if ($script:LogBox) {
        $script:LogBox.AppendText($line + "`r`n")
    }
    try {
        $dir = Join-Path $script:AppRoot "logs"
        if (-not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Path $dir | Out-Null }
        [IO.File]::AppendAllText((Join-Path $dir "activity.log"), $line + "`r`n", [Text.UTF8Encoding]::new($false))
    } catch { }
}

function Set-Banner([string]$Message, [string]$Level) {
    $script:Banner.Text = $Message
    switch ($Level) {
        "ok" { $script:BannerHost.BackColor = $OkBg; $script:Banner.ForeColor = $OkFg }
        "bad" { $script:BannerHost.BackColor = $BadBg; $script:Banner.ForeColor = $BadFg }
        default { $script:BannerHost.BackColor = $WarnBg; $script:Banner.ForeColor = $WarnFg }
    }
}

function Get-FormatName {
    if ($script:ShortRadio.Checked) { return "short" }
    return "video"
}

function Get-ChapterDuration {
    if ($script:AudioSeconds -lt 0) { return -1 }
    if ((Get-FormatName) -eq "short" -and $script:TrimBox.Checked) {
        return [math]::Min($script:AudioSeconds, $script:ShortMaxSeconds)
    }
    return $script:AudioSeconds
}

function Update-ChapterStatus {
    $parsed = Parse-Chapters -Text $script:ChapterBox.Text -Duration (Get-ChapterDuration)
    $script:ChapterParse = $parsed
    if ($parsed.Errors.Count -gt 0) {
        $script:ChapterStatus.ForeColor = $BadFg
        $script:ChapterStatus.Text = (S "chapter_bad") -f $parsed.Errors[0]
    } elseif ($parsed.Items.Count -eq 0) {
        $script:ChapterStatus.ForeColor = $Muted
        $script:ChapterStatus.Text = S "chapter_none"
    } elseif ($parsed.Warnings.Count -gt 0) {
        $script:ChapterStatus.ForeColor = $WarnFg
        $script:ChapterStatus.Text = (S "chapter_warn") -f $parsed.Items.Count, $parsed.Warnings[0]
    } else {
        $script:ChapterStatus.ForeColor = $OkFg
        $script:ChapterStatus.Text = (S "chapter_ok") -f $parsed.Items.Count
    }
    return $parsed
}

function Update-Summary {
    if ($script:AudioSeconds -lt 0 -or -not $script:ImageBox.Text) {
        $script:Summary.Text = S "summary_empty"
        return
    }
    $secs = $script:AudioSeconds
    if ((Get-FormatName) -eq "short" -and $script:TrimBox.Checked) { $secs = [math]::Min($secs, $script:ShortMaxSeconds) }
    $est = Format-ByteSize (Get-SizeEstimate $secs)
    $text = (S "summary") -f (Format-Clock $secs), $est
    if ((Get-FormatName) -eq "video" -and $script:AudioSeconds -gt (15 * 60)) {
        $text = $text + "  " + (S "under_15")
    }
    if ($script:WatchUrl) { $text = $script:WatchUrl }
    $script:Summary.Text = $text
    if ($script:WatchUrl) {
        $script:Summary.LinkArea = New-Object Windows.Forms.LinkArea(0, $text.Length)
    } else {
        $script:Summary.LinkArea = New-Object Windows.Forms.LinkArea(0, 0)
    }
}

function Test-PreviewFresh {
    if (-not $script:Preview) { return $false }
    $p = $script:Preview
    if ($p.Format -ne (Get-FormatName)) { return $false }
    if ([bool]$p.Trim -ne [bool]$script:TrimBox.Checked) { return $false }
    if ($p.Audio -ne $script:AudioBox.Text -or $p.Image -ne $script:ImageBox.Text) { return $false }
    if (-not (Test-Path -LiteralPath $script:AudioBox.Text)) { return $false }
    if (-not (Test-Path -LiteralPath $script:ImageBox.Text)) { return $false }
    $at = (Get-Item -LiteralPath $script:AudioBox.Text).LastWriteTimeUtc.Ticks
    $it = (Get-Item -LiteralPath $script:ImageBox.Text).LastWriteTimeUtc.Ticks
    if ($at -ne $p.AudioTicks -or $it -ne $p.ImageTicks) { return $false }
    if (-not (Test-Path -LiteralPath $p.Video)) { return $false }
    return $true
}

function Update-Actions {
    $shortNeedsTrim = (Get-FormatName) -eq "short" -and $script:AudioSeconds -gt 180 -and -not $script:TrimBox.Checked
    $script:TrimBox.Enabled = ((Get-FormatName) -eq "short" -and -not $script:Busy)
    $files = $false
    if ($script:AudioBox.Text -and $script:ImageBox.Text) {
        $files = (Test-Path -LiteralPath $script:AudioBox.Text) -and (Test-Path -LiteralPath $script:ImageBox.Text)
    }
    $script:BuildBtn.Enabled = (-not $script:Busy) -and $script:Ffmpeg -and $files -and -not $shortNeedsTrim
    $accountOk = $script:AccountList.SelectedIndex -ge 0
    $chaptersOk = $script:ChapterParse -and $script:ChapterParse.Errors.Count -eq 0
    $script:UploadBtn.Enabled = (-not $script:Busy) -and $script:Client -and $accountOk -and (Test-PreviewFresh) -and $chaptersOk
    $script:AddBtn.Enabled = -not $script:Busy
    $script:RemoveBtn.Enabled = (-not $script:Busy) -and $accountOk
    $script:PlayBtn.Enabled = (-not $script:Busy) -and (Test-PreviewFresh)
    $script:CancelBtn.Enabled = [bool]$script:Busy
    $script:VideoRadio.Enabled = -not $script:Busy
    $script:ShortRadio.Enabled = -not $script:Busy
    if ($script:InstallBtn) { $script:InstallBtn.Enabled = (-not $script:Busy) -and (-not $script:Ffmpeg) }
}

function Reload-Accounts([string]$SelectId) {
    $script:Accounts = @(Get-Accounts $script:AppRoot)
    $script:AccountList.Items.Clear()
    if ($script:Accounts.Count -eq 0) {
        [void]$script:AccountList.Items.Add((S "no_account"))
        $script:AccountList.SelectedIndex = 0
        return
    }
    $pick = 0
    if (-not $SelectId) { $SelectId = Get-ActiveAccountId $script:AppRoot }
    for ($i = 0; $i -lt $script:Accounts.Count; $i++) {
        [void]$script:AccountList.Items.Add((Get-AccountLabel $script:Accounts[$i]))
        if ($script:Accounts[$i].channelId -eq $SelectId) { $pick = $i }
    }
    $script:AccountList.SelectedIndex = $pick
}

function Run-Preflight {
    $checks = New-Object System.Collections.Generic.List[object]
    function Add-Check([string]$Name, [string]$Result, [string]$Detail) {
        $checks.Add([pscustomobject]@{ Name = $Name; Result = $Result; Detail = $Detail })
    }
    $os = [Environment]::OSVersion.Version
    Add-Check (S "check_os") "Pass" ((S "os_ok") -f $os.ToString())
    Add-Check (S "check_shell") "Pass" ((S "shell_ok") -f $PSVersionTable.PSVersion.ToString())
    $script:Ffmpeg = Find-Tool "ffmpeg"
    $script:Ffprobe = Find-Tool "ffprobe"
    if ($script:Ffmpeg -and $script:Ffprobe) {
        Add-Check (S "check_ffmpeg") "Pass" ((S "ffmpeg_detail_ok") -f $script:Ffmpeg)
    } else {
        $script:Ffmpeg = $null
        Add-Check (S "check_ffmpeg") "Fail" (S "ffmpeg_detail_bad")
    }
    $script:Client = Get-OAuthClient $script:AppRoot
    if ($script:Client) { Add-Check (S "check_client") "Pass" (S "client_detail_ok") }
    else { Add-Check (S "check_client") "Warn" (S "client_detail_bad") }
    $count = @(Get-Accounts $script:AppRoot).Count
    if ($count -gt 0) { Add-Check (S "check_account") "Pass" ((S "account_detail_ok") -f $count) }
    else { Add-Check (S "check_account") "Warn" (S "account_detail_bad") }
    $free = Get-FreeBytes $script:AppRoot
    $freeText = Format-ByteSize $free
    if ($free -lt 200MB) { Add-Check (S "check_disk") "Fail" ((S "disk_bad") -f $freeText) }
    elseif ($free -lt 1GB) { Add-Check (S "check_disk") "Warn" ((S "disk_low") -f $freeText) }
    else { Add-Check (S "check_disk") "Pass" ((S "disk_ok") -f $freeText) }
    $probe = Join-Path $script:AppRoot ".preflight-write"
    try {
        [IO.File]::WriteAllText($probe, "ok")
        Remove-Item -LiteralPath $probe -Force
        Add-Check (S "check_write") "Pass" (S "write_ok")
    } catch {
        Add-Check (S "check_write") "Fail" (S "write_bad")
    }
    if (Test-GoogleReachable) { Add-Check (S "check_net") "Pass" (S "net_ok") }
    else { Add-Check (S "check_net") "Warn" (S "net_bad") }

    $fails = @($checks | Where-Object { $_.Result -eq "Fail" })
    $warns = @($checks | Where-Object { $_.Result -eq "Warn" })
    if ($fails.Count -gt 0) {
        foreach ($c in ($fails + $warns)) { Write-Log ("Preflight {0} - {1} - {2}" -f $c.Result, $c.Name, $c.Detail) }
        Set-Banner ((S "preflight_fail") -f $fails[0].Name) "bad"
    } elseif ($warns.Count -gt 0) {
        foreach ($c in $warns) { Write-Log ("Preflight {0} - {1} - {2}" -f $c.Result, $c.Name, $c.Detail) }
        Set-Banner ((S "preflight_warn") -f $warns[0].Detail, $checks.Count) "warn"
    } else {
        Write-Log ((S "preflight_ok") -f $checks.Count)
        Set-Banner ((S "preflight_ok") -f $checks.Count) "ok"
    }
    Update-Actions
}

function Set-LogOpen([bool]$Open) {
    $script:LogOpen = $Open
    $width = $script:MainW
    if ($Open) { $width += $script:LogW }
    $script:Form.ClientSize = New-Object Drawing.Size($width, $script:MainH)
    $script:LogPanel.Visible = $Open
    if ($Open) {
        $script:LogPanel.SetBounds($script:MainW, 0, $script:LogW, $script:MainH)
        $script:ActivityBtn.Text = S "hide_activity"
    } else {
        $script:ActivityBtn.Text = S "activity"
    }
}

function Start-Bg([hashtable]$Job) {
    if ($script:Busy) { return }
    $script:Busy = $true
    $script:Cancel = New-Object System.Threading.CancellationTokenSource
    $script:Progress.Percent = 0
    $script:Progress.Label = S "busy"
    $script:Progress.Prefix = ""
    $script:Bar.Visible = $true
    $script:Bar.Value = 0
    $script:BarText.Text = S "busy"
    Update-Actions
    $ps = [powershell]::Create()
    $rs = [runspacefactory]::CreateRunspace()
    $rs.Open()
    $ps.Runspace = $rs
    [void]$ps.AddScript($script:WorkerText)
    [void]$ps.AddArgument($script:AppRoot)
    [void]$ps.AddArgument($Job)
    [void]$ps.AddArgument($script:Bus)
    [void]$ps.AddArgument($script:Gate)
    [void]$ps.AddArgument($script:Cancel.Token)
    [void]$ps.AddArgument($script:ProcSlot)
    [void]$ps.AddArgument($script:Progress)
    $script:WorkerPs = $ps
    $script:WorkerRs = $rs
    $script:WorkerHandle = $ps.BeginInvoke()
}

function Pop-Bus {
    # Do not wrap List[object] in @(). That cast throws "Argument types do not match" on this PowerShell and was closing the window.
    $batch = New-Object System.Collections.ArrayList
    [System.Threading.Monitor]::Enter($script:Gate)
    try {
        for ($i = 0; $i -lt $script:Bus.Count; $i++) {
            [void]$batch.Add($script:Bus[$i])
        }
        $script:Bus.Clear()
    } finally {
        [System.Threading.Monitor]::Exit($script:Gate)
    }
    foreach ($msg in $batch) {
        switch ($msg.Kind) {
            "log" { Write-Log $msg.Text }
            "accounts" { Reload-Accounts $msg.Extra; Run-Preflight }
            "preview" {
                $script:Preview = $msg.Extra
                $script:WatchUrl = ""
                Update-Summary
                Write-Log ((S "preview_ready") -f (Format-ByteSize $msg.Extra.Size), $msg.Extra.Video)
            }
            "done" {
                $script:WatchUrl = $msg.Text
                $script:Summary.Text = $msg.Text
                Write-Log (S "processing")
            }
            "error" {
                Write-Log $msg.Text
                if ($msg.Extra) { Write-Log $msg.Extra }
                try {
                    [IO.File]::WriteAllText((Join-Path $script:AppRoot "last-error.txt"), ($msg.Text + "`r`n" + $msg.Extra), [Text.UTF8Encoding]::new($false))
                } catch { }
                [Windows.Forms.MessageBox]::Show($msg.Text, (S "error_title"), "OK", "Error") | Out-Null
            }
            "preflight" { Run-Preflight }
            "busy" {
                if ($msg.Text -eq "0") {
                    $script:Busy = $false
                    $script:Bar.Visible = $false
                    Update-Actions
                }
            }
        }
    }
    if ($script:Busy -and $script:Progress.Percent -ge 0) {
        $pct = [int]$script:Progress.Percent
        if ($pct -lt 0) { $pct = 0 }
        if ($pct -gt 100) { $pct = 100 }
        $script:Bar.Value = $pct
        if ($script:Progress.Label) { $script:BarText.Text = [string]$script:Progress.Label }
    }
    if ($script:WorkerHandle -and $script:WorkerHandle.IsCompleted -and -not $script:Busy) {
        try { $null = $script:WorkerPs.EndInvoke($script:WorkerHandle) } catch { Write-Log $_.Exception.Message }
        $script:WorkerPs.Dispose()
        $script:WorkerRs.Dispose()
        $script:WorkerHandle = $null
    }
}

function New-Btn([string]$Label, [int]$X, [int]$Y, [int]$W, [bool]$Primary) {
    $b = New-Object Windows.Forms.Button
    $b.Text = $Label
    $b.Font = $(if ($Primary) { $FontB } else { $Font })
    $b.FlatStyle = "Flat"
    $b.FlatAppearance.BorderSize = 0
    $b.Location = New-Object Drawing.Point($X, $Y)
    $b.Size = New-Object Drawing.Size($W, 34)
    if ($Primary) {
        $b.BackColor = $Accent
        $b.ForeColor = [Drawing.Color]::FromArgb(24, 20, 12)
    } else {
        $b.BackColor = $Btn
        $b.ForeColor = $Text
    }
    return $b
}

$script:Form = New-Object Windows.Forms.Form
$form = $script:Form
$form.Text = "BlankCast"
$form.FormBorderStyle = "FixedSingle"
$form.MaximizeBox = $false
$form.StartPosition = "CenterScreen"
$form.BackColor = $Bg
$form.ForeColor = $Text
$form.Font = $Font
$form.ClientSize = New-Object Drawing.Size($script:MainW, $script:MainH)

$main = New-Object Windows.Forms.Panel
$main.SetBounds(0, 0, $script:MainW, $script:MainH)
$main.BackColor = $Bg
$form.Controls.Add($main)

$script:LogPanel = New-Object Windows.Forms.Panel
$script:LogPanel.BackColor = $Field
$script:LogPanel.Visible = $false
$form.Controls.Add($script:LogPanel)

$scroll = New-Object Windows.Forms.Panel
$scroll.AutoScroll = $true
$scroll.SetBounds(0, 0, $script:MainW, ($script:MainH - 104))
$scroll.BackColor = $Bg
$main.Controls.Add($scroll)
$content = New-Object Windows.Forms.Panel
$content.Location = New-Object Drawing.Point(0, 0)
$content.Size = New-Object Drawing.Size(700, 1280)
$content.BackColor = $Bg
$scroll.Controls.Add($content)

function New-Lbl([string]$Caption, [object]$FontUse, $Color) {
    $l = New-Object Windows.Forms.Label
    $l.Text = $Caption
    $l.Font = $FontUse
    $l.ForeColor = $Color
    $content.Controls.Add($l)
    return $l
}

$script:TitleLbl = New-Lbl "BlankCast" (New-Object Drawing.Font("Segoe UI", 18, [Drawing.FontStyle]::Bold)) $Text
$script:SubLbl = New-Lbl (S "subtitle") $Font $Muted
$script:ViewsLbl = New-Lbl (S "views_note") $FontS $Muted
$script:HeadAccount = New-Lbl (S "account") $FontB $Text
$script:AccountList = New-Object Windows.Forms.ComboBox
$script:AccountList.DropDownStyle = "DropDownList"
$script:AccountList.Font = $Font
$script:AccountList.BackColor = $Field
$script:AccountList.ForeColor = $Text
$content.Controls.Add($script:AccountList)
$script:AddBtn = New-Btn (S "add_account") 0 0 150 $false
$script:RemoveBtn = New-Btn (S "remove_account") 0 0 140 $false
$content.Controls.Add($script:AddBtn)
$content.Controls.Add($script:RemoveBtn)
$script:AccountHint = New-Lbl (S "account_hint") $FontS $Muted
$script:BlankLink = New-Object Windows.Forms.LinkLabel
$script:BlankLink.Text = S "blank_link"
$script:BlankLink.Font = $FontS
$script:BlankLink.LinkColor = $Accent
$script:BlankLink.ActiveLinkColor = $Text
$script:BlankLink.LinkBehavior = "HoverUnderline"
$script:BlankLink.LinkArea = New-Object Windows.Forms.LinkArea(0, $script:BlankLink.Text.Length)
$content.Controls.Add($script:BlankLink)

$script:HeadFormat = New-Lbl (S "format") $FontB $Text
$script:VideoRadio = New-Object Windows.Forms.RadioButton
$script:VideoRadio.Text = S "format_video"
$script:VideoRadio.ForeColor = $Text
$script:VideoRadio.BackColor = $Bg
$script:VideoRadio.Font = $Font
$script:VideoRadio.Checked = $true
$content.Controls.Add($script:VideoRadio)
$script:ShortRadio = New-Object Windows.Forms.RadioButton
$script:ShortRadio.Text = S "format_short"
$script:ShortRadio.ForeColor = $Text
$script:ShortRadio.BackColor = $Bg
$script:ShortRadio.Font = $Font
$content.Controls.Add($script:ShortRadio)
$script:FormatNote = New-Lbl (S "video_note") $FontS $Muted
$script:TrimBox = New-Object Windows.Forms.CheckBox
$script:TrimBox.Text = S "trim_short"
$script:TrimBox.ForeColor = $Text
$script:TrimBox.BackColor = $Bg
$script:TrimBox.Font = $Font
$script:TrimBox.Enabled = $false
$script:TrimBox.Visible = $false
$content.Controls.Add($script:TrimBox)

$script:HeadFiles = New-Lbl (S "files") $FontB $Text
$script:AudioLbl = New-Lbl (S "audio") $Font $Text
$script:AudioBox = New-Object Windows.Forms.TextBox
$script:AudioBox.ReadOnly = $true
$script:AudioBox.Font = $FontS
$script:AudioBox.BackColor = $Field
$script:AudioBox.ForeColor = $Text
$script:AudioBox.BorderStyle = "FixedSingle"
$content.Controls.Add($script:AudioBox)
$audioBtn = New-Btn (S "browse") 0 0 120 $false
$content.Controls.Add($audioBtn)
$script:ImageLbl = New-Lbl (S "image") $Font $Text
$script:ImageBox = New-Object Windows.Forms.TextBox
$script:ImageBox.ReadOnly = $true
$script:ImageBox.Font = $FontS
$script:ImageBox.BackColor = $Field
$script:ImageBox.ForeColor = $Text
$script:ImageBox.BorderStyle = "FixedSingle"
$content.Controls.Add($script:ImageBox)
$imageBtn = New-Btn (S "browse") 0 0 120 $false
$content.Controls.Add($imageBtn)

$script:HeadChapters = New-Lbl (S "chapters") $FontB $Text
$loadBtn = New-Btn (S "load_chapters") 0 0 140 $false
$content.Controls.Add($loadBtn)
$script:ChapterHint = New-Lbl (S "chapters_hint") $FontS $Muted
$script:ChapterBox = New-Object Windows.Forms.TextBox
$script:ChapterBox.Multiline = $true
$script:ChapterBox.ScrollBars = "Vertical"
$script:ChapterBox.Font = $FontM
$script:ChapterBox.BackColor = $Field
$script:ChapterBox.ForeColor = $Text
$script:ChapterBox.BorderStyle = "FixedSingle"
$script:ChapterBox.AcceptsReturn = $true
$content.Controls.Add($script:ChapterBox)
$script:ChapterStatus = New-Lbl (S "chapter_none") $FontS $Muted

$script:HeadPrivacy = New-Lbl (S "privacy") $FontB $Text
$script:PrivacyList = New-Object Windows.Forms.ComboBox
$script:PrivacyList.DropDownStyle = "DropDownList"
$script:PrivacyList.Font = $Font
$script:PrivacyList.BackColor = $Field
$script:PrivacyList.ForeColor = $Text
[void]$script:PrivacyList.Items.Add((S "privacy_public"))
[void]$script:PrivacyList.Items.Add((S "privacy_unlisted"))
[void]$script:PrivacyList.Items.Add((S "privacy_private"))
$script:PrivacyList.SelectedIndex = 0
$content.Controls.Add($script:PrivacyList)
$script:PrivHint = New-Lbl (S "public_hint") $FontS $Muted
$script:KidsBox = New-Object Windows.Forms.CheckBox
$script:KidsBox.Text = S "kids"
$script:KidsBox.ForeColor = $Text
$script:KidsBox.BackColor = $Bg
$content.Controls.Add($script:KidsBox)
$script:SynthBox = New-Object Windows.Forms.CheckBox
$script:SynthBox.Text = S "synthetic"
$script:SynthBox.ForeColor = $Text
$script:SynthBox.BackColor = $Bg
$content.Controls.Add($script:SynthBox)
$script:NotifyBox = New-Object Windows.Forms.CheckBox
$script:NotifyBox.Text = S "notify"
$script:NotifyBox.ForeColor = $Text
$script:NotifyBox.BackColor = $Bg
$script:NotifyBox.Checked = $true
$content.Controls.Add($script:NotifyBox)
$script:Summary = New-Object Windows.Forms.LinkLabel
$script:Summary.Text = S "summary_empty"
$script:Summary.Font = $Font
$script:Summary.ForeColor = $Text
$script:Summary.LinkColor = $Accent
$script:Summary.ActiveLinkColor = $Text
$script:Summary.LinkBehavior = "HoverUnderline"
$script:Summary.LinkArea = New-Object Windows.Forms.LinkArea(0, 0)
$content.Controls.Add($script:Summary)

function Update-Layout {
    $y = 10
    $script:TitleLbl.SetBounds(16, $y, 660, 34); $y += 36
    $script:SubLbl.SetBounds(16, $y, 668, 22); $y += 24
    $script:ViewsLbl.SetBounds(16, $y, 668, 20); $y += 32
    $script:HeadAccount.SetBounds(16, $y, 668, 24); $y += 28
    $script:AccountList.SetBounds(16, $y, 330, 28)
    $script:AddBtn.SetBounds(356, ($y - 3), 160, 34)
    $script:RemoveBtn.SetBounds(524, ($y - 3), 150, 34)
    $y += 40
    $script:AccountHint.SetBounds(16, $y, 668, 20); $y += 22
    $script:BlankLink.SetBounds(16, $y, 668, 20); $y += 34

    $script:HeadFormat.SetBounds(16, $y, 668, 24); $y += 28
    $script:VideoRadio.SetBounds(16, $y, 300, 26)
    $script:ShortRadio.SetBounds(330, $y, 300, 26)
    $y += 30
    $short = (Get-FormatName) -eq "short"
    $script:TrimBox.Visible = $short
    if ($short) {
        $script:FormatNote.Text = S "short_note"
        $script:FormatNote.SetBounds(16, $y, 668, 36); $y += 38
        $script:TrimBox.SetBounds(16, $y, 668, 24); $y += 32
    } else {
        $script:FormatNote.Text = S "video_note"
        $script:FormatNote.SetBounds(16, $y, 668, 20); $y += 28
    }

    $script:HeadFiles.SetBounds(16, $y, 668, 24); $y += 28
    $script:AudioLbl.SetBounds(16, ($y + 2), 70, 24)
    $script:AudioBox.SetBounds(88, $y, 460, 26)
    $audioBtn.SetBounds(556, ($y - 4), 120, 34)
    $y += 40
    $script:ImageLbl.SetBounds(16, ($y + 2), 70, 24)
    $script:ImageBox.SetBounds(88, $y, 460, 26)
    $imageBtn.SetBounds(556, ($y - 4), 120, 34)
    $y += 44

    $script:HeadChapters.SetBounds(16, $y, 400, 24)
    $loadBtn.SetBounds(544, ($y - 4), 140, 32)
    $y += 28
    $script:ChapterHint.SetBounds(16, $y, 668, 36); $y += 40
    $script:ChapterBox.SetBounds(16, $y, 668, 96); $y += 102
    $script:ChapterStatus.SetBounds(16, $y, 668, 32); $y += 38

    $script:HeadPrivacy.SetBounds(16, $y, 668, 24); $y += 28
    $script:PrivacyList.SetBounds(16, $y, 200, 28)
    $script:PrivHint.SetBounds(228, ($y + 2), 450, 36)
    $y += 42
    $script:KidsBox.SetBounds(16, $y, 668, 22); $y += 24
    $script:SynthBox.SetBounds(16, $y, 668, 22); $y += 24
    $script:NotifyBox.SetBounds(16, $y, 668, 22); $y += 30
    $script:Summary.SetBounds(16, $y, 668, 36); $y += 42

    $content.Height = $y + 8
    $scroll.AutoScrollMinSize = New-Object Drawing.Size(0, ($y + 8))
}

$barHost = New-Object Windows.Forms.Panel
$barHost.SetBounds(0, ($script:MainH - 104), $script:MainW, 24)
$barHost.BackColor = $Bg
$main.Controls.Add($barHost)
$script:Bar = New-Object Windows.Forms.ProgressBar
$script:Bar.Location = New-Object Drawing.Point(16, 4)
$script:Bar.Size = New-Object Drawing.Size(420, 18)
$script:Bar.Visible = $false
$barHost.Controls.Add($script:Bar)
$script:BarText = New-Object Windows.Forms.Label
$script:BarText.Location = New-Object Drawing.Point(444, 2)
$script:BarText.Size = New-Object Drawing.Size(250, 22)
$script:BarText.ForeColor = $Muted
$script:BarText.Font = $FontS
$barHost.Controls.Add($script:BarText)

$btnHost = New-Object Windows.Forms.Panel
$btnHost.SetBounds(0, ($script:MainH - 80), $script:MainW, 44)
$btnHost.BackColor = $Bg
$main.Controls.Add($btnHost)
$script:ActivityBtn = New-Btn (S "activity") 8 5 84 $false
$folderBtn = New-Btn (S "folder") 98 5 118 $false
$langBtn = New-Btn (S "language") 222 5 84 $false
$script:PlayBtn = New-Btn (S "open_preview") 312 5 108 $false
$script:CancelBtn = New-Btn (S "cancel") 426 5 70 $false
$script:BuildBtn = New-Btn (S "build") 502 5 108 $false
$script:UploadBtn = New-Btn (S "upload") 616 5 96 $true
$btnHost.Controls.AddRange(@($script:ActivityBtn, $folderBtn, $langBtn, $script:PlayBtn, $script:CancelBtn, $script:BuildBtn, $script:UploadBtn))

$script:BannerHost = New-Object Windows.Forms.Panel
$script:BannerHost.SetBounds(0, ($script:MainH - 36), $script:MainW, 36)
$script:BannerHost.BackColor = $WarnBg
$main.Controls.Add($script:BannerHost)
$script:Banner = New-Object Windows.Forms.Label
$script:Banner.Dock = "Fill"
$script:Banner.TextAlign = "MiddleLeft"
$script:Banner.Padding = New-Object Windows.Forms.Padding(12, 0, 8, 0)
$script:Banner.Font = $FontS
$script:Banner.ForeColor = $WarnFg
$script:BannerHost.Controls.Add($script:Banner)

$logHead = New-Object Windows.Forms.Panel
$logHead.Dock = "Top"
$logHead.Height = 78
$logHead.BackColor = $Field
$script:LogPanel.Controls.Add($logHead)
$script:PreflightBtn = New-Btn (S "preflight_btn") 8 8 100 $false
$script:PreflightBtn.Height = 28
$clearBtn = New-Btn (S "clear_log") 114 8 70 $false
$clearBtn.Height = 28
$hideBtn = New-Btn (S "hide_activity") 190 8 70 $false
$hideBtn.Height = 28
$script:InstallBtn = New-Btn (S "install_ffmpeg") 8 42 160 $false
$script:InstallBtn.Height = 28
$logHead.Controls.AddRange(@($script:PreflightBtn, $clearBtn, $hideBtn, $script:InstallBtn))
$script:LogBox = New-Object Windows.Forms.TextBox
$script:LogBox.Multiline = $true
$script:LogBox.ReadOnly = $true
$script:LogBox.ScrollBars = "Vertical"
$script:LogBox.Dock = "Fill"
$script:LogBox.Font = $FontM
$script:LogBox.BackColor = $Field
$script:LogBox.ForeColor = [Drawing.Color]::FromArgb(186, 190, 170)
$script:LogBox.BorderStyle = "None"
$script:LogPanel.Controls.Add($script:LogBox)
$script:LogBox.BringToFront()

$script:AccountList.Add_SelectedIndexChanged({
    if ($script:Accounts.Count -eq 0) { return }
    $i = $script:AccountList.SelectedIndex
    if ($i -ge 0 -and $i -lt $script:Accounts.Count) {
        Set-ActiveAccountId $script:AppRoot $script:Accounts[$i].channelId
    }
    Update-Actions
})
$script:VideoRadio.Add_CheckedChanged({ Update-Layout; Update-Summary; Update-ChapterStatus; Update-Actions })
$script:ShortRadio.Add_CheckedChanged({ Update-Layout; Update-Summary; Update-ChapterStatus; Update-Actions })
$script:TrimBox.Add_CheckedChanged({ Update-Summary; Update-ChapterStatus; Update-Actions })
$script:ChapterBox.Add_TextChanged({ Update-ChapterStatus; Update-Actions })
$script:Summary.Add_LinkClicked({
    if ($script:WatchUrl) { Start-Process $script:WatchUrl }
})

$audioBtn.Add_Click({
    $dlg = New-Object Windows.Forms.OpenFileDialog
    $dlg.Filter = "Audio|*.mp3;*.wav;*.flac;*.m4a;*.aac;*.ogg;*.opus;*.wma|All|*.*"
    if ($dlg.ShowDialog() -ne "OK") { return }
    $script:AudioBox.Text = $dlg.FileName
    $script:AudioSeconds = -1
    try {
        if ($script:Ffprobe) { $script:AudioSeconds = Get-MediaDuration $script:Ffprobe $dlg.FileName }
    } catch {
        Write-Log $_.Exception.Message
    }
    $script:WatchUrl = ""
    Update-Summary
    Update-ChapterStatus
    Update-Actions
})
$imageBtn.Add_Click({
    $dlg = New-Object Windows.Forms.OpenFileDialog
    $dlg.Filter = "Image|*.png;*.jpg;*.jpeg;*.webp;*.bmp|All|*.*"
    if ($dlg.ShowDialog() -ne "OK") { return }
    $script:ImageBox.Text = $dlg.FileName
    $script:WatchUrl = ""
    Update-Summary
    Update-Actions
})
$loadBtn.Add_Click({
    $dlg = New-Object Windows.Forms.OpenFileDialog
    $dlg.Filter = "Text|*.txt|All|*.*"
    if ($dlg.ShowDialog() -ne "OK") { return }
    $script:ChapterBox.Text = [IO.File]::ReadAllText($dlg.FileName)
})
$script:BlankLink.Add_LinkClicked({
    [Windows.Forms.Clipboard]::SetText((Get-BlankChannelChar))
    Write-Log (S "copied_blank")
    [Windows.Forms.MessageBox]::Show((S "blank_help"), (S "blank_title"), "OK", "Information") | Out-Null
})
$script:AddBtn.Add_Click({
    if (-not $script:Client) {
        [Windows.Forms.MessageBox]::Show((S "client_steps"), (S "error_title"), "OK", "Information") | Out-Null
        Start-Process explorer.exe $script:AppRoot
        return
    }
    Start-Bg @{ Op = "auth"; Client = $script:Client }
})
$script:RemoveBtn.Add_Click({
    $i = $script:AccountList.SelectedIndex
    if ($i -lt 0 -or $i -ge $script:Accounts.Count) { return }
    $answer = [Windows.Forms.MessageBox]::Show((S "remove_confirm"), (S "remove_title"), "YesNo", "Warning")
    if ($answer -ne "Yes") { return }
    Remove-Account $script:AppRoot $script:Accounts[$i].channelId
    Reload-Accounts ""
    Run-Preflight
})
$script:BuildBtn.Add_Click({
    if (-not (Test-Path -LiteralPath $script:AudioBox.Text) -or -not (Test-Path -LiteralPath $script:ImageBox.Text)) {
        [Windows.Forms.MessageBox]::Show((S "need_files"), (S "error_title"), "OK", "Information") | Out-Null
        return
    }
    if ((Get-FormatName) -eq "short" -and $script:AudioSeconds -gt 180 -and -not $script:TrimBox.Checked) {
        [Windows.Forms.MessageBox]::Show((S "need_trim"), (S "error_title"), "OK", "Information") | Out-Null
        return
    }
    $work = Join-Path $script:AppRoot "work"
    Start-Bg @{
        Op = "mux"
        Ffmpeg = $script:Ffmpeg
        Image = $script:ImageBox.Text
        Audio = $script:AudioBox.Text
        OutFile = (Join-Path $work "preview.mp4")
        ThumbFile = (Join-Path $work "thumb.jpg")
        Format = (Get-FormatName)
        Trim = [bool]$script:TrimBox.Checked
        Duration = [double]$script:AudioSeconds
        AudioTicks = (Get-Item -LiteralPath $script:AudioBox.Text).LastWriteTimeUtc.Ticks
        ImageTicks = (Get-Item -LiteralPath $script:ImageBox.Text).LastWriteTimeUtc.Ticks
    }
})
$script:UploadBtn.Add_Click({
    if (-not (Test-PreviewFresh)) {
        [Windows.Forms.MessageBox]::Show((S "need_preview"), (S "error_title"), "OK", "Information") | Out-Null
        return
    }
    $parsed = Update-ChapterStatus
    if ($parsed.Errors.Count -gt 0) {
        [Windows.Forms.MessageBox]::Show((S "chapters_block"), (S "error_title"), "OK", "Information") | Out-Null
        return
    }
    $i = $script:AccountList.SelectedIndex
    $account = $script:Accounts[$i]
    $shape = S "shape_video"
    if ((Get-FormatName) -eq "short") { $shape = S "shape_short" }
    $privacy = @("public", "unlisted", "private")[$script:PrivacyList.SelectedIndex]
    $secs = $script:AudioSeconds
    if ((Get-FormatName) -eq "short" -and $script:TrimBox.Checked) { $secs = [math]::Min($secs, $script:ShortMaxSeconds) }
    $body = (S "confirm_body") -f (Get-AccountLabel $account), $shape, $privacy, (Format-Clock $secs), (Format-ByteSize $script:Preview.Size), $parsed.Items.Count
    $answer = [Windows.Forms.MessageBox]::Show($body, (S "upload_confirm_title"), "YesNo", "Question")
    if ($answer -ne "Yes") { return }
    Start-Bg @{
        Op = "upload"
        Account = $account
        Client = $script:Client
        File = $script:Preview.Video
        Thumb = $script:Preview.Thumb
        Privacy = $privacy
        Kids = [bool]$script:KidsBox.Checked
        Synthetic = [bool]$script:SynthBox.Checked
        Notify = [bool]$script:NotifyBox.Checked
        Description = [string]$parsed.Description
        Format = (Get-FormatName)
    }
})
$script:CancelBtn.Add_Click({
    if ($script:Cancel) { $script:Cancel.Cancel() }
    if ($script:ProcSlot.Proc -and -not $script:ProcSlot.Proc.HasExited) {
        try { $script:ProcSlot.Proc.Kill($true) } catch { try { $script:ProcSlot.Proc.Kill() } catch { } }
    }
    Write-Log (S "cancelled")
})
$script:PlayBtn.Add_Click({
    if (Test-PreviewFresh) { Start-Process $script:Preview.Video }
})
$script:ActivityBtn.Add_Click({ Set-LogOpen (-not $script:LogOpen) })
$hideBtn.Add_Click({ Set-LogOpen $false })
$script:PreflightBtn.Add_Click({ Run-Preflight })
$clearBtn.Add_Click({ $script:LogBox.Clear() })
$script:InstallBtn.Add_Click({ Start-Bg @{ Op = "winget" } })
$folderBtn.Add_Click({ Start-Process explorer.exe $script:AppRoot })
$langBtn.Add_Click({
    $pick = Choose-Language
    if (-not $pick -or $pick -eq $langCode) { return }
    [IO.File]::WriteAllText($langFile, $pick, [Text.UTF8Encoding]::new($false))
    $exe = (Get-Process -Id $PID).Path
    Start-Process -FilePath $exe -ArgumentList @("-NoProfile", "-STA", "-WindowStyle", "Hidden", "-File", $PSCommandPath)
    $form.Close()
})
$form.Add_FormClosing({
    if ($script:Busy -and $script:Cancel) { $script:Cancel.Cancel() }
    if ($script:ProcSlot.Proc -and -not $script:ProcSlot.Proc.HasExited) {
        try { $script:ProcSlot.Proc.Kill($true) } catch { }
    }
})

$timer = New-Object Windows.Forms.Timer
$timer.Interval = 120
$timer.Add_Tick({
    try { Pop-Bus } catch {
        if (-not $script:BusFault) {
            $script:BusFault = $true
            Write-Log $_.Exception.Message
        }
    }
})
$timer.Start()

Update-Layout
Reload-Accounts ""
Update-ChapterStatus
Update-Summary
Update-Actions
$form.Add_Shown({ Run-Preflight })
[void][Windows.Forms.Application]::Run($form)
