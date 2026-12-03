function Get-WbtDisabledState {
    param([Parameter(Mandatory)]$Paths)
    if (-not (Test-Path -LiteralPath $Paths.StateFile)) {
        return [pscustomobject]@{ Version = 1; Items = @() }
    }
    try {
        $raw = Get-Content -LiteralPath $Paths.StateFile -Raw -Encoding UTF8
        $obj = $raw | ConvertFrom-Json
        if (-not $obj.Items) { $obj | Add-Member -NotePropertyName Items -NotePropertyValue @() -Force }
        return $obj
    } catch {
        return [pscustomobject]@{ Version = 1; Items = @() }
    }
}

function Save-WbtDisabledState {
    param(
        [Parameter(Mandatory)]$Paths,
        [Parameter(Mandatory)]$State
    )
    $State.Version = 1
    $json = $State | ConvertTo-Json -Depth 8
    $json | Set-Content -LiteralPath $Paths.StateFile -Encoding UTF8
}

function Add-WbtDisabledStateItem {
    param(
        [Parameter(Mandatory)]$Paths,
        [Parameter(Mandatory)]$Item
    )
    $state = Get-WbtDisabledState -Paths $Paths
    $list = [System.Collections.Generic.List[object]]::new()
    foreach ($i in @($state.Items)) {
        if ($i.Id -ne $Item.Id) { $list.Add($i) }
    }
    $list.Add($Item)
    $state.Items = $list.ToArray()
    Save-WbtDisabledState -Paths $Paths -State $state
}

function Remove-WbtDisabledStateItem {
    param(
        [Parameter(Mandatory)]$Paths,
        [Parameter(Mandatory)][string]$Id
    )
    $state = Get-WbtDisabledState -Paths $Paths
    $state.Items = @($state.Items | Where-Object { $_.Id -ne $Id })
    Save-WbtDisabledState -Paths $Paths -State $state
}

function Find-WbtDisabledStateItem {
    param(
        [Parameter(Mandatory)]$Paths,
        [Parameter(Mandatory)][string]$Id
    )
    $state = Get-WbtDisabledState -Paths $Paths
    return @($state.Items | Where-Object { $_.Id -eq $Id } | Select-Object -First 1)
}

function New-WbtBackupSnapshot {
    param(
        [Parameter(Mandatory)]$Paths,
        [string]$Label = 'action'
    )
    $stamp = Get-Date -Format 'yyyyMMdd_HHmmss'
    $safe = ($Label -replace '[^\w\-]+', '_').Substring(0, [Math]::Min(40, ($Label -replace '[^\w\-]+', '_').Length))
    $dir = Join-Path $Paths.Backups ("{0}_{1}" -f $stamp, $safe)
    New-Item -ItemType Directory -Path $dir -Force | Out-Null
    return $dir
}
