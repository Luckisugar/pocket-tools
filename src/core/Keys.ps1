function Get-KeyPopOemLabel {
    param([int]$Vk, [string]$Fallback)
    try {
        $sb = New-Object System.Text.StringBuilder 16
        $kb = New-Object 'byte[]' 256
        $scan = [KeyPop.Native]::MapVirtualKey([uint32]$Vk, [uint32]0)
        $layout = [KeyPop.Native]::GetKeyboardLayout([uint32]0)
        $n = [KeyPop.Native]::ToUnicodeEx([uint32]$Vk, $scan, $kb, $sb, $sb.Capacity, [uint32]4, $layout)
        if ($n -gt 0) {
            $t = $sb.ToString()
            if ($t) { $t = $t.Trim([char]0).Trim() }
            if ($t -and $t -ne ' ') { return $t.ToUpperInvariant() }
        }
    } catch { }
    return $Fallback
}

function Initialize-KeyPopInput {
    $script:KeyPopDown = @{}
    $script:KeyPopHold = New-Object System.Collections.ArrayList
    $script:KeyPopHistory = New-Object System.Collections.ArrayList
    $script:KeyPopNames = @{}

    $rows = New-Object System.Collections.Generic.List[object]
    $rows.Add(@{ Vk = 0x01; Name = 'LMB'; Mouse = $true })
    $rows.Add(@{ Vk = 0x02; Name = 'RMB'; Mouse = $true })
    $rows.Add(@{ Vk = 0x04; Name = 'MMB'; Mouse = $true })
    $rows.Add(@{ Vk = 0x05; Name = 'MB4'; Mouse = $true })
    $rows.Add(@{ Vk = 0x06; Name = 'MB5'; Mouse = $true })
    $rows.Add(@{ Vk = 0x08; Name = 'BKSP' })
    $rows.Add(@{ Vk = 0x09; Name = 'TAB' })
    $rows.Add(@{ Vk = 0x0D; Name = 'ENTER' })
    $rows.Add(@{ Vk = 0x10; Name = 'SHIFT' })
    $rows.Add(@{ Vk = 0x11; Name = 'CTRL' })
    $rows.Add(@{ Vk = 0x12; Name = 'ALT' })
    $rows.Add(@{ Vk = 0x14; Name = 'CAPS' })
    $rows.Add(@{ Vk = 0x1B; Name = 'ESC' })
    $rows.Add(@{ Vk = 0x20; Name = 'SPACE' })
    $rows.Add(@{ Vk = 0x21; Name = 'PGUP' })
    $rows.Add(@{ Vk = 0x22; Name = 'PGDN' })
    $rows.Add(@{ Vk = 0x23; Name = 'END' })
    $rows.Add(@{ Vk = 0x24; Name = 'HOME' })
    $rows.Add(@{ Vk = 0x25; Name = 'LEFT' })
    $rows.Add(@{ Vk = 0x26; Name = 'UP' })
    $rows.Add(@{ Vk = 0x27; Name = 'RIGHT' })
    $rows.Add(@{ Vk = 0x28; Name = 'DOWN' })
    $rows.Add(@{ Vk = 0x2C; Name = 'PRTSC' })
    $rows.Add(@{ Vk = 0x2D; Name = 'INS' })
    $rows.Add(@{ Vk = 0x2E; Name = 'DEL' })
    foreach ($n in 0..9) { $rows.Add(@{ Vk = (0x30 + $n); Name = [string]$n }) }
    foreach ($n in 0..25) { $rows.Add(@{ Vk = (0x41 + $n); Name = [string]([char](65 + $n)) }) }
    $rows.Add(@{ Vk = 0x5B; Name = 'WIN' })
    $rows.Add(@{ Vk = 0x5C; Name = 'RWIN' })
    foreach ($n in 0..9) { $rows.Add(@{ Vk = (0x60 + $n); Name = ('NUM' + $n) }) }
    $rows.Add(@{ Vk = 0x6A; Name = 'NUM*' })
    $rows.Add(@{ Vk = 0x6B; Name = 'NUM+' })
    $rows.Add(@{ Vk = 0x6D; Name = 'NUM-' })
    $rows.Add(@{ Vk = 0x6E; Name = 'NUM.' })
    $rows.Add(@{ Vk = 0x6F; Name = 'NUM/' })
    foreach ($n in 1..12) { $rows.Add(@{ Vk = (0x6F + $n); Name = ('F' + $n) }) }
    $oem = @(
        @{ Vk = 0xBA; Name = ';' }
        @{ Vk = 0xBB; Name = '=' }
        @{ Vk = 0xBC; Name = ',' }
        @{ Vk = 0xBD; Name = '-' }
        @{ Vk = 0xBE; Name = '.' }
        @{ Vk = 0xBF; Name = '/' }
        @{ Vk = 0xC0; Name = ([string][char]96) }
        @{ Vk = 0xDB; Name = '[' }
        @{ Vk = 0xDC; Name = '\' }
        @{ Vk = 0xDD; Name = ']' }
        @{ Vk = 0xDE; Name = "'" }
        @{ Vk = 0xE2; Name = '\' }
    )
    foreach ($o in $oem) {
        $label = Get-KeyPopOemLabel -Vk $o.Vk -Fallback $o.Name
        $rows.Add(@{ Vk = $o.Vk; Name = $label })
    }

    $script:KeyPopCatalog = @()
    foreach ($row in $rows) {
        $mouse = $false
        if ($row.ContainsKey('Mouse')) { $mouse = [bool]$row.Mouse }
        $item = [pscustomobject]@{ Vk = [int]$row.Vk; Name = [string]$row.Name; Mouse = $mouse }
        $script:KeyPopCatalog += $item
        $script:KeyPopNames[$item.Vk] = $item.Name
        $script:KeyPopDown[$item.Vk] = $false
    }
}

function Test-KeyPopDown {
    param([int]$Vk)
    $s = [KeyPop.Native]::GetAsyncKeyState($Vk)
    return (($s -band 0x8000) -ne 0)
}

function Update-KeyPopInput {
    param(
        [bool]$ShowMouse = $true,
        [bool]$ShowRecent = $true,
        [int]$HistoryCount = 8,
        [double]$HistorySeconds = 4.0
    )
    if (-not $script:KeyPopCatalog) { Initialize-KeyPopInput }
    $now = [datetime]::UtcNow
    $events = New-Object System.Collections.ArrayList
    foreach ($key in $script:KeyPopCatalog) {
        $down = Test-KeyPopDown -Vk $key.Vk
        $was = [bool]$script:KeyPopDown[$key.Vk]
        if ($down -and -not $was) {
            [void]$script:KeyPopHold.Add($key.Vk)
            [void]$script:KeyPopHistory.Add([pscustomobject]@{ Vk = $key.Vk; Name = $key.Name; At = $now; Mouse = [bool]$key.Mouse })
            [void]$events.Add([pscustomobject]@{ Action = 'DOWN'; Name = $key.Name })
        } elseif (-not $down -and $was) {
            for ($i = $script:KeyPopHold.Count - 1; $i -ge 0; $i--) {
                if ($script:KeyPopHold[$i] -eq $key.Vk) { $script:KeyPopHold.RemoveAt($i) }
            }
            [void]$events.Add([pscustomobject]@{ Action = 'UP'; Name = $key.Name })
        }
        $script:KeyPopDown[$key.Vk] = $down
    }

    $held = @()
    foreach ($vk in @($script:KeyPopHold)) {
        if (-not $ShowMouse) {
            $mouseKey = $false
            foreach ($key in $script:KeyPopCatalog) {
                if ($key.Vk -eq $vk) { $mouseKey = [bool]$key.Mouse; break }
            }
            if ($mouseKey) { continue }
        }
        if ($script:KeyPopNames.ContainsKey($vk)) { $held += $script:KeyPopNames[$vk] }
    }

    $recent = @()
    for ($i = $script:KeyPopHistory.Count - 1; $i -ge 0; $i--) {
        $item = $script:KeyPopHistory[$i]
        $age = ($now - $item.At).TotalSeconds
        if ($age -gt $HistorySeconds) {
            $script:KeyPopHistory.RemoveAt($i)
        }
    }
    if ($ShowRecent -and $HistoryCount -gt 0) {
        foreach ($item in $script:KeyPopHistory) {
            if (-not $ShowMouse -and $item.Mouse) { continue }
            $recent += $item.Name
        }
        if ($recent.Count -gt $HistoryCount) {
            $recent = @($recent | Select-Object -Last $HistoryCount)
        }
    }

    [pscustomobject]@{
        Held    = @($held)
        History = @($recent)
        Events  = @($events.ToArray())
    }
}
