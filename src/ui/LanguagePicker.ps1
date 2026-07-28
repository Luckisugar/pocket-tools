function Get-YtToFileUiLanguagePath {
    param([string]$Root)
    Join-Path $Root 'ui-language.txt'
}

function Get-YtToFileSavedUiLanguage {
    param([string]$Root)
    $path = Get-YtToFileUiLanguagePath -Root $Root
    if (-not (Test-Path -LiteralPath $path)) { return $null }
    $raw = (Get-Content -LiteralPath $path -Raw -ErrorAction SilentlyContinue)
    if (-not $raw) { return $null }
    $tag = $raw.Trim()
    if ($tag -eq 'pt-BR' -or $tag -eq 'en-US') { return $tag }
    return $null
}

function Save-YtToFileUiLanguage {
    param(
        [string]$Root,
        [string]$UiLanguage
    )
    $path = Get-YtToFileUiLanguagePath -Root $Root
    Set-Content -LiteralPath $path -Value $UiLanguage.Trim() -Encoding UTF8
}

function Show-YtToFileLanguagePicker {
    param([string]$Root)

    Add-Type -AssemblyName System.Windows.Forms
    Add-Type -AssemblyName System.Drawing
    [System.Windows.Forms.Application]::EnableVisualStyles()

    $form = New-Object System.Windows.Forms.Form
    $form.Text = 'YTtoFile - Language / Idioma'
    $form.Size = New-Object System.Drawing.Size(420, 220)
    $form.StartPosition = 'CenterScreen'
    $form.FormBorderStyle = 'FixedDialog'
    $form.MaximizeBox = $false
    $form.MinimizeBox = $false
    $form.BackColor = [System.Drawing.Color]::FromArgb(30, 30, 34)
    $form.ForeColor = [System.Drawing.Color]::FromArgb(230, 230, 235)
    $form.Font = New-Object System.Drawing.Font('Segoe UI', 9)

    $lbl = New-Object System.Windows.Forms.Label
    $lbl.Text = "Choose UI language`nEscolha o idioma da interface"
    $lbl.Location = New-Object System.Drawing.Point(20, 20)
    $lbl.Size = New-Object System.Drawing.Size(360, 48)
    $lbl.TextAlign = 'MiddleCenter'
    $form.Controls.Add($lbl)

    $chosen = [ref]'en-US'

    $btnEn = New-Object System.Windows.Forms.Button
    $btnEn.Text = 'English (United States)'
    $btnEn.Location = New-Object System.Drawing.Point(50, 80)
    $btnEn.Size = New-Object System.Drawing.Size(300, 32)
    $btnEn.FlatStyle = 'Flat'
    $btnEn.BackColor = [System.Drawing.Color]::FromArgb(70, 130, 220)
    $btnEn.ForeColor = [System.Drawing.Color]::White
    $btnEn.Add_Click({
            $chosen.Value = 'en-US'
            $form.DialogResult = [System.Windows.Forms.DialogResult]::OK
            $form.Close()
        })
    $form.Controls.Add($btnEn)

    $btnPt = New-Object System.Windows.Forms.Button
    $btnPt.Text = 'Portugues (Brasil)'
    $btnPt.Location = New-Object System.Drawing.Point(50, 124)
    $btnPt.Size = New-Object System.Drawing.Size(300, 32)
    $btnPt.FlatStyle = 'Flat'
    $btnPt.BackColor = [System.Drawing.Color]::FromArgb(70, 160, 90)
    $btnPt.ForeColor = [System.Drawing.Color]::White
    $btnPt.Add_Click({
            $chosen.Value = 'pt-BR'
            $form.DialogResult = [System.Windows.Forms.DialogResult]::OK
            $form.Close()
        })
    $form.Controls.Add($btnPt)

    [void]$form.ShowDialog()
    $tag = $chosen.Value
    if ($tag -ne 'en-US' -and $tag -ne 'pt-BR') { $tag = 'en-US' }
    try { Save-YtToFileUiLanguage -Root $Root -UiLanguage $tag } catch { }
    return $tag
}

function Resolve-YtToFileUiLanguage {
    param(
        [string]$Root,
        [string]$Requested = ''
    )
    if ($Requested -eq 'en-US' -or $Requested -eq 'pt-BR') {
        try { Save-YtToFileUiLanguage -Root $Root -UiLanguage $Requested } catch { }
        return $Requested
    }
    $saved = Get-YtToFileSavedUiLanguage -Root $Root
    if ($saved) { return $saved }
    return (Show-YtToFileLanguagePicker -Root $Root)
}

function Import-YtToFileStringsFile {
    param([Parameter(Mandatory)][string]$Path)

    if (-not (Test-Path -LiteralPath $Path)) {
        throw "Strings file not found: $Path"
    }

    $cmd = Get-Command Import-PowerShellDataFile -ErrorAction SilentlyContinue
    if ($cmd) {
        try { return Import-PowerShellDataFile -LiteralPath $Path } catch { }
        try { return Import-PowerShellDataFile -Path $Path } catch { }
    }

    $tokens = $null
    $parseErrors = $null
    $ast = [System.Management.Automation.Language.Parser]::ParseFile(
        $Path,
        [ref]$tokens,
        [ref]$parseErrors
    )
    if ($parseErrors -and $parseErrors.Count -gt 0) {
        throw "Could not parse strings file '$Path': $($parseErrors[0].Message)"
    }
    $hashAst = $ast.Find({
            $args[0] -is [System.Management.Automation.Language.HashtableAst]
        }, $false)
    if (-not $hashAst) {
        throw "Strings file has no hashtable root: $Path"
    }
    return $hashAst.SafeGetValue()
}

function Expand-YtToFileUiString {
    <#
      Import-PowerShellDataFile leaves `n as literal backtick+n (not a real newline).
      That breaks MessageBox text (shows "Pronto.`n`n.file"). Expand here.
    #>
    param([string]$Text)
    if ($null -eq $Text) { return '' }
    $s = [string]$Text
    # backtick + n / r / t (char 0x60)
    $bt = [string][char]0x60
    $s = $s.Replace($bt + 'n', [Environment]::NewLine)
    $s = $s.Replace($bt + 'r', '')
    $s = $s.Replace($bt + 't', "`t")
    return $s
}

function Get-YtToFileStrings {
    param(
        [Parameter(Mandatory)][string]$Root,
        [Parameter(Mandatory)][string]$UiLanguage
    )
    $tag = $UiLanguage
    if ($tag -ne 'pt-BR') { $tag = 'en-US' }
    $path = Join-Path $Root ("src\i18n\{0}.psd1" -f $tag)
    if (-not (Test-Path -LiteralPath $path)) {
        $path = Join-Path $Root 'src\i18n\en-US.psd1'
    }
    $ht = Import-YtToFileStringsFile -Path $path
    # Normalize + expand escapes for MessageBox / multi-line UI
    $out = @{}
    foreach ($k in $ht.Keys) {
        $out[[string]$k] = Expand-YtToFileUiString -Text ([string]$ht[$k])
    }
    return $out
}
