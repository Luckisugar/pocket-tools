function Show-KeyPopLanguagePicker {
    param($Strings)
    $form = New-Object System.Windows.Forms.Form
    $form.Text = $Strings.LangTitle
    $form.StartPosition = 'CenterScreen'
    $form.FormBorderStyle = 'FixedDialog'
    $form.MaximizeBox = $false
    $form.MinimizeBox = $false
    $form.ClientSize = New-Object System.Drawing.Size(380, 150)
    $form.BackColor = [System.Drawing.Color]::FromArgb(32, 32, 36)
    $form.ForeColor = [System.Drawing.Color]::FromArgb(230, 230, 235)
    $form.Font = New-Object System.Drawing.Font('Segoe UI', 9)

    $lbl = New-Object System.Windows.Forms.Label
    $lbl.Text = $Strings.LangPrompt
    $lbl.AutoSize = $false
    $lbl.Location = New-Object System.Drawing.Point(16, 16)
    $lbl.Size = New-Object System.Drawing.Size(348, 36)
    $form.Controls.Add($lbl)

    $cmb = New-Object System.Windows.Forms.ComboBox
    $cmb.DropDownStyle = 'DropDownList'
    $cmb.Location = New-Object System.Drawing.Point(16, 56)
    $cmb.Size = New-Object System.Drawing.Size(348, 28)
    [void]$cmb.Items.Add('en-US')
    [void]$cmb.Items.Add('pt-BR')
    $cmb.SelectedIndex = 0
    $form.Controls.Add($cmb)

    $btn = New-Object System.Windows.Forms.Button
    $btn.Text = $Strings.LangOk
    $btn.Location = New-Object System.Drawing.Point(268, 100)
    $btn.Size = New-Object System.Drawing.Size(96, 32)
    $btn.DialogResult = [System.Windows.Forms.DialogResult]::OK
    $form.Controls.Add($btn)
    $form.AcceptButton = $btn

    $result = $form.ShowDialog()
    $picked = 'en-US'
    if ($result -eq [System.Windows.Forms.DialogResult]::OK -and $cmb.SelectedItem) {
        $picked = [string]$cmb.SelectedItem
    }
    $form.Dispose()
    return $picked
}
