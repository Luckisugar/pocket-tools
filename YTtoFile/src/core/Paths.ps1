function Get-YtToFilePaths {
    param([Parameter(Mandatory)][string]$Root)

    $vendor = Join-Path $Root 'vendor'
    [pscustomobject]@{
        Root       = $Root
        Vendor     = $vendor
        YtDlp      = Join-Path $vendor 'yt-dlp.exe'
        # Deno next to yt-dlp.exe (yt-dlp Windows tip) + explicit path fallback
        Deno       = Join-Path $vendor 'deno.exe'
        FfmpegDir  = Join-Path $vendor 'ffmpeg'
        Ffmpeg     = Join-Path $vendor 'ffmpeg\ffmpeg.exe'
        Ffprobe    = Join-Path $vendor 'ffmpeg\ffprobe.exe'
        Output     = Join-Path $Root 'output'
        Temp       = Join-Path $Root 'temp'
        LastError  = Join-Path $Root 'last-error.txt'
    }
}

function Ensure-YtToFileFolders {
    param($Paths)
    foreach ($d in @($Paths.Vendor, $Paths.FfmpegDir, $Paths.Output, $Paths.Temp)) {
        if (-not (Test-Path -LiteralPath $d)) {
            New-Item -ItemType Directory -Path $d -Force | Out-Null
        }
    }
}

function Resolve-YtDlpPath {
    param($Paths)
    if (Test-Path -LiteralPath $Paths.YtDlp) { return $Paths.YtDlp }
    $cmd = Get-Command yt-dlp.exe -ErrorAction SilentlyContinue
    if ($cmd) { return $cmd.Source }
    return $null
}

function Resolve-FfmpegPath {
    param($Paths)
    if (Test-Path -LiteralPath $Paths.Ffmpeg) { return $Paths.Ffmpeg }
    $cmd = Get-Command ffmpeg.exe -ErrorAction SilentlyContinue
    if ($cmd) { return $cmd.Source }
    return $null
}

function Resolve-DenoPath {
    param($Paths)
    if ($Paths.Deno -and (Test-Path -LiteralPath $Paths.Deno)) { return $Paths.Deno }
    $cmd = Get-Command deno.exe -ErrorAction SilentlyContinue
    if ($cmd) { return $cmd.Source }
    return $null
}
