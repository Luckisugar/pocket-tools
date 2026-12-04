function Get-WinKBLangUiLanguagePath {
    param([string]$Root)
    Join-Path $Root 'ui-language.txt'
}

function Get-WinKBLangSavedUiLanguage {
    param([string]$Root)
    $path = Get-WinKBLangUiLanguagePath -Root $Root
    if (-not (Test-Path -LiteralPath $path)) { return $null }
    $raw = (Get-Content -LiteralPath $path -Raw -ErrorAction SilentlyContinue)
    if (-not $raw) { return $null }
    $tag = $raw.Trim()
    if ($tag -eq 'pt-BR' -or $tag -eq 'en-US') { return $tag }
    return $null
}

function Save-WinKBLangUiLanguage {
    param(
        [string]$Root,
        [string]$UiLanguage
    )
    $path = Get-WinKBLangUiLanguagePath -Root $Root
    Set-Content -LiteralPath $path -Value $UiLanguage.Trim() -Encoding UTF8
}

function Show-WinKBLangLanguagePicker {
    <#
      First-run UI language offer. Result saved in tool folder (clean uninstall).
      Returns 'en-US' or 'pt-BR'.
    #>
    param([string]$Root)

    Add-Type -AssemblyName System.Windows.Forms
    Add-Type -AssemblyName System.Drawing
    [System.Windows.Forms.Application]::EnableVisualStyles()

    $form = New-Object System.Windows.Forms.Form
    $form.Text = 'WinKBLang - Language / Idioma'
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
    try { Save-WinKBLangUiLanguage -Root $Root -UiLanguage $tag } catch { }
    return $tag
}

function Resolve-WinKBLangUiLanguage {
    param(
        [string]$Root,
        [string]$Requested = ''
    )
    # Explicit CLI param wins
    if ($Requested -eq 'en-US' -or $Requested -eq 'pt-BR') {
        try { Save-WinKBLangUiLanguage -Root $Root -UiLanguage $Requested } catch { }
        return $Requested
    }
    $saved = Get-WinKBLangSavedUiLanguage -Root $Root
    if ($saved) { return $saved }
    return (Show-WinKBLangLanguagePicker -Root $Root)
}
