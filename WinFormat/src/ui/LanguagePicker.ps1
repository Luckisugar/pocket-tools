function Expand-WinFormatUiString {
    param([string]$Text)
    if ($null -eq $Text) { return '' }
    return $Text.Replace('`n', [Environment]::NewLine)
}

function Get-WinFormatStrings {
    param(
        [Parameter(Mandatory)][string]$Root,
        [string]$UiLanguage = 'en-US'
    )
    $path = Join-Path $Root "src\i18n\$UiLanguage.psd1"
    if (-not (Test-Path -LiteralPath $path)) {
        $path = Join-Path $Root 'src\i18n\en-US.psd1'
    }
    $raw = Import-PowerShellDataFile -LiteralPath $path
    $ht = @{}
    foreach ($k in $raw.Keys) {
        $ht[$k] = Expand-WinFormatUiString -Text ([string]$raw[$k])
    }
    return $ht
}

function Resolve-WinFormatUiLanguage {
    param(
        [Parameter(Mandatory)][string]$Root,
        [string]$Requested = ''
    )
    $langFile = Join-Path $Root 'ui-language.txt'
    if ($Requested -and $Requested -in @('en-US', 'pt-BR')) {
        Set-Content -LiteralPath $langFile -Value $Requested -Encoding ASCII
        return $Requested
    }
    if (Test-Path -LiteralPath $langFile) {
        $saved = (Get-Content -LiteralPath $langFile -Raw).Trim()
        if ($saved -in @('en-US', 'pt-BR')) { return $saved }
    }
    # first run picker
    Add-Type -AssemblyName System.Windows.Forms
    Add-Type -AssemblyName System.Drawing
    $f = New-Object System.Windows.Forms.Form
    $f.Text = 'Language / Idioma'
    $f.FormBorderStyle = 'FixedDialog'
    $f.StartPosition = 'CenterScreen'
    $f.ClientSize = New-Object System.Drawing.Size(320, 140)
    $f.MaximizeBox = $false
    $f.MinimizeBox = $false
    $f.BackColor = [System.Drawing.Color]::FromArgb(30, 30, 34)
    $f.ForeColor = [System.Drawing.Color]::White

    $lbl = New-Object System.Windows.Forms.Label
    $lbl.Text = 'Choose UI language / Escolha o idioma'
    $lbl.AutoSize = $true
    $lbl.Location = New-Object System.Drawing.Point(20, 16)
    $f.Controls.Add($lbl)

    $btnEn = New-Object System.Windows.Forms.Button
    $btnEn.Text = 'English'
    $btnEn.Size = New-Object System.Drawing.Size(120, 36)
    $btnEn.Location = New-Object System.Drawing.Point(20, 60)
    $btnEn.DialogResult = [System.Windows.Forms.DialogResult]::OK
    $f.Controls.Add($btnEn)

    $btnPt = New-Object System.Windows.Forms.Button
    $btnPt.Text = 'Portugues (Brasil)'
    $btnPt.Size = New-Object System.Drawing.Size(140, 36)
    $btnPt.Location = New-Object System.Drawing.Point(150, 60)
    $btnPt.DialogResult = [System.Windows.Forms.DialogResult]::Yes
    $f.Controls.Add($btnPt)

    $f.AcceptButton = $btnEn
    $dr = $f.ShowDialog()
    $lang = if ($dr -eq [System.Windows.Forms.DialogResult]::Yes) { 'pt-BR' } else { 'en-US' }
    Set-Content -LiteralPath $langFile -Value $lang -Encoding ASCII
    return $lang
}
