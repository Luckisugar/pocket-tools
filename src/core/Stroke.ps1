function Open-KeyPopStrokeLog {
    param($Paths, [string]$Version)
    Close-KeyPopStrokeLog
    $dir = Join-Path $Paths.Root 'logs'
    if (-not (Test-Path -LiteralPath $dir)) {
        New-Item -ItemType Directory -Path $dir | Out-Null
    }
    $name = 'run-' + (Get-Date -Format 'yyyyMMdd-HHmmss') + '.txt'
    $path = Join-Path $dir $name
    $utf8 = New-Object System.Text.UTF8Encoding $false
    $stream = New-Object System.IO.FileStream($path, [System.IO.FileMode]::CreateNew, [System.IO.FileAccess]::Write, [System.IO.FileShare]::Read)
    $writer = New-Object System.IO.StreamWriter($stream, $utf8)
    $writer.AutoFlush = $true
    $writer.WriteLine('# KeyPop ' + $Version + '  ' + (Get-Date -Format 'yyyy-MM-dd HH:mm:ss zzz'))
    $script:KeyPopStrokeWriter = $writer
    $script:KeyPopStrokePath = $path
    $script:KeyPopStrokeAny = $false
    return $path
}

function Write-KeyPopStroke {
    param($Events)
    $writer = $script:KeyPopStrokeWriter
    if (-not $writer -or -not $Events) { return }
    foreach ($ev in @($Events)) {
        if (-not $ev -or $ev.Action -ne 'DOWN' -or -not $ev.Name) { continue }
        if ($script:KeyPopStrokeAny) { $writer.Write(' ') }
        $writer.Write([string]$ev.Name)
        $script:KeyPopStrokeAny = $true
    }
}

function Close-KeyPopStrokeLog {
    $writer = $script:KeyPopStrokeWriter
    $script:KeyPopStrokeWriter = $null
    if (-not $writer) { return }
    try {
        if ($script:KeyPopStrokeAny) { $writer.WriteLine() }
        $writer.Flush()
        $writer.Dispose()
    } catch { }
}
