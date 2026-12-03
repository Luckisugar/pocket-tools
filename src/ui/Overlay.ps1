function Get-KeyPopScaleValue {
    param([string]$ScaleName)
    switch ($ScaleName) {
        'S' { return 0.82 }
        'L' { return 1.38 }
        default { return 1.0 }
    }
}

function Get-KeyPopUiFont {
    param([string]$ScaleName, [string]$Kind)
    if (-not $script:KeyPopFonts) {
        $script:KeyPopFonts = @{}
    }
    $key = '{0}|{1}' -f $ScaleName, $Kind
    if ($script:KeyPopFonts.ContainsKey($key)) {
        return $script:KeyPopFonts[$key]
    }
    $scale = Get-KeyPopScaleValue -ScaleName $ScaleName
    $size = if ($Kind -eq 'recent') { [single](11 * $scale) } else { [single](16 * $scale) }
    $style = if ($Kind -eq 'recent') { [System.Drawing.FontStyle]::Regular } else { [System.Drawing.FontStyle]::Bold }
    $font = New-Object System.Drawing.Font('Segoe UI', $size, $style, [System.Drawing.GraphicsUnit]::Point)
    $script:KeyPopFonts[$key] = $font
    return $font
}

function Get-KeyPopRoundPath {
    param([int]$X, [int]$Y, [int]$W, [int]$H, [int]$R)
    $path = New-Object System.Drawing.Drawing2D.GraphicsPath
    $d = $R * 2
    if ($d -gt $W) { $d = $W }
    if ($d -gt $H) { $d = $H }
    if ($d -lt 2) {
        $path.AddRectangle((New-Object System.Drawing.Rectangle($X, $Y, $W, $H)))
        return $path
    }
    $path.AddArc($X, $Y, $d, $d, 180, 90)
    $path.AddArc(($X + $W - $d), $Y, $d, $d, 270, 90)
    $path.AddArc(($X + $W - $d), ($Y + $H - $d), $d, $d, 0, 90)
    $path.AddArc($X, ($Y + $H - $d), $d, $d, 90, 90)
    $path.CloseFigure()
    return $path
}

function Set-KeyPopRoundRegion {
    param($Form, [int]$Radius)
    $w = [Math]::Max(1, $Form.Width)
    $h = [Math]::Max(1, $Form.Height)
    $path = Get-KeyPopRoundPath -X 0 -Y 0 -W $w -H $h -R $Radius
    $old = $Form.Region
    $Form.Region = New-Object System.Drawing.Region($path)
    $path.Dispose()
    if ($old) { $old.Dispose() }
}

function Get-KeyPopLayout {
    param(
        $Snapshot,
        [string]$ScaleName,
        [bool]$ShowMouse = $true,
        [bool]$ShowRecent = $true
    )
    $scale = Get-KeyPopScaleValue -ScaleName $ScaleName
    $fontRecent = Get-KeyPopUiFont -ScaleName $ScaleName -Kind 'recent'
    $flags = [System.Windows.Forms.TextFormatFlags]::NoPadding -bor [System.Windows.Forms.TextFormatFlags]::SingleLine
    $pad = [int](14 * $scale)
    if ($pad -lt 10) { $pad = 10 }
    $gap = [int](6 * $scale)
    if ($gap -lt 4) { $gap = 4 }
    $key = [int](54 * $scale)
    if ($key -lt 40) { $key = 40 }
    $pills = New-Object System.Collections.ArrayList
    $down = @{}
    $recent = @()
    if ($Snapshot) {
        foreach ($name in @($Snapshot.Held)) {
            if ($name) { $down[[string]$name] = $true }
        }
        $recent = @($Snapshot.History | Where-Object { $_ })
    }

    $cap = [int](8 * $scale)
    if ($cap -lt 6) { $cap = 6 }

    function Add-Cap([string]$Text, [int]$X, [int]$Y, [int]$W, [int]$H, [string]$FallbackKind) {
        $kind = $FallbackKind
        if ($down.ContainsKey($Text)) { $kind = 'held' }
        [void]$pills.Add([pscustomobject]@{
            X = $X; Y = $Y; W = $W; H = $H; Text = $Text; Kind = $kind; Radius = $cap
        })
    }

    $block = (3 * $key) + (2 * $gap)
    $x0 = $pad
    $y0 = $pad
    $row2 = $y0 + $key + $gap
    Add-Cap 'W' ($x0 + $key + $gap) $y0 $key $key 'up'
    Add-Cap 'A' $x0 $row2 $key $key 'up'
    Add-Cap 'S' ($x0 + $key + $gap) $row2 $key $key 'up'
    Add-Cap 'D' ($x0 + (2 * ($key + $gap))) $row2 $key $key 'up'
    $bottom = $row2 + $key

    $fixed = @{ W = $true; A = $true; S = $true; D = $true }
    if ($ShowMouse) {
        $my = $bottom + [int](12 * $scale)
        $mh = [int](46 * $scale)
        if ($mh -lt 34) { $mh = 34 }
        $half = [int](($block - $gap) / 2)
        Add-Cap 'LMB' $x0 $my $half $mh 'up'
        Add-Cap 'RMB' ($x0 + $half + $gap) $my ($block - $half - $gap) $mh 'up'
        $sideY = $my + $mh + $gap
        $sideH = [int](30 * $scale)
        if ($sideH -lt 24) { $sideH = 24 }
        $sideW = [int](($block - (2 * $gap)) / 3)
        Add-Cap 'MB4' $x0 $sideY $sideW $sideH 'up'
        Add-Cap 'MMB' ($x0 + $sideW + $gap) $sideY $sideW $sideH 'up'
        $mb5x = $x0 + (2 * ($sideW + $gap))
        Add-Cap 'MB5' $mb5x $sideY ($x0 + $block - $mb5x) $sideH 'up'
        $bottom = $sideY + $sideH
        foreach ($mouseName in @('LMB', 'RMB', 'MMB', 'MB4', 'MB5')) { $fixed[$mouseName] = $true }
    }

    if ($ShowRecent -and $recent.Count -gt 0) {
        $ry = $bottom + [int](10 * $scale)
        $rh = [int](28 * $scale)
        if ($rh -lt 22) { $rh = 22 }
        $rx = $x0
        $limit = $x0 + $block
        foreach ($name in $recent) {
            $text = [string]$name
            if ($fixed.ContainsKey($text)) { continue }
            $size = [System.Windows.Forms.TextRenderer]::MeasureText($text, $fontRecent, [System.Drawing.Size]::Empty, $flags)
            $rw = $size.Width + [int](16 * $scale)
            if ($rw -lt $rh) { $rw = $rh }
            if ($rw -gt $block) { $rw = $block }
            if (($rx + $rw) -gt $limit -and $rx -gt $x0) {
                $rx = $x0
                $ry += $rh + $gap
            }
            $kind = 'recent'
            if ($down.ContainsKey($text)) { $kind = 'held' }
            [void]$pills.Add([pscustomobject]@{
                X = $rx; Y = $ry; W = $rw; H = $rh; Text = $text; Kind = $kind; Radius = [int]($rh / 2)
            })
            $rx += $rw + $gap
        }
        if ($rx -ne $x0) { $bottom = $ry + $rh }
    }

    $width = $pad + $block + $pad
    $height = $bottom + $pad
    [pscustomobject]@{
        Width  = $width
        Height = $height
        Radius = [int](18 * $scale)
        Pills  = @($pills.ToArray())
    }
}

function Set-KeyPopOverlayChrome {
    param($Form, [bool]$ClickThrough, [bool]$TopMost)
    if (-not $Form -or -not $Form.IsHandleCreated) { return }
    $hwnd = $Form.Handle
    $style = [KeyPop.Native]::GetWindowLongPtr($hwnd, [KeyPop.Native]::GWL_EXSTYLE).ToInt64()
    $style = $style -bor [KeyPop.Native]::WS_EX_TOOLWINDOW -bor [KeyPop.Native]::WS_EX_NOACTIVATE
    if ($ClickThrough) {
        $style = $style -bor [KeyPop.Native]::WS_EX_TRANSPARENT
    } else {
        $style = $style -band (-bnot ([int64][KeyPop.Native]::WS_EX_TRANSPARENT))
    }
    [void][KeyPop.Native]::SetWindowLongPtr($hwnd, [KeyPop.Native]::GWL_EXSTYLE, (New-Object System.IntPtr($style)))
    $Form.TopMost = [bool]$TopMost
    $insert = if ($TopMost) { (New-Object System.IntPtr(-1)) } else { (New-Object System.IntPtr(-2)) }
    [void][KeyPop.Native]::SetWindowPos($hwnd, $insert, 0, 0, 0, 0, [uint32]0x33)
}

function Show-KeyPopOverlay {
    param($State, [string]$IdleText)
    $form = New-Object System.Windows.Forms.Form
    $form.Text = 'KeyPop Overlay'
    $form.FormBorderStyle = [System.Windows.Forms.FormBorderStyle]::None
    $form.ShowInTaskbar = $false
    $form.StartPosition = [System.Windows.Forms.FormStartPosition]::Manual
    $form.BackColor = [System.Drawing.Color]::FromArgb(14, 14, 18)
    $form.ForeColor = [System.Drawing.Color]::White
    $form.TopMost = [bool]$State.TopMost
    $op = [double]$State.Opacity
    if ($op -lt 0.4) { $op = 0.4 }
    if ($op -gt 1) { $op = 1 }
    $form.Opacity = $op
    $form.Cursor = [System.Windows.Forms.Cursors]::SizeAll
    $flags = [System.Reflection.BindingFlags]'Instance,NonPublic'
    $prop = $form.GetType().GetProperty('DoubleBuffered', $flags)
    if ($prop) { $prop.SetValue($form, $true, $null) }

    $x = [int]$State.X
    $y = [int]$State.Y
    $probe = New-Object System.Drawing.Rectangle($x, $y, 48, 48)
    $onScreen = $false
    foreach ($screen in [System.Windows.Forms.Screen]::AllScreens) {
        if ($screen.WorkingArea.IntersectsWith($probe)) { $onScreen = $true }
    }
    if (-not $onScreen) { $x = 80; $y = 80 }
    $form.Location = New-Object System.Drawing.Point($x, $y)

    $empty = [pscustomobject]@{ Held = @(); History = @() }
    $showMouse = $true
    if ($null -ne $State.ShowMouse) { $showMouse = [bool]$State.ShowMouse }
    $showRecent = $true
    if ($null -ne $State.ShowRecent) { $showRecent = [bool]$State.ShowRecent }
    $layout = Get-KeyPopLayout -Snapshot $empty -ScaleName $State.Scale -ShowMouse $showMouse -ShowRecent $showRecent
    $script:KeyPopLayout = $layout
    $form.ClientSize = New-Object System.Drawing.Size($layout.Width, $layout.Height)

    $script:KeyPopDrag = $false
    $script:KeyPopDragPt = New-Object System.Drawing.Point(0, 0)

    $form.Add_MouseDown({
        param($sender, $e)
        if ($e.Button -eq [System.Windows.Forms.MouseButtons]::Left -and -not $script:KeyPopClickThrough) {
            $script:KeyPopDrag = $true
            $script:KeyPopDragPt = $e.Location
        }
    })
    $form.Add_MouseMove({
        param($sender, $e)
        if (-not $script:KeyPopDrag) { return }
        $dx = $e.X - $script:KeyPopDragPt.X
        $dy = $e.Y - $script:KeyPopDragPt.Y
        $sender.Left += $dx
        $sender.Top += $dy
    })
    $form.Add_MouseUp({
        $script:KeyPopDrag = $false
        if ($script:KeyPopOnMoved) { & $script:KeyPopOnMoved }
    })
    $form.Add_Paint({
        param($sender, $e)
        $g = $e.Graphics
        $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
        $g.Clear([System.Drawing.Color]::FromArgb(14, 14, 18))
        $layoutNow = $script:KeyPopLayout
        if (-not $layoutNow) { return }
        $scaleName = $script:KeyPopScaleName
        if (-not $scaleName) { $scaleName = 'M' }
        $fontHeld = Get-KeyPopUiFont -ScaleName $scaleName -Kind 'held'
        $fontRecent = Get-KeyPopUiFont -ScaleName $scaleName -Kind 'recent'
        $textFlags = [System.Windows.Forms.TextFormatFlags]::HorizontalCenter -bor `
            [System.Windows.Forms.TextFormatFlags]::VerticalCenter -bor `
            [System.Windows.Forms.TextFormatFlags]::SingleLine -bor `
            [System.Windows.Forms.TextFormatFlags]::NoPadding
        foreach ($pill in $layoutNow.Pills) {
            $fill = [System.Drawing.Color]::FromArgb(42, 42, 48)
            $ink = [System.Drawing.Color]::FromArgb(176, 176, 184)
            $font = $fontHeld
            if ($pill.Kind -eq 'held') {
                $fill = [System.Drawing.Color]::FromArgb(255, 122, 46)
                $ink = [System.Drawing.Color]::FromArgb(22, 14, 10)
            } elseif ($pill.Kind -eq 'recent') {
                $fill = [System.Drawing.Color]::FromArgb(58, 58, 68)
                $ink = [System.Drawing.Color]::FromArgb(214, 214, 220)
                $font = $fontRecent
            }
            $radius = [int]($pill.H / 2)
            if ($pill.Radius) { $radius = [int]$pill.Radius }
            $path = Get-KeyPopRoundPath -X $pill.X -Y $pill.Y -W $pill.W -H $pill.H -R $radius
            $brush = New-Object System.Drawing.SolidBrush($fill)
            $g.FillPath($brush, $path)
            $brush.Dispose()
            $path.Dispose()
            $rect = New-Object System.Drawing.Rectangle($pill.X, $pill.Y, $pill.W, $pill.H)
            [System.Windows.Forms.TextRenderer]::DrawText($g, [string]$pill.Text, $font, $rect, $ink, $textFlags)
        }
    })

    $script:KeyPopOverlay = $form
    $script:KeyPopClickThrough = [bool]$State.ClickThrough
    $script:KeyPopChromeClick = [bool]$State.ClickThrough
    $script:KeyPopScaleName = [string]$State.Scale
    $script:KeyPopPaintSig = $null
    $form.Add_Shown({
        Set-KeyPopRoundRegion -Form $script:KeyPopOverlay -Radius $script:KeyPopLayout.Radius
        Set-KeyPopOverlayChrome -Form $script:KeyPopOverlay -ClickThrough $script:KeyPopClickThrough -TopMost $script:KeyPopOverlay.TopMost
    })
    $form.Show()
    Set-KeyPopRoundRegion -Form $form -Radius $layout.Radius
    Set-KeyPopOverlayChrome -Form $form -ClickThrough ([bool]$State.ClickThrough) -TopMost ([bool]$State.TopMost)
    return $form
}

function Update-KeyPopOverlay {
    param($Snapshot, $State, [string]$IdleText)
    $form = $script:KeyPopOverlay
    if (-not $form -or $form.IsDisposed) { return }
    $script:KeyPopScaleName = [string]$State.Scale
    $script:KeyPopClickThrough = [bool]$State.ClickThrough
    $showMouse = $true
    if ($null -ne $State.ShowMouse) { $showMouse = [bool]$State.ShowMouse }
    $showRecent = $true
    if ($null -ne $State.ShowRecent) { $showRecent = [bool]$State.ShowRecent }
    $layout = Get-KeyPopLayout -Snapshot $Snapshot -ScaleName $State.Scale -ShowMouse $showMouse -ShowRecent $showRecent
    $script:KeyPopLayout = $layout
    $same = ($form.ClientSize.Width -eq $layout.Width -and $form.ClientSize.Height -eq $layout.Height)
    if (-not $same) {
        $form.ClientSize = New-Object System.Drawing.Size($layout.Width, $layout.Height)
        Set-KeyPopRoundRegion -Form $form -Radius $layout.Radius
    }
    $want = [double]$State.Opacity
    if ([Math]::Abs($form.Opacity - $want) -gt 0.001) { $form.Opacity = $want }
    $click = [bool]$State.ClickThrough
    $top = [bool]$State.TopMost
    if ($script:KeyPopChromeClick -ne $click -or $form.TopMost -ne $top) {
        Set-KeyPopOverlayChrome -Form $form -ClickThrough $click -TopMost $top
        $script:KeyPopChromeClick = $click
    }
    $sig = '{0}|{1}|{2}|{3}|{4}|{5}' -f ($layout.Width), ($layout.Height), (($Snapshot.Held -join ',')), (($Snapshot.History -join ',')), $showMouse, $showRecent
    if ($sig -eq $script:KeyPopPaintSig) { return }
    $script:KeyPopPaintSig = $sig
    $form.Invalidate()
}

function Close-KeyPopOverlay {
    $form = $script:KeyPopOverlay
    $script:KeyPopOverlay = $null
    if ($form -and -not $form.IsDisposed) { $form.Close(); $form.Dispose() }
    if ($script:KeyPopFonts) {
        foreach ($font in @($script:KeyPopFonts.Values)) {
            if ($font) { $font.Dispose() }
        }
    }
    $script:KeyPopFonts = @{}
}
