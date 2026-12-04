function Test-YtToFileUrl {
    param([string]$Url)
    if ([string]::IsNullOrWhiteSpace($Url)) { return $false }
    $u = $Url.Trim()
    return ($u -match '^https?://')
}

function Get-YtToFileFormatArgs {
    param(
        [ValidateSet('mp3', 'mp4')]
        [string]$Format,
        [string]$Quality = 'best'
    )

    if ($Format -eq 'mp3') {
        $q = if ($Quality -eq 'audio-medium') { '5' } else { '0' }
        return @(
            '-x',
            '--audio-format', 'mp3',
            '--audio-quality', $q
        )
    }

    # Prefer H.264 + AAC inside MP4 so Windows players (Movies & TV, WMP, etc.) open the file.
    # Default "best" often picks AV1+Opus, which is a valid MP4 but many Windows apps fail on it.
    $height = switch ($Quality) {
        '1080' { 1080 }
        '720'  { 720 }
        '480'  { 480 }
        default { $null }
    }
    $h = if ($height) { "[height<=$height]" } else { '' }
    # avc1/avc = H.264; mp4a = AAC. Fallbacks keep download working if those aren't offered.
    $fmt = (
        "bv*$h" + "[vcodec^=avc1]+ba[acodec^=mp4a]/" +
        "bv*$h" + "[vcodec^=avc]+ba[acodec^=mp4a]/" +
        "bv*$h" + "[ext=mp4]+ba[ext=m4a]/" +
        "b$h" + "[ext=mp4]/" +
        "bv*$h+ba/b"
    )
    return @(
        '-f', $fmt,
        '--merge-output-format', 'mp4',
        # If merge still lands on odd codecs, remux to mp4 (no full re-encode)
        '--remux-video', 'mp4'
    )
}

function Invoke-YtToFileDownload {
    param(
        [Parameter(Mandatory)]$Paths,
        [Parameter(Mandatory)][string]$Url,
        [ValidateSet('mp3', 'mp4')]
        [string]$Format = 'mp3',
        [string]$Quality = 'best',
        [string]$OutputDir = $null,
        [scriptblock]$OnLog = { param($m) Write-Host $m }
    )

    $yt = Resolve-YtDlpPath -Paths $Paths
    $ff = Resolve-FfmpegPath -Paths $Paths
    if (-not $yt) { throw 'yt-dlp not found. Run Install deps.' }
    if (-not $ff) { throw 'ffmpeg not found. Run Install deps (needed for MP3 and video merge).' }

    if (-not (Test-YtToFileUrl -Url $Url)) {
        throw 'Invalid URL. Paste a full http(s) link.'
    }

    if ([string]::IsNullOrWhiteSpace($OutputDir)) { $OutputDir = $Paths.Output }
    if (-not (Test-Path -LiteralPath $OutputDir)) {
        New-Item -ItemType Directory -Path $OutputDir -Force | Out-Null
    }

    # Shorts / youtu.be -> watch?v= for consistent extraction
    $dlUrl = $Url.Trim()
    if (Get-Command ConvertTo-YtToFileCanonicalUrl -ErrorAction SilentlyContinue) {
        $dlUrl = ConvertTo-YtToFileCanonicalUrl -Url $dlUrl
    }

    $ffDir = Split-Path -Parent $ff
    $outTemplate = Join-Path $OutputDir '%(title).200B [%(id)s].%(ext)s'
    $deno = Resolve-DenoPath -Paths $Paths

    $argList = [System.Collections.Generic.List[string]]::new()
    foreach ($a in @(
            '--no-playlist'
            '--newline'
            '--no-mtime'
            '--ffmpeg-location'
            $ffDir
            '-o'
            $outTemplate
            '--restrict-filenames'
            '--windows-filenames'
            '--print'
            'after_move:filepath'
        )) { $argList.Add($a) }

    # yt-dlp EJS: YouTube needs a JS runtime (Deno recommended) for full format extraction
    if ($deno) {
        $argList.Add('--js-runtimes')
        $argList.Add(('deno:{0}' -f $deno))
        $argList.Add('--remote-components')
        $argList.Add('ejs:github')
        & $OnLog ("[download] JS runtime: Deno @ {0}" -f $deno)
    } else {
        & $OnLog '[download] WARN: Deno missing - some YouTube formats may be missing. Tools -> Install Deno / repair deps.'
    }

    foreach ($a in (Get-YtToFileFormatArgs -Format $Format -Quality $Quality)) {
        $argList.Add($a)
    }
    $argList.Add($dlUrl)

    & $OnLog ("[download] Format={0} Quality={1}" -f $Format, $Quality)
    & $OnLog ("[download] Out={0}" -f $OutputDir)
    & $OnLog ("[download] URL={0}" -f $Url.Trim())
    & $OnLog ('[download] Running yt-dlp...')

    $before = @{}
    Get-ChildItem -LiteralPath $OutputDir -File -ErrorAction SilentlyContinue | ForEach-Object {
        $before[$_.FullName] = $true
    }

    $printedFiles = New-Object System.Collections.Generic.List[string]
    $allLines = New-Object System.Collections.Generic.List[string]

    $oldEap = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        & $yt @($argList.ToArray()) 2>&1 | ForEach-Object {
            $line = "$_"
            if ([string]::IsNullOrWhiteSpace($line)) { return }
            $allLines.Add($line)
            & $OnLog $line
            # after_move:filepath prints absolute path
            if ($line -match '^[A-Za-z]:\\' -and ($line -match '\.(mp3|mp4|m4a|webm|mkv)$')) {
                $printedFiles.Add($line.Trim())
            }
        }
        $code = $LASTEXITCODE
    } finally {
        $ErrorActionPreference = $oldEap
    }

    if ($null -eq $code) { $code = 0 }
    if ($code -ne 0) {
        $tail = ($allLines | Select-Object -Last 12) -join "`n"
        throw "yt-dlp exited with code $code`n$tail"
    }

    $files = @($printedFiles | Select-Object -Unique)
    if ($files.Count -eq 0) {
        $files = @(
            Get-ChildItem -LiteralPath $OutputDir -File -ErrorAction SilentlyContinue |
                Where-Object { -not $before.ContainsKey($_.FullName) } |
                Where-Object { $_.Extension -match '\.(mp3|mp4|m4a)$' } |
                Sort-Object LastWriteTime -Descending |
                Select-Object -ExpandProperty FullName
        )
    }

    & $OnLog ('[download] Done. Exit 0. File(s): {0}' -f ($(if ($files.Count) { $files -join '; ' } else { '(check output folder)' })))

    return [pscustomobject]@{
        ExitCode  = $code
        Files     = $files
        OutputDir = $OutputDir
    }
}
