# SunoFile - paste a Suno song link, save the audio on this PC.
# Delete this folder to uninstall. Songs live in .\songs unless you pick another folder.

param(
    [string]$Url = '',
    [string]$OutDir = '',
    [ValidateSet('mp3', 'm4a')]
    [string]$Format = 'mp3',
    [switch]$NonInteractive,
    [switch]$Force
)

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'SunoCore.ps1')

if ($NonInteractive) {
    if (-not $OutDir) { $OutDir = Get-SunoSongsDir }
    $links = @(Get-SunoLinkLines $Url)
    if ($links.Count -eq 0) {
        Write-Output 'FAIL empty'
        exit 1
    }
    $ok = 0
    $bad = 0
    foreach ($link in $links) {
        $found = Get-SunoClip -Url $link
        if (-not $found.Ok) {
            Write-Output ("FAIL {0} {1}" -f $found.Code, $found.Detail)
            $bad++
            continue
        }
        $c = $found.Clip
        Write-Output ("CLIP {0} | {1} | {2} | {3}" -f $c.Title, $c.Artist, $c.Duration, $c.Id)
        $saved = Save-SunoSong -Clip $c -OutDir $OutDir -Format $Format -Force:$Force -Log {
            param($code, $arg)
            Write-Host ("LOG {0} {1}" -f $code, $arg)
        }
        if (-not $saved.Ok) {
            Write-Output ("FAIL {0} {1}" -f $saved.Code, $saved.Detail)
            $bad++
            continue
        }
        Write-Output ("SAVED {0}" -f $saved.Path)
        $ok++
    }
    Write-Output ("DONE {0} {1}" -f $ok, $bad)
    if ($ok -eq 0) { exit 1 }
    exit 0
}

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

try {
    [System.Windows.Forms.Application]::SetHighDpiMode([System.Windows.Forms.HighDpiMode]::PerMonitorV2)
} catch { }
[System.Windows.Forms.Application]::EnableVisualStyles()
[System.Windows.Forms.Application]::SetCompatibleTextRenderingDefault($false)

$script:ui = @{}
$script:lang = 'en-US'
$script:clip = $null
$script:clips = @()
$script:busy = $false
$script:canRun = $false
$script:hasFfmpeg = $false
$script:logOpen = $false
$script:coverBmp = $null
$script:ps = $null
$script:rs = $null
$script:handle = $null
$script:queue = [System.Collections.Concurrent.ConcurrentQueue[object]]::new()

function Expand-UiText([string]$Text) {
    if ($null -eq $Text) { return '' }
    $bt = [string][char]0x60
    $s = [string]$Text
    $s = $s.Replace($bt + 'n', [Environment]::NewLine)
    $s = $s.Replace($bt + 't', "`t")
    return $s
}

function Import-Ui([string]$Code) {
    $path = Join-Path $script:SunoSrc ("i18n\{0}.psd1" -f $Code)
    if (-not (Test-Path -LiteralPath $path)) { $path = Join-Path $script:SunoSrc 'i18n\en-US.psd1' }
    $table = Import-PowerShellDataFile -LiteralPath $path
    foreach ($key in @($table.Keys)) {
        if ($table[$key] -is [string]) { $table[$key] = Expand-UiText $table[$key] }
    }
    return $table
}

function Read-LanguageFile {
    $path = Join-Path $script:SunoRoot 'ui-language.txt'
    if (-not (Test-Path -LiteralPath $path)) { return $null }
    $code = (Get-Content -LiteralPath $path -Raw).Trim()
    if ($code -in @('en-US', 'pt-BR')) { return $code }
    return $null
}

function Save-LanguageFile([string]$Code) {
    Set-Content -LiteralPath (Join-Path $script:SunoRoot 'ui-language.txt') -Value $Code -Encoding ascii
}

function T([string]$Key) {
    if ($script:ui.ContainsKey($Key) -and $script:ui[$Key]) { return [string]$script:ui[$Key] }
    return $Key
}

function ColorRgb([int]$R, [int]$G, [int]$B) {
    return [System.Drawing.Color]::FromArgb($R, $G, $B)
}

function Format-SongLength([double]$Seconds) {
    if ($Seconds -lt 1) { return '' }
    $total = [int][math]::Round($Seconds)
    return ('{0}:{1:00}' -f [int]($total / 60), ($total % 60))
}

function Write-Activity([string]$Message) {
    if ([string]::IsNullOrWhiteSpace($Message)) { return }
    $line = '[{0}] {1}' -f (Get-Date -Format 'HH:mm:ss'), $Message
    $script:logBox.AppendText($line + [Environment]::NewLine)
}

function Set-LastErrorText([string]$Text) {
    $path = Join-Path $script:SunoRoot 'last-error.txt'
    if ([string]::IsNullOrWhiteSpace($Text)) {
        if (Test-Path -LiteralPath $path) { Remove-Item -LiteralPath $path -Force }
        return
    }
    Set-Content -LiteralPath $path -Value $Text -Encoding utf8
}

function Set-Banner([string]$Text, [string]$Level) {
    $script:lblStatus.Text = $Text
    switch ($Level) {
        'ok' {
            $script:pnlStatus.BackColor = (ColorRgb 35 55 40)
            $script:lblStatus.ForeColor = (ColorRgb 170 220 180)
        }
        'warn' {
            $script:pnlStatus.BackColor = (ColorRgb 55 50 30)
            $script:lblStatus.ForeColor = (ColorRgb 230 200 120)
        }
        'err' {
            $script:pnlStatus.BackColor = (ColorRgb 55 35 35)
            $script:lblStatus.ForeColor = (ColorRgb 240 170 170)
        }
        default {
            $script:pnlStatus.BackColor = (ColorRgb 40 40 46)
            $script:lblStatus.ForeColor = (ColorRgb 230 230 235)
        }
    }
}

function Get-ErrText([string]$Code) {
    switch ($Code) {
        'empty' { return (T 'ErrEmpty') }
        'not_suno' { return (T 'ErrNotSuno') }
        'playlist' { return (T 'ErrPlaylist') }
        'no_song' { return (T 'ErrNoSong') }
        'not_ready' { return (T 'ErrNotReady') }
        'network' { return (T 'ErrNetwork') }
        'rights' { return (T 'ErrRights') }
        'bad_audio' { return (T 'ErrBadAudio') }
        'no_ffmpeg' { return (T 'ErrNoFfmpeg') }
        'ffmpeg' { return (T 'ErrFfmpeg') }
        'io' { return (T 'ErrIo') }
        'exists' { return (T 'ErrExists') }
        'no_winget' { return (T 'NoWinget') }
        default { return (T 'ErrGeneric') }
    }
}

function Format-LogCode([string]$Code, [string]$Arg) {
    switch ($Code) {
        'fetch' { return (T 'LogFetch') }
        'decrypt' { return (T 'LogDecrypt') }
        'convert' { return (T 'LogConvert') }
        'saved' { return ((T 'LogSaved') -f $Arg) }
        'skip' { return ((T 'LogSkip') -f $Arg) }
        default { return $Code }
    }
}

function Set-CoverImage([byte[]]$Bytes) {
    if ($script:coverBmp) {
        $script:coverBmp.Dispose()
        $script:coverBmp = $null
    }
    $script:pic.Image = $null
    if ($null -eq $Bytes -or $Bytes.Length -lt 32) { return }
    $ms = New-Object System.IO.MemoryStream(, $Bytes)
    try {
        $img = [System.Drawing.Image]::FromStream($ms)
        $bmp = New-Object System.Drawing.Bitmap $img
        $img.Dispose()
        $script:coverBmp = $bmp
        $script:pic.Image = $bmp
    } catch {
        $script:pic.Image = $null
    } finally {
        $ms.Dispose()
    }
}

function Update-BatchPreview {
    $items = @($script:clips)
    if ($items.Count -eq 0) {
        $script:lblPvTitle.Text = T 'PreviewEmpty'
        $script:lblPvMeta.Text = ''
        $script:lblPvTags.Text = ''
        Set-CoverImage $null
        return
    }
    $first = $items[0]
    if ($items.Count -eq 1) {
        $script:lblPvTitle.Text = $first.Title
        $len = Format-SongLength $first.Duration
        $who = if ($first.Artist) { $first.Artist } else { T 'NoArtist' }
        $script:lblPvMeta.Text = if ($len) { "$who  -  $len" } else { $who }
        $tags = [string]$first.Tags
        if ($tags.Length -gt 140) { $tags = $tags.Substring(0, 140).Trim() + '...' }
        $script:lblPvTags.Text = $tags
    } else {
        $script:lblPvTitle.Text = (T 'PreviewMany') -f $items.Count
        $names = @($items | ForEach-Object { [string]$_.Title } | Where-Object { $_ })
        $shown = @($names | Select-Object -First 3) -join ', '
        $extra = $names.Count - 3
        if ($extra -gt 0) { $shown = "$shown +$extra" }
        $script:lblPvMeta.Text = $shown
        $script:lblPvTags.Text = T 'PreviewManyHint'
    }
    Set-CoverImage $first.Cover
}

function Update-Chrome {
    $script:form.Text = '{0}  v{1}' -f (T 'AppTitle'), $script:SunoVersion
    $script:lblTitle.Text = T 'AppTitle'
    $script:lblCredit.Text = (T 'Credit') -f $script:SunoVersion
    $script:lblSub.Text = T 'AppSubtitle'
    $script:lblUrl.Text = T 'UrlLabel'
    $script:btnCheck.Text = T 'Check'
    $nSongs = @($script:clips).Count
    if ($nSongs -gt 1) { $script:btnSave.Text = (T 'SaveMany') -f $nSongs }
    else { $script:btnSave.Text = T 'Save' }
    $script:lblFormat.Text = T 'Format'
    $script:radMp3.Text = T 'Mp3'
    $script:radM4a.Text = T 'M4a'
    $script:lblFolder.Text = T 'Folder'
    $script:btnBrowse.Text = T 'Browse'
    $script:btnOpen.Text = T 'OpenFolder'
    $script:btnInstall.Text = T 'InstallFfmpeg'
    $script:lblFfmpeg.Text = T 'FfmpegHint'
    $script:btnPre.Text = T 'PreflightBtn'
    $script:btnClear.Text = T 'Clear'
    $script:btnLang.Text = T 'Language'
    $script:lblLog.Text = T 'LogTitle'
    $script:btnLog.Text = if ($script:logOpen) { T 'HideLog' } else { T 'ShowLog' }
    if (@($script:clips).Count -eq 0) {
        $script:lblPvTitle.Text = T 'PreviewEmpty'
        $script:lblPvMeta.Text = ''
        $script:lblPvTags.Text = ''
    } else {
        Update-BatchPreview
    }
}

function Update-UiState {
    $ready = $script:canRun -and -not $script:busy
    $script:btnCheck.Enabled = $ready
    $script:txtUrl.Enabled = -not $script:busy
    $script:btnBrowse.Enabled = -not $script:busy
    $script:btnPre.Enabled = -not $script:busy
    $script:btnInstall.Enabled = -not $script:busy
    $script:radMp3.Enabled = -not $script:busy
    $script:radM4a.Enabled = -not $script:busy
    $hasClip = @($script:clips).Count -gt 0
    $script:btnSave.Enabled = $ready -and $hasClip
    if ($script:btnSave.Enabled) {
        $script:btnSave.BackColor = (ColorRgb 70 130 220)
        $script:btnSave.ForeColor = [System.Drawing.Color]::White
    } else {
        $script:btnSave.BackColor = (ColorRgb 60 60 66)
        $script:btnSave.ForeColor = (ColorRgb 140 140 150)
    }
    if ($script:btnCheck.Enabled) {
        $script:btnCheck.BackColor = (ColorRgb 70 130 220)
        $script:btnCheck.ForeColor = [System.Drawing.Color]::White
    } else {
        $script:btnCheck.BackColor = (ColorRgb 60 60 66)
        $script:btnCheck.ForeColor = (ColorRgb 140 140 150)
    }
    $script:lblFfmpeg.Visible = -not $script:hasFfmpeg
    $script:btnInstall.Visible = -not $script:hasFfmpeg
}

function Set-LogOpen([bool]$Open) {
    $script:logOpen = $Open
    $script:logPanel.Visible = $Open
    if ($Open) {
        $script:form.ClientSize = New-Object System.Drawing.Size 1000, 720
        $script:btnLog.Text = T 'HideLog'
    } else {
        $script:form.ClientSize = New-Object System.Drawing.Size 640, 720
        $script:btnLog.Text = T 'ShowLog'
    }
}

function Apply-Preflight($Checks) {
    $fail = 0
    $warn = 0
    $script:hasFfmpeg = $false
    foreach ($check in @($Checks)) {
        if ($check.Level -eq 'Fail') { $fail++ }
        if ($check.Level -eq 'Warn') { $warn++ }
        if ($check.Name -eq 'ffmpeg' -and $check.Level -eq 'Pass') { $script:hasFfmpeg = $true }
    }
    $script:canRun = ($fail -eq 0)
    if ($fail -eq 0 -and $warn -eq 0) {
        Write-Activity ((T 'LogPreflightOk') -f @($Checks).Count)
        Set-Banner (T 'BannerReady') 'ok'
    } else {
        foreach ($check in @($Checks)) {
            if ($check.Level -eq 'Pass') { continue }
            $name = switch ($check.Name) {
                'pwsh' { T 'CheckPwsh' }
                'crypto' { T 'CheckCrypto' }
                'folder' { T 'CheckFolder' }
                'net' { T 'CheckNet' }
                'ffmpeg' { T 'CheckFfmpeg' }
                default { $check.Name }
            }
            $level = switch ($check.Level) {
                'Warn' { T 'Warn' }
                'Fail' { T 'Fail' }
                default { T 'Pass' }
            }
            $detailPattern = T $check.DetailKey
            $detail = if ($check.DetailArg) { $detailPattern -f $check.DetailArg } else { $detailPattern }
            Write-Activity ("{0}: {1} - {2}" -f $name, $level, $detail)
        }
        if ($fail -gt 0) {
            Write-Activity ((T 'LogPreflightFail') -f $fail)
            Set-Banner (T 'BannerFail') 'err'
        } else {
            Write-Activity ((T 'LogPreflightWarn') -f @($Checks).Count, $warn)
            Set-Banner (T 'BannerWarn') 'warn'
        }
    }
    if ($script:hasFfmpeg -and @($script:clips).Count -eq 0) { $script:radMp3.Checked = $true }
    if (-not $script:hasFfmpeg) { $script:radM4a.Checked = $true }
    Update-UiState
}

function Show-Fail([string]$Code, [string]$Detail) {
    $text = Get-ErrText $Code
    Write-Activity ((T 'LogFail') -f $text)
    if ($Detail) { Write-Activity ((T 'LogDetail') -f $Detail) }
    Set-Banner $text 'err'
    Set-LastErrorText ("{0}`r`n{1}" -f $text, $Detail)
}

function Start-SunoWork([string]$Mode, [hashtable]$Extra) {
    if ($script:ps) { return }
    $script:busy = $true
    Update-UiState
    $rs = [runspacefactory]::CreateRunspace()
    $rs.ApartmentState = 'MTA'
    $rs.Open()
    $rs.SessionStateProxy.SetVariable('Queue', $script:queue)
    $rs.SessionStateProxy.SetVariable('JobMode', $Mode)
    $rs.SessionStateProxy.SetVariable('JobSrc', $script:SunoSrc)
    $rs.SessionStateProxy.SetVariable('JobUrl', [string]$Extra.Url)
    $rs.SessionStateProxy.SetVariable('JobOut', [string]$Extra.Out)
    $rs.SessionStateProxy.SetVariable('JobFormat', [string]$Extra.Format)
    $forceBit = 0
    if ($Extra.Force) { $forceBit = 1 }
    $rs.SessionStateProxy.SetVariable('JobForce', $forceBit)
    $ps = [powershell]::Create()
    $ps.Runspace = $rs
    [void]$ps.AddScript($script:worker.ToString())
    $script:handle = $ps.BeginInvoke()
    $script:ps = $ps
    $script:rs = $rs
    $script:timer.Start()
}

function Stop-SunoWork {
    $script:timer.Stop()
    if ($script:ps) {
        try { $script:ps.EndInvoke($script:handle) } catch { }
        try { $script:ps.Dispose() } catch { }
    }
    if ($script:rs) {
        try { $script:rs.Dispose() } catch { }
    }
    $script:ps = $null
    $script:rs = $null
    $script:handle = $null
    $script:busy = $false
    Update-UiState
}

$script:worker = {
    . (Join-Path $JobSrc 'SunoCore.ps1')
    try {
        switch ($JobMode) {
            'preflight' {
                $checks = @(Invoke-SunoPreflight)
                $Queue.Enqueue([pscustomobject]@{ Kind = 'preflight'; Checks = $checks })
            }
            'check' {
                $links = @(Get-SunoLinkLines $JobUrl)
                if ($links.Count -eq 0) {
                    $Queue.Enqueue([pscustomobject]@{ Kind = 'fail'; Code = 'empty'; Detail = ''; Soft = $false })
                    return
                }
                $seenIds = @{}
                $index = 0
                foreach ($link in $links) {
                    $index++
                    $Queue.Enqueue([pscustomobject]@{ Kind = 'progress'; Index = $index; Total = $links.Count; Phase = 'check' })
                    $found = Get-SunoClip -Url $link
                    if (-not $found.Ok) {
                        $Queue.Enqueue([pscustomobject]@{ Kind = 'fail'; Code = [string]$found.Code; Detail = [string]$found.Detail; Url = [string]$link; Soft = $true })
                        continue
                    }
                    $c = $found.Clip
                    if ($seenIds.ContainsKey($c.Id)) { continue }
                    $seenIds[$c.Id] = $true
                    $cover = $null
                    if ($seenIds.Count -eq 1 -and $c.CoverUrl) {
                        $work = Join-Path $JobOut '.work'
                        New-Item -ItemType Directory -Force -Path $work | Out-Null
                        $jpg = Join-Path $work 'preview.jpg'
                        try {
                            Get-SunoBinary -Url $c.CoverUrl -Dest $jpg
                            $cover = [System.IO.File]::ReadAllBytes($jpg)
                        } catch {
                            $cover = $null
                        }
                    }
                    $Queue.Enqueue([pscustomobject]@{
                            Kind     = 'clip'
                            Id       = [string]$c.Id
                            Title    = [string]$c.Title
                            Artist   = [string]$c.Artist
                            Duration = [double]$c.Duration
                            Tags     = [string]$c.Tags
                            Model    = [string]$c.Model
                            PageUrl  = [string]$c.PageUrl
                            Cover    = $cover
                        })
                }
                $Queue.Enqueue([pscustomobject]@{ Kind = 'checkdone' })
            }
            'save' {
                $links = @(Get-SunoLinkLines $JobUrl)
                $seenIds = @{}
                $usedNames = @{}
                $index = 0
                $ok = 0
                $bad = 0
                foreach ($link in $links) {
                    $index++
                    $Queue.Enqueue([pscustomobject]@{ Kind = 'progress'; Index = $index; Total = $links.Count; Phase = 'save' })
                    $found = Get-SunoClip -Url $link
                    if (-not $found.Ok) {
                        $bad++
                        $Queue.Enqueue([pscustomobject]@{ Kind = 'fail'; Code = [string]$found.Code; Detail = [string]$found.Detail; Url = [string]$link; Soft = $true })
                        continue
                    }
                    $c = $found.Clip
                    if ($seenIds.ContainsKey($c.Id)) { continue }
                    $seenIds[$c.Id] = $true
                    $base = Get-SunoSafeName $c
                    $name = $base
                    $tryN = 2
                    while ($usedNames.ContainsKey($name.ToLower())) {
                        $name = "$base ($tryN)"
                        $tryN++
                    }
                    $usedNames[$name.ToLower()] = $true
                    $dest = Join-Path $JobOut ($name + '.' + $JobFormat)
                    if ((Test-Path -LiteralPath $dest) -and $JobForce -ne 1) {
                        $Queue.Enqueue([pscustomobject]@{ Kind = 'log'; Code = 'skip'; Arg = [string]$dest })
                        continue
                    }
                    $saved = Save-SunoSong -Clip $c -OutDir $JobOut -Format $JobFormat -BaseName $name -Force:($JobForce -eq 1) -Log {
                        param($code, $arg)
                        $Queue.Enqueue([pscustomobject]@{ Kind = 'log'; Code = [string]$code; Arg = [string]$arg })
                    }
                    if (-not $saved.Ok) {
                        $bad++
                        $Queue.Enqueue([pscustomobject]@{ Kind = 'fail'; Code = [string]$saved.Code; Detail = [string]$saved.Detail; Url = [string]$link; Soft = $true })
                        continue
                    }
                    $ok++
                    $Queue.Enqueue([pscustomobject]@{ Kind = 'saved'; Path = [string]$saved.Path; Quiet = $true })
                }
                $Queue.Enqueue([pscustomobject]@{ Kind = 'batchdone'; Ok = $ok; Bad = $bad })
            }
            'ffmpeg' {
                $inst = Install-SunoFfmpeg
                $Queue.Enqueue([pscustomobject]@{
                        Kind   = 'ffmpeg'
                        Ok     = [bool]$inst.Ok
                        Code   = [string]$inst.Code
                        Detail = [string]$inst.Detail
                        Path   = [string]$inst.Path
                    })
            }
        }
    } catch {
        $Queue.Enqueue([pscustomobject]@{ Kind = 'fail'; Code = 'generic'; Detail = $_.Exception.Message })
    }
}

function Show-LanguagePicker {
    $picked = 'en-US'
    $dialog = New-Object System.Windows.Forms.Form
    $dialog.Text = 'SunoFile'
    $dialog.ClientSize = New-Object System.Drawing.Size 380, 200
    $dialog.StartPosition = 'CenterScreen'
    $dialog.FormBorderStyle = 'FixedDialog'
    $dialog.MaximizeBox = $false
    $dialog.MinimizeBox = $false
    $dialog.BackColor = (ColorRgb 30 30 34)
    $dialog.ForeColor = (ColorRgb 230 230 235)
    $dialog.Font = New-Object System.Drawing.Font('Segoe UI', 10)
    $label = New-Object System.Windows.Forms.Label
    $label.Text = 'Pick a language'
    $label.AutoSize = $true
    $label.Font = New-Object System.Drawing.Font('Segoe UI', 14, [System.Drawing.FontStyle]::Bold)
    $label.Location = New-Object System.Drawing.Point 24, 24
    $en = New-Object System.Windows.Forms.Button
    $en.Text = 'English'
    $en.Location = New-Object System.Drawing.Point 24, 80
    $en.Size = New-Object System.Drawing.Size 160, 40
    $en.FlatStyle = 'Flat'
    $en.BackColor = (ColorRgb 70 130 220)
    $en.ForeColor = [System.Drawing.Color]::White
    $pt = New-Object System.Windows.Forms.Button
    $pt.Text = 'Portugues (Brasil)'
    $pt.Location = New-Object System.Drawing.Point 196, 80
    $pt.Size = New-Object System.Drawing.Size 160, 40
    $pt.FlatStyle = 'Flat'
    $pt.BackColor = (ColorRgb 40 40 46)
    $pt.ForeColor = (ColorRgb 230 230 235)
    $en.Add_Click({ $script:pickerChoice = 'en-US'; $dialog.Close() })
    $pt.Add_Click({ $script:pickerChoice = 'pt-BR'; $dialog.Close() })
    $dialog.Controls.AddRange(@($label, $en, $pt))
    $script:pickerChoice = $null
    [void]$dialog.ShowDialog()
    $dialog.Dispose()
    if ($script:pickerChoice) { $picked = $script:pickerChoice }
    return $picked
}

$savedLang = Read-LanguageFile
if (-not $savedLang) {
    $savedLang = Show-LanguagePicker
    Save-LanguageFile $savedLang
}
$script:lang = $savedLang
$script:ui = Import-Ui $script:lang

$bg = ColorRgb 30 30 34
$panelBg = ColorRgb 40 40 46
$fg = ColorRgb 230 230 235
$muted = ColorRgb 160 160 170
$inputBg = ColorRgb 50 50 56
$previewBg = ColorRgb 24 24 28

$script:form = New-Object System.Windows.Forms.Form
$form = $script:form
$form.StartPosition = 'CenterScreen'
$form.FormBorderStyle = 'FixedSingle'
$form.MaximizeBox = $false
$form.BackColor = $bg
$form.ForeColor = $fg
$form.Font = New-Object System.Drawing.Font('Segoe UI', 10)
$form.ClientSize = New-Object System.Drawing.Size 640, 720

$script:lblTitle = New-Object System.Windows.Forms.Label
$script:lblTitle.Font = New-Object System.Drawing.Font('Segoe UI', 18, [System.Drawing.FontStyle]::Bold)
$script:lblTitle.AutoSize = $true
$script:lblTitle.Location = New-Object System.Drawing.Point 20, 16

$script:lblCredit = New-Object System.Windows.Forms.Label
$script:lblCredit.ForeColor = $muted
$script:lblCredit.AutoSize = $true
$script:lblCredit.Location = New-Object System.Drawing.Point 150, 26

$script:lblSub = New-Object System.Windows.Forms.Label
$script:lblSub.ForeColor = $muted
$script:lblSub.Location = New-Object System.Drawing.Point 20, 56
$script:lblSub.Size = New-Object System.Drawing.Size 600, 40

$script:lblUrl = New-Object System.Windows.Forms.Label
$script:lblUrl.AutoSize = $true
$script:lblUrl.Location = New-Object System.Drawing.Point 20, 104

$script:txtUrl = New-Object System.Windows.Forms.TextBox
$script:txtUrl.Location = New-Object System.Drawing.Point 20, 128
$script:txtUrl.Size = New-Object System.Drawing.Size 470, 108
$script:txtUrl.Multiline = $true
$script:txtUrl.AcceptsReturn = $true
$script:txtUrl.AcceptsTab = $false
$script:txtUrl.ScrollBars = 'Vertical'
$script:txtUrl.WordWrap = $true
$script:txtUrl.BackColor = $inputBg
$script:txtUrl.ForeColor = $fg
$script:txtUrl.BorderStyle = 'FixedSingle'

$script:btnCheck = New-Object System.Windows.Forms.Button
$script:btnCheck.Location = New-Object System.Drawing.Point 502, 166
$script:btnCheck.Size = New-Object System.Drawing.Size 118, 32
$script:btnCheck.FlatStyle = 'Flat'
$script:btnCheck.FlatAppearance.BorderSize = 0

$script:pnlPreview = New-Object System.Windows.Forms.Panel
$script:pnlPreview.Location = New-Object System.Drawing.Point 20, 252
$script:pnlPreview.Size = New-Object System.Drawing.Size 600, 128
$script:pnlPreview.BackColor = $previewBg

$script:pic = New-Object System.Windows.Forms.PictureBox
$script:pic.Location = New-Object System.Drawing.Point 12, 16
$script:pic.Size = New-Object System.Drawing.Size 96, 96
$script:pic.SizeMode = 'Zoom'
$script:pic.BackColor = (ColorRgb 40 40 46)

$script:lblPvTitle = New-Object System.Windows.Forms.Label
$script:lblPvTitle.Location = New-Object System.Drawing.Point 122, 18
$script:lblPvTitle.Size = New-Object System.Drawing.Size 460, 28
$script:lblPvTitle.Font = New-Object System.Drawing.Font('Segoe UI', 12, [System.Drawing.FontStyle]::Bold)
$script:lblPvTitle.ForeColor = $fg

$script:lblPvMeta = New-Object System.Windows.Forms.Label
$script:lblPvMeta.Location = New-Object System.Drawing.Point 122, 50
$script:lblPvMeta.Size = New-Object System.Drawing.Size 460, 22
$script:lblPvMeta.ForeColor = $muted

$script:lblPvTags = New-Object System.Windows.Forms.Label
$script:lblPvTags.Location = New-Object System.Drawing.Point 122, 76
$script:lblPvTags.Size = New-Object System.Drawing.Size 460, 40
$script:lblPvTags.ForeColor = (ColorRgb 190 190 200)

$script:pnlPreview.Controls.AddRange(@($script:pic, $script:lblPvTitle, $script:lblPvMeta, $script:lblPvTags))

$script:lblFormat = New-Object System.Windows.Forms.Label
$script:lblFormat.AutoSize = $true
$script:lblFormat.Location = New-Object System.Drawing.Point 20, 394

$script:radMp3 = New-Object System.Windows.Forms.RadioButton
$script:radMp3.Location = New-Object System.Drawing.Point 20, 418
$script:radMp3.Size = New-Object System.Drawing.Size 280, 24
$script:radMp3.ForeColor = $fg
$script:radMp3.Checked = $true

$script:radM4a = New-Object System.Windows.Forms.RadioButton
$script:radM4a.Location = New-Object System.Drawing.Point 310, 418
$script:radM4a.Size = New-Object System.Drawing.Size 280, 24
$script:radM4a.ForeColor = $fg

$script:lblFfmpeg = New-Object System.Windows.Forms.Label
$script:lblFfmpeg.ForeColor = (ColorRgb 230 200 120)
$script:lblFfmpeg.Location = New-Object System.Drawing.Point 20, 446
$script:lblFfmpeg.Size = New-Object System.Drawing.Size 430, 36
$script:lblFfmpeg.Visible = $false

$script:btnInstall = New-Object System.Windows.Forms.Button
$script:btnInstall.Location = New-Object System.Drawing.Point 460, 448
$script:btnInstall.Size = New-Object System.Drawing.Size 160, 30
$script:btnInstall.FlatStyle = 'Flat'
$script:btnInstall.FlatAppearance.BorderSize = 0
$script:btnInstall.BackColor = $panelBg
$script:btnInstall.ForeColor = $fg
$script:btnInstall.Visible = $false

$script:lblFolder = New-Object System.Windows.Forms.Label
$script:lblFolder.AutoSize = $true
$script:lblFolder.Location = New-Object System.Drawing.Point 20, 492

$script:txtFolder = New-Object System.Windows.Forms.TextBox
$script:txtFolder.Location = New-Object System.Drawing.Point 20, 516
$script:txtFolder.Size = New-Object System.Drawing.Size 360, 28
$script:txtFolder.BackColor = $inputBg
$script:txtFolder.ForeColor = $fg
$script:txtFolder.BorderStyle = 'FixedSingle'
$script:txtFolder.Text = Get-SunoSongsDir

$script:btnBrowse = New-Object System.Windows.Forms.Button
$script:btnBrowse.Location = New-Object System.Drawing.Point 388, 514
$script:btnBrowse.Size = New-Object System.Drawing.Size 110, 30
$script:btnBrowse.FlatStyle = 'Flat'
$script:btnBrowse.FlatAppearance.BorderSize = 0
$script:btnBrowse.BackColor = $panelBg
$script:btnBrowse.ForeColor = $fg

$script:btnOpen = New-Object System.Windows.Forms.Button
$script:btnOpen.Location = New-Object System.Drawing.Point 506, 514
$script:btnOpen.Size = New-Object System.Drawing.Size 114, 30
$script:btnOpen.FlatStyle = 'Flat'
$script:btnOpen.FlatAppearance.BorderSize = 0
$script:btnOpen.BackColor = $panelBg
$script:btnOpen.ForeColor = $fg

$script:btnSave = New-Object System.Windows.Forms.Button
$script:btnSave.Location = New-Object System.Drawing.Point 20, 560
$script:btnSave.Size = New-Object System.Drawing.Size 200, 40
$script:btnSave.FlatStyle = 'Flat'
$script:btnSave.FlatAppearance.BorderSize = 0
$script:btnSave.Font = New-Object System.Drawing.Font('Segoe UI', 11, [System.Drawing.FontStyle]::Bold)

$script:pnlStatus = New-Object System.Windows.Forms.Panel
$script:pnlStatus.Location = New-Object System.Drawing.Point 20, 614
$script:pnlStatus.Size = New-Object System.Drawing.Size 600, 36
$script:pnlStatus.BackColor = $panelBg
$script:lblStatus = New-Object System.Windows.Forms.Label
$script:lblStatus.Dock = 'Fill'
$script:lblStatus.TextAlign = 'MiddleLeft'
$script:lblStatus.Padding = New-Object System.Windows.Forms.Padding 10, 0, 0, 0
$script:pnlStatus.Controls.Add($script:lblStatus)

$script:btnLog = New-Object System.Windows.Forms.Button
$script:btnLog.Location = New-Object System.Drawing.Point 20, 664
$script:btnLog.Size = New-Object System.Drawing.Size 120, 32
$script:btnLog.FlatStyle = 'Flat'
$script:btnLog.FlatAppearance.BorderSize = 0
$script:btnLog.BackColor = $panelBg
$script:btnLog.ForeColor = $fg

$script:btnPre = New-Object System.Windows.Forms.Button
$script:btnPre.Location = New-Object System.Drawing.Point 148, 664
$script:btnPre.Size = New-Object System.Drawing.Size 110, 32
$script:btnPre.FlatStyle = 'Flat'
$script:btnPre.FlatAppearance.BorderSize = 0
$script:btnPre.BackColor = $panelBg
$script:btnPre.ForeColor = $fg

$script:btnClear = New-Object System.Windows.Forms.Button
$script:btnClear.Location = New-Object System.Drawing.Point 266, 664
$script:btnClear.Size = New-Object System.Drawing.Size 90, 32
$script:btnClear.FlatStyle = 'Flat'
$script:btnClear.FlatAppearance.BorderSize = 0
$script:btnClear.BackColor = $panelBg
$script:btnClear.ForeColor = $fg

$script:btnLang = New-Object System.Windows.Forms.Button
$script:btnLang.Location = New-Object System.Drawing.Point 500, 664
$script:btnLang.Size = New-Object System.Drawing.Size 120, 32
$script:btnLang.FlatStyle = 'Flat'
$script:btnLang.FlatAppearance.BorderSize = 0
$script:btnLang.BackColor = $panelBg
$script:btnLang.ForeColor = $fg

$script:logPanel = New-Object System.Windows.Forms.Panel
$script:logPanel.Location = New-Object System.Drawing.Point 640, 0
$script:logPanel.Size = New-Object System.Drawing.Size 360, 720
$script:logPanel.BackColor = (ColorRgb 22 22 26)
$script:logPanel.Visible = $false
$script:lblLog = New-Object System.Windows.Forms.Label
$script:lblLog.Dock = 'Top'
$script:lblLog.Height = 36
$script:lblLog.TextAlign = 'MiddleLeft'
$script:lblLog.Padding = New-Object System.Windows.Forms.Padding 12, 0, 0, 0
$script:lblLog.Font = New-Object System.Drawing.Font('Segoe UI', 11, [System.Drawing.FontStyle]::Bold)
$script:logBox = New-Object System.Windows.Forms.TextBox
$script:logBox.Multiline = $true
$script:logBox.ReadOnly = $true
$script:logBox.ScrollBars = 'Vertical'
$script:logBox.Dock = 'Fill'
$script:logBox.BorderStyle = 'None'
$script:logBox.BackColor = (ColorRgb 22 22 26)
$script:logBox.ForeColor = (ColorRgb 210 210 215)
$script:logBox.Font = New-Object System.Drawing.Font('Consolas', 9)
$script:logPanel.Controls.Add($script:logBox)
$script:logPanel.Controls.Add($script:lblLog)

$form.Controls.AddRange(@(
        $script:lblTitle, $script:lblCredit, $script:lblSub,
        $script:lblUrl, $script:txtUrl, $script:btnCheck,
        $script:pnlPreview,
        $script:lblFormat, $script:radMp3, $script:radM4a,
        $script:lblFfmpeg, $script:btnInstall,
        $script:lblFolder, $script:txtFolder, $script:btnBrowse, $script:btnOpen,
        $script:btnSave, $script:pnlStatus,
        $script:btnLog, $script:btnPre, $script:btnClear, $script:btnLang,
        $script:logPanel
    ))

$langMenu = New-Object System.Windows.Forms.ContextMenuStrip
$langEn = $langMenu.Items.Add('English')
$langPt = $langMenu.Items.Add('Portugues (Brasil)')
$langEn.Add_Click({
        $script:lang = 'en-US'
        Save-LanguageFile 'en-US'
        $script:ui = Import-Ui 'en-US'
        Update-Chrome
    })
$langPt.Add_Click({
        $script:lang = 'pt-BR'
        Save-LanguageFile 'pt-BR'
        $script:ui = Import-Ui 'pt-BR'
        Update-Chrome
    })

$script:txtUrl.Add_TextChanged({
        if ($script:ignoreUrlChange) { return }
        $script:clip = $null
        $script:clips = @()
        Set-CoverImage $null
        Update-UiState
    })
$script:txtUrl.Add_KeyDown({
        if ($_.Control -and $_.KeyCode -eq [System.Windows.Forms.Keys]::Enter) {
            $_.SuppressKeyPress = $true
            if ($script:btnCheck.Enabled) { $script:btnCheck.PerformClick() }
        }
    })

$script:btnLog.Add_Click({ Set-LogOpen (-not $script:logOpen) })
$script:btnClear.Add_Click({
        $script:logBox.Clear()
        Write-Activity (T 'LogCleared')
    })
$script:btnLang.Add_Click({ $langMenu.Show($script:btnLang, 0, $script:btnLang.Height) })

$script:btnBrowse.Add_Click({
        $dlg = New-Object System.Windows.Forms.FolderBrowserDialog
        $dlg.Description = T 'BrowseTitle'
        if (Test-Path -LiteralPath $script:txtFolder.Text) { $dlg.SelectedPath = $script:txtFolder.Text }
        if ($dlg.ShowDialog() -eq [System.Windows.Forms.DialogResult]::OK) {
            $script:txtFolder.Text = $dlg.SelectedPath
            Set-SunoSongsDir $dlg.SelectedPath
        }
    })

$script:btnOpen.Add_Click({
        $dir = $script:txtFolder.Text.Trim()
        if (-not (Test-Path -LiteralPath $dir)) {
            New-Item -ItemType Directory -Force -Path $dir | Out-Null
        }
        Start-Process explorer.exe $dir
    })

$script:btnCheck.Add_Click({
        $link = $script:txtUrl.Text
        $count = @(Get-SunoLinkLines $link).Count
        if ($count -eq 0) {
            Set-Banner (T 'ErrEmpty') 'err'
            return
        }
        $script:clip = $null
        $script:clips = @()
        Set-CoverImage $null
        $script:lblPvTitle.Text = T 'BannerChecking'
        $script:lblPvMeta.Text = ''
        $script:lblPvTags.Text = ''
        Set-Banner (T 'BannerChecking') 'info'
        Write-Activity ((T 'LogCheck') -f $count)
        $out = $script:txtFolder.Text.Trim()
        if (-not $out) { $out = Get-SunoSongsDir }
        Start-SunoWork 'check' @{ Url = $link; Out = $out; Format = 'mp3'; Force = $false }
    })

$script:btnPre.Add_Click({
        Set-Banner (T 'BannerWorking') 'info'
        $out = $script:txtFolder.Text.Trim()
        if (-not $out) { $out = Get-SunoSongsDir }
        Start-SunoWork 'preflight' @{ Url = ''; Out = $out; Format = 'mp3'; Force = $false }
    })

$script:btnInstall.Add_Click({
        $ask = [System.Windows.Forms.MessageBox]::Show((T 'InstallAsk'), (T 'InstallTitle'), 'YesNo', 'Question')
        if ($ask -ne [System.Windows.Forms.DialogResult]::Yes) { return }
        Set-Banner (T 'BannerInstalling') 'info'
        Write-Activity (T 'LogInstall')
        Start-SunoWork 'ffmpeg' @{ Url = ''; Out = (Get-SunoSongsDir); Format = 'mp3'; Force = $false }
    })

$script:btnSave.Add_Click({
        $readyClips = @($script:clips)
        if ($readyClips.Count -eq 0) {
            Set-Banner (T 'BannerNeedCheck') 'warn'
            return
        }
        $fmt = if ($script:radM4a.Checked) { 'm4a' } else { 'mp3' }
        if ($fmt -eq 'mp3' -and -not (Find-SunoFfmpeg)) {
            $ask = [System.Windows.Forms.MessageBox]::Show((T 'InstallAsk'), (T 'InstallTitle'), 'YesNo', 'Question')
            if ($ask -eq [System.Windows.Forms.DialogResult]::Yes) {
                Set-Banner (T 'BannerInstalling') 'info'
                Write-Activity (T 'LogInstall')
                Start-SunoWork 'ffmpeg' @{ Url = ''; Out = (Get-SunoSongsDir); Format = 'mp3'; Force = $false }
            }
            return
        }
        $label = if ($fmt -eq 'mp3') { 'MP3' } else { 'M4A' }
        $folder = $script:txtFolder.Text.Trim()
        if (-not $folder) { $folder = Get-SunoSongsDir }
        if ($readyClips.Count -eq 1) {
            $one = $readyClips[0]
            $artist = if ($one.Artist) { $one.Artist } else { T 'NoArtist' }
            $confirmText = (T 'ConfirmBody') -f $one.Title, $artist, $label, $folder
        } else {
            $confirmText = (T 'ConfirmMany') -f $readyClips.Count, $label, $folder
        }
        $confirm = [System.Windows.Forms.MessageBox]::Show($confirmText, (T 'ConfirmTitle'), 'YesNo', 'Question')
        if ($confirm -ne [System.Windows.Forms.DialogResult]::Yes) { return }
        $existing = @()
        foreach ($one in $readyClips) {
            $leaf = Get-SunoSafeName $one
            $destGuess = Join-Path $folder ($leaf + '.' + $fmt)
            if (Test-Path -LiteralPath $destGuess) { $existing += $destGuess }
        }
        $force = $false
        if ($existing.Count -gt 0) {
            $overText = if ($readyClips.Count -eq 1) { (T 'OverwriteBody') -f $existing[0] } else { T 'OverwriteMany' }
            $over = [System.Windows.Forms.MessageBox]::Show($overText, (T 'OverwriteTitle'), 'YesNo', 'Warning')
            if ($readyClips.Count -eq 1 -and $over -ne [System.Windows.Forms.DialogResult]::Yes) { return }
            if ($over -eq [System.Windows.Forms.DialogResult]::Yes) { $force = $true }
        }
        Set-SunoSongsDir $folder
        Set-Banner ((T 'BannerSavingN') -f 1, $readyClips.Count) 'info'
        Start-SunoWork 'save' @{ Url = $script:txtUrl.Text; Out = $folder; Format = $fmt; Force = $force }
    })

$script:timer = New-Object System.Windows.Forms.Timer
$script:timer.Interval = 100
$script:timer.Add_Tick({
        try {
            $item = $null
            while ($script:queue.TryDequeue([ref]$item)) {
                switch ($item.Kind) {
                    'log' { Write-Activity (Format-LogCode $item.Code $item.Arg) }
                    'progress' {
                        if ($item.Phase -eq 'save') {
                            Set-Banner ((T 'BannerSavingN') -f $item.Index, $item.Total) 'info'
                            Write-Activity ((T 'LogBatch') -f $item.Index, $item.Total)
                        }
                    }
                    'fail' {
                        if ($item.Soft) {
                            $text = Get-ErrText $item.Code
                            Write-Activity ((T 'LogFail') -f $text)
                            if ($item.Url) { Write-Activity ([string]$item.Url) }
                            if ($item.Detail) { Write-Activity ([string]$item.Detail) }
                        } else {
                            Show-Fail $item.Code $item.Detail
                        }
                    }
                    'preflight' { Apply-Preflight $item.Checks }
                    'clip' {
                        if ($null -eq $item.Cover -and @($script:clips).Count -gt 0 -and $script:clips[0].Cover) {
                            $item | Add-Member -NotePropertyName Cover -NotePropertyValue $script:clips[0].Cover -Force
                        }
                        $script:clips = @($script:clips) + @($item)
                        $script:clip = $script:clips[0]
                        Update-BatchPreview
                        $len = Format-SongLength $item.Duration
                        $who = if ($item.Artist) { $item.Artist } else { T 'NoArtist' }
                        $shownLen = if ($len) { $len } else { '--' }
                        Write-Activity ((T 'LogFound') -f $item.Title, $who, $shownLen)
                        if ($item.Model) { Write-Activity ((T 'LogModel') -f $item.Model) }
                        Update-UiState
                    }
                    'checkdone' {
                        $n = @($script:clips).Count
                        if ($n -eq 0) {
                            Set-Banner (T 'ErrNoSong') 'err'
                        } elseif ($n -eq 1) {
                            $one = $script:clips[0]
                            $who = if ($one.Artist) { $one.Artist } else { T 'NoArtist' }
                            Set-Banner ("{0} - {1}" -f $one.Title, $who) 'ok'
                        } else {
                            Set-Banner ((T 'BannerReadyMany') -f $n) 'ok'
                        }
                        Set-LastErrorText ''
                        Update-UiState
                    }
                    'saved' {
                        Write-Activity ((T 'LogSaved') -f $item.Path)
                        if (-not $item.Quiet) {
                            Set-Banner (T 'BannerSaved') 'ok'
                            Set-LastErrorText ''
                            [System.Windows.Forms.MessageBox]::Show(((T 'DoneBody') -f $item.Path), (T 'DoneTitle'), 'OK', 'Information') | Out-Null
                        }
                    }
                    'batchdone' {
                        $summary = (T 'LogBatchDone') -f $item.Ok, $item.Bad
                        Write-Activity $summary
                        if ($item.Bad -gt 0 -and $item.Ok -eq 0) {
                            Set-Banner (T 'ErrGeneric') 'err'
                        } else {
                            Set-Banner (T 'BannerSaved') 'ok'
                        }
                        Set-LastErrorText ''
                        [System.Windows.Forms.MessageBox]::Show(((T 'DoneMany') -f $item.Ok, $item.Bad), (T 'DoneTitle'), 'OK', 'Information') | Out-Null
                        Update-UiState
                    }
                    'ffmpeg' {
                        if ($item.Ok) {
                            $script:hasFfmpeg = $true
                            $script:radMp3.Checked = $true
                            Write-Activity (T 'FfmpegInstalled')
                            Set-Banner (T 'FfmpegInstalled') 'ok'
                        } else {
                            $text = Get-ErrText $item.Code
                            Write-Activity ((T 'LogFail') -f $text)
                            if ($item.Detail) { Write-Activity $item.Detail }
                            Set-Banner (T 'FfmpegInstallFail') 'err'
                            Set-LastErrorText $item.Detail
                        }
                        Update-UiState
                    }
                }
            }
            if ($script:handle -and $script:handle.IsCompleted) {
                Stop-SunoWork
            }
        } catch {
            Write-Activity $_.Exception.Message
        }
    })

$form.Add_Shown({
        Set-Banner (T 'BannerWorking') 'info'
        Start-SunoWork 'preflight' @{ Url = ''; Out = (Get-SunoSongsDir); Format = 'mp3'; Force = $false }
    })

$form.Add_FormClosing({
        try { $script:timer.Stop() } catch { }
        if ($script:ps) {
            try { $script:ps.Stop() } catch { }
            try { $script:ps.Dispose() } catch { }
        }
        if ($script:rs) { try { $script:rs.Close() } catch { } }
        if ($script:coverBmp) { try { $script:coverBmp.Dispose() } catch { } }
    })

Update-Chrome
Update-UiState
Set-LogOpen $false
[void]$form.ShowDialog()
$form.Dispose()
