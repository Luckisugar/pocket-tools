function Get-WeqBuiltinPresets {
    # 10-band ISO: 31 62 125 250 500 1k 2k 4k 8k 16k
    $order = @(
        'Flat'
        'Bass Boost'
        'Treble Boost'
        'V-Shape'
        'Vocal'
        'Podcast'
        'Rock'
        'Pop'
        'Electronic'
        'Movie'
        'Night'
        'Laptop Speakers'
        'Headphones'
    )
    $map = @{
        'Flat'             = @(0, 0, 0, 0, 0, 0, 0, 0, 0, 0)
        'Bass Boost'       = @(6, 5, 3, 1, 0, 0, 0, 0, 0, 0)
        'Treble Boost'     = @(0, 0, 0, 0, 0, 0, 1, 3, 5, 6)
        'V-Shape'          = @(5, 4, 2, 0, -2, -1, 1, 3, 4, 4)
        'Vocal'            = @(-4, -3, -1, 1, 3, 4, 3, 1, 0, -1)
        'Podcast'          = @(-8, -6, -2, 2, 4, 5, 4, 3, 1, -2)
        'Rock'             = @(4, 3, 1, 0, -1, 0, 2, 3, 3, 2)
        'Pop'              = @(-1, 0, 2, 3, 1, 0, 1, 2, 3, 2)
        'Electronic'       = @(6, 5, 2, 0, -2, 0, 2, 3, 4, 3)
        'Movie'            = @(4, 3, 1, 0, 0, 1, 2, 2, 1, 0)
        'Night'            = @(-4, -3, -2, 0, 1, 2, 3, 2, 0, -2)
        'Laptop Speakers'  = @(-6, -4, -1, 2, 3, 2, 3, 2, 1, 0)
        'Headphones'       = @(2, 3, 1, 0, 0, 0, 1, 2, 3, 2)
    }
    $hz = Get-WeqBandHz
    $list = New-Object System.Collections.Generic.List[object]
    foreach ($name in $order) {
        $arr = $map[$name]
        $g = @{}
        for ($i = 0; $i -lt $hz.Count; $i++) {
            $g[[string]$hz[$i]] = [int]$arr[$i]
        }
        [void]$list.Add([pscustomobject]@{
                Name     = $name
                Builtin  = $true
                Gains    = $g
            })
    }
    return $list
}

function Get-WeqUserPresets {
    param([Parameter(Mandatory)]$Paths)
    $list = New-Object System.Collections.Generic.List[object]
    if (-not (Test-Path -LiteralPath $Paths.UserPresets)) { return $list }
    Get-ChildItem -LiteralPath $Paths.UserPresets -Filter '*.json' -ErrorAction SilentlyContinue | ForEach-Object {
        try {
            $raw = Get-Content -LiteralPath $_.FullName -Raw -Encoding UTF8
            $obj = $raw | ConvertFrom-Json
            $g = @{}
            foreach ($hz in (Get-WeqBandHz)) {
                $key = [string]$hz
                $val = 0
                if ($obj.Gains.PSObject.Properties.Name -contains $key) {
                    $val = [double]$obj.Gains.$key
                }
                $g[$key] = $val
            }
            [void]$list.Add([pscustomobject]@{
                    Name    = [string]$obj.Name
                    Builtin = $false
                    Gains   = $g
                    Path    = $_.FullName
                })
        } catch { }
    }
    return $list
}

function Get-WeqAllPresets {
    param([Parameter(Mandatory)]$Paths)
    $all = New-Object System.Collections.Generic.List[object]
    foreach ($p in (Get-WeqBuiltinPresets)) { [void]$all.Add($p) }
    foreach ($p in (Get-WeqUserPresets -Paths $Paths)) { [void]$all.Add($p) }
    return $all
}

function Save-WeqUserPreset {
    param(
        [Parameter(Mandatory)]$Paths,
        [Parameter(Mandatory)][string]$Name,
        [Parameter(Mandatory)]$Gains
    )
    $safe = ($Name.Trim() -replace '[\\/:*?"<>|]', '_').Trim()
    if (-not $safe) { throw 'Preset name is empty.' }
    $obj = @{
        Name  = $safe
        Gains = @{}
    }
    foreach ($hz in (Get-WeqBandHz)) {
        $obj.Gains[[string]$hz] = [double]$Gains[[string]$hz]
    }
    $path = Join-Path $Paths.UserPresets ($safe + '.json')
    ($obj | ConvertTo-Json -Depth 6) | Set-Content -LiteralPath $path -Encoding UTF8
    return $path
}

function Remove-WeqUserPreset {
    param(
        [Parameter(Mandatory)]$Paths,
        [Parameter(Mandatory)][string]$Name
    )
    $safe = ($Name.Trim() -replace '[\\/:*?"<>|]', '_').Trim()
    $path = Join-Path $Paths.UserPresets ($safe + '.json')
    if (Test-Path -LiteralPath $path) {
        Remove-Item -LiteralPath $path -Force
        return $true
    }
    return $false
}
