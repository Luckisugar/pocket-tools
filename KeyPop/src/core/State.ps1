function Get-KeyPopDefaultState {
    [pscustomobject]@{
        X             = 80
        Y             = 80
        Opacity       = 0.92
        Scale         = 'M'
        ClickThrough  = $false
        TopMost       = $true
        ShowMouse     = $true
        ShowRecent    = $true
        SaveKeys      = $true
        History       = 8
        Listening     = $true
    }
}

function Read-KeyPopState {
    param($Paths)
    $state = Get-KeyPopDefaultState
    if (-not (Test-Path -LiteralPath $Paths.State)) {
        return $state
    }
    try {
        $raw = Get-Content -LiteralPath $Paths.State -Raw -Encoding UTF8
        if (-not $raw) { return $state }
        $j = $raw | ConvertFrom-Json
        foreach ($p in $state.PSObject.Properties.Name) {
            if ($null -ne $j.$p) { $state.$p = $j.$p }
        }
    } catch {
        return $state
    }
    $op = 0.92
    [void][double]::TryParse([string]$state.Opacity, [ref]$op)
    if ($op -lt 0.4) { $op = 0.4 }
    if ($op -gt 1.0) { $op = 1.0 }
    $state.Opacity = $op
    $hist = 8
    [void][int]::TryParse([string]$state.History, [ref]$hist)
    if ($hist -lt 0) { $hist = 0 }
    if ($hist -gt 20) { $hist = 20 }
    $state.History = $hist
    if ($state.Scale -notin @('S', 'M', 'L')) { $state.Scale = 'M' }
    $state.ClickThrough = [bool]$state.ClickThrough
    $state.TopMost = [bool]$state.TopMost
    $state.ShowMouse = [bool]$state.ShowMouse
    $state.ShowRecent = [bool]$state.ShowRecent
    $state.SaveKeys = [bool]$state.SaveKeys
    $state.Listening = [bool]$state.Listening
    return $state
}

function Save-KeyPopState {
    param($Paths, $State)
    Ensure-KeyPopFolders -Paths $Paths
    $json = $State | ConvertTo-Json -Depth 4
    Set-Content -LiteralPath $Paths.State -Value $json -Encoding UTF8
}
