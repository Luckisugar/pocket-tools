function Show-WbtLanguagePicker {
    $form = New-Object System.Windows.Forms.Form
    $form.Text = 'WinBootTruth - Language'
    $form.StartPosition = 'CenterScreen'
    $form.FormBorderStyle = 'FixedDialog'
    $form.MaximizeBox = $false
    $form.MinimizeBox = $false
    $form.ClientSize = New-Object System.Drawing.Size(360, 160)
    $form.BackColor = [System.Drawing.Color]::FromArgb(32, 32, 36)
    $form.ForeColor = [System.Drawing.Color]::FromArgb(230, 230, 235)
    $form.Font = New-Object System.Drawing.Font('Segoe UI', 9)

    $lbl = New-Object System.Windows.Forms.Label
    $lbl.Text = 'Choose UI language (saved in tool folder):'
    $lbl.AutoSize = $false
    $lbl.Location = New-Object System.Drawing.Point(16, 16)
    $lbl.Size = New-Object System.Drawing.Size(320, 28)
    $form.Controls.Add($lbl)

    $cmb = New-Object System.Windows.Forms.ComboBox
    $cmb.DropDownStyle = 'DropDownList'
    $cmb.Location = New-Object System.Drawing.Point(16, 52)
    $cmb.Size = New-Object System.Drawing.Size(320, 28)
    $cmb.Items.Add('en-US') | Out-Null
    $cmb.Items.Add('pt-BR') | Out-Null
    $cmb.SelectedIndex = 0
    $form.Controls.Add($cmb)

    $btn = New-Object System.Windows.Forms.Button
    $btn.Text = 'OK'
    $btn.Location = New-Object System.Drawing.Point(240, 100)
    $btn.Size = New-Object System.Drawing.Size(96, 32)
    $btn.DialogResult = [System.Windows.Forms.DialogResult]::OK
    $form.Controls.Add($btn)
    $form.AcceptButton = $btn

    $result = $form.ShowDialog()
    if ($result -eq [System.Windows.Forms.DialogResult]::OK) {
        return [string]$cmb.SelectedItem
    }
    return 'en-US'
}
