function New-WeqDefaultState {
    [pscustomobject]@{
        Enabled     = $true
        Live        = $true
        AutoPreamp  = $true
        Preamp      = 0
        Device      = 'All'
        Preset      = 'Flat'
        Gains       = (New-WeqFlatGains)
        Mute        = $false
    }
}

function ConvertTo-WeqStateObject {
    param($Raw)
    $st = New-WeqDefaultState
    if (-not $Raw) { return $st }
    try {
        if ($null -ne $Raw.Enabled) { $st.Enabled = [bool]$Raw.Enabled }
        if ($null -ne $Raw.Live) { $st.Live = [bool]$Raw.Live }
        if ($null -ne $Raw.AutoPreamp) { $st.AutoPreamp = [bool]$Raw.AutoPreamp }
        if ($null -ne $Raw.Preamp) { $st.Preamp = [double]$Raw.Preamp }
        if ($Raw.Device) { $st.Device = [string]$Raw.Device }
        if ($Raw.Preset) { $st.Preset = [string]$Raw.Preset }
        if ($null -ne $Raw.Mute) { $st.Mute = [bool]$Raw.Mute }
        if ($Raw.Gains) {
            foreach ($hz in (Get-WeqBandHz)) {
                $key = [string]$hz
                $prop = $Raw.Gains.PSObject.Properties[$key]
                if ($prop) { $st.Gains[$key] = [double]$prop.Value }
            }
        }
    } catch { }
    return $st
}

function Read-WeqState {
    param([Parameter(Mandatory)]$Paths)
    if (-not (Test-Path -LiteralPath $Paths.LastState)) {
        return New-WeqDefaultState
    }
    try {
        $raw = Get-Content -LiteralPath $Paths.LastState -Raw -Encoding UTF8 | ConvertFrom-Json
        return ConvertTo-WeqStateObject -Raw $raw
    } catch {
        return New-WeqDefaultState
    }
}

function Save-WeqState {
    param(
        [Parameter(Mandatory)]$Paths,
        [Parameter(Mandatory)]$State
    )
    $g = @{}
    foreach ($hz in (Get-WeqBandHz)) {
        $g[[string]$hz] = [double]$State.Gains[[string]$hz]
    }
    $obj = @{
        Enabled    = [bool]$State.Enabled
        Live       = [bool]$State.Live
        AutoPreamp = [bool]$State.AutoPreamp
        Preamp     = [double]$State.Preamp
        Device     = [string]$State.Device
        Preset     = [string]$State.Preset
        Mute       = [bool]$State.Mute
        Gains      = $g
    }
    ($obj | ConvertTo-Json -Depth 6) | Set-Content -LiteralPath $Paths.LastState -Encoding UTF8
}

function Test-WeqHasConsent {
    param([Parameter(Mandatory)]$Paths)
    return (Test-Path -LiteralPath $Paths.ConsentFile)
}

function Set-WeqConsent {
    param([Parameter(Mandatory)]$Paths)
    "ok $(Get-Date -Format 'o')" | Set-Content -LiteralPath $Paths.ConsentFile -Encoding UTF8
}
