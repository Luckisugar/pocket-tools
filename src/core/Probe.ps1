function Get-YtToFileVideoId {
    param([string]$Url)
    if ([string]::IsNullOrWhiteSpace($Url)) { return $null }
    $u = $Url.Trim()
    # Shorts: /shorts/VIDEOID
    if ($u -match '(?i)(?:youtube\.com|youtube-nocookie\.com)/shorts/([A-Za-z0-9_-]{6,})') {
        return $Matches[1]
    }
    # youtu.be/VIDEOID
    if ($u -match '(?i)youtu\.be/([A-Za-z0-9_-]{6,})') {
        return $Matches[1]
    }
    # watch?v=VIDEOID
    if ($u -match '(?i)[?&]v=([A-Za-z0-9_-]{6,})') {
        return $Matches[1]
    }
    # embed/LIVE paths
    if ($u -match '(?i)(?:youtube\.com|youtube-nocookie\.com)/(?:embed|live)/([A-Za-z0-9_-]{6,})') {
        return $Matches[1]
    }
    # music.youtube.com/watch?v=
    if ($u -match '(?i)music\.youtube\.com/.*[?&]v=([A-Za-z0-9_-]{6,})') {
        return $Matches[1]
    }
    return $null
}

function ConvertTo-YtToFileCanonicalUrl {
    <#
      Normalize Shorts / youtu.be / etc. to watch?v= so yt-dlp + UI behave the same.
    #>
    param([string]$Url)
    if ([string]::IsNullOrWhiteSpace($Url)) { return $Url }
    $id = Get-YtToFileVideoId -Url $Url
    if ($id) {
        return ('https://www.youtube.com/watch?v={0}' -f $id)
    }
    return $Url.Trim()
}

function Test-YtToFileUrlShape {
    <#
      Quick client-side shape check (instant UX). Full validity = yt-dlp probe.
    #>
    param([string]$Url)
    if ([string]::IsNullOrWhiteSpace($Url)) { return 'empty' }
    $u = $Url.Trim()
    if ($u -notmatch '^https?://') { return 'invalid' }
    # Any extractable video id (shorts, watch, youtu.be, embed, live, music)
    if (Get-YtToFileVideoId -Url $u) { return 'maybe' }
    # music playlist-style still allow probe if host is youtube family with path
    if ($u -match '(?i)(youtube\.com|youtu\.be|youtube-nocookie\.com|music\.youtube\.com)/.+') {
        return 'maybe'
    }
    return 'invalid'
}

function Format-YtToFileDuration {
    param($Seconds)
    if ($null -eq $Seconds) { return '-' }
    try {
        $s = [int][math]::Floor([double]$Seconds)
    } catch { return '-' }
    if ($s -lt 0) { return '-' }
    $h = [int][math]::Floor($s / 3600)
    $m = [int][math]::Floor(($s % 3600) / 60)
    $sec = $s % 60
    if ($h -gt 0) { return ('{0}:{1:D2}:{2:D2}' -f $h, $m, $sec) }
    return ('{0}:{1:D2}' -f $m, $sec)
}

function Format-YtToFileSize {
    param($Bytes)
    if ($null -eq $Bytes) { return '-' }
    try {
        $b = [double]$Bytes
    } catch { return '-' }
    if ($b -le 0) { return '-' }
    if ($b -ge 1GB) { return ('{0:N2} GB' -f ($b / 1GB)) }
    if ($b -ge 1MB) { return ('{0:N1} MB' -f ($b / 1MB)) }
    if ($b -ge 1KB) { return ('{0:N0} KB' -f ($b / 1KB)) }
    return ('{0:N0} B' -f $b)
}

function Format-YtToFileCount {
    param($N)
    if ($null -eq $N) { return '-' }
    try {
        $v = [int64]$N
    } catch { return '-' }
    if ($v -lt 0) { return '-' }
    if ($v -ge 1000000000) { return ('{0:N1}B' -f ($v / 1000000000.0)) }
    if ($v -ge 1000000) { return ('{0:N1}M' -f ($v / 1000000.0)) }
    if ($v -ge 1000) { return ('{0:N1}K' -f ($v / 1000.0)) }
    return ('{0:N0}' -f $v)
}

function Get-YtToFileApproxSizeFromInfo {
    param($Info)
    if (-not $Info) { return $null }
    foreach ($prop in @('filesize', 'filesize_approx')) {
        if ($Info.PSObject.Properties.Name -contains $prop -and $Info.$prop) {
            try { return [int64]$Info.$prop } catch {}
        }
    }
    # best effort: largest listed format with size
    $best = $null
    if ($Info.formats) {
        foreach ($f in $Info.formats) {
            $sz = $null
            if ($f.filesize) { $sz = $f.filesize }
            elseif ($f.filesize_approx) { $sz = $f.filesize_approx }
            if ($sz -and ($null -eq $best -or $sz -gt $best)) { $best = [int64]$sz }
        }
    }
    return $best
}

function Invoke-YtToFileProbe {
    <#
      Fetch metadata only (no media download). Returns Ok + fields or Ok=$false + Error.
    #>
    param(
        [Parameter(Mandatory)]$Paths,
        [Parameter(Mandatory)][string]$Url
    )

    $yt = Resolve-YtDlpPath -Paths $Paths
    if (-not $yt) {
        return [pscustomobject]@{
            Ok    = $false
            Error = 'yt-dlp missing'
        }
    }

    $shape = Test-YtToFileUrlShape -Url $Url
    if ($shape -ne 'maybe') {
        return [pscustomobject]@{
            Ok    = $false
            Error = 'invalid_url'
        }
    }

    # Shorts / youtu.be -> watch?v= (more reliable for extractor + previews)
    $probeUrl = ConvertTo-YtToFileCanonicalUrl -Url $Url

    $argList = [System.Collections.Generic.List[string]]::new()
    foreach ($a in @(
            '-J'
            '--no-playlist'
            '--no-warnings'
            '--skip-download'
            '--no-call-home'
        )) { $argList.Add($a) }

    $deno = Resolve-DenoPath -Paths $Paths
    if ($deno) {
        $argList.Add('--js-runtimes')
        $argList.Add(('deno:{0}' -f $deno))
        $argList.Add('--remote-components')
        $argList.Add('ejs:github')
    }
    $argList.Add($probeUrl)

    $oldEap = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        $raw = & $yt @($argList.ToArray()) 2>&1
        $code = $LASTEXITCODE
        $text = ($raw | ForEach-Object { "$_" }) -join "`n"
    } finally {
        $ErrorActionPreference = $oldEap
    }

    if ($code -ne 0 -and $code -ne $null) {
        $err = ($text -split "`r?`n" | Where-Object { $_ -match 'ERROR|error' } | Select-Object -Last 1)
        if (-not $err) { $err = 'Could not read this link' }
        return [pscustomobject]@{
            Ok    = $false
            Error = $err.Trim()
        }
    }

    # JSON may be mixed with warnings; take last line that starts with {
    $jsonLine = $null
    foreach ($line in ($text -split "`r?`n")) {
        $t = $line.Trim()
        if ($t.StartsWith('{')) { $jsonLine = $t }
    }
    if (-not $jsonLine) {
        return [pscustomobject]@{
            Ok    = $false
            Error = 'No metadata returned'
        }
    }

    try {
        $info = $jsonLine | ConvertFrom-Json
    } catch {
        return [pscustomobject]@{
            Ok    = $false
            Error = 'Bad metadata JSON'
        }
    }

    $thumb = $null
    if ($info.thumbnail) { $thumb = [string]$info.thumbnail }
    elseif ($info.thumbnails) {
        $last = @($info.thumbnails) | Select-Object -Last 1
        if ($last -and $last.url) { $thumb = [string]$last.url }
    }

    $uploader = $null
    if ($info.channel) { $uploader = [string]$info.channel }
    elseif ($info.uploader) { $uploader = [string]$info.uploader }
    elseif ($info.creator) { $uploader = [string]$info.creator }

    return [pscustomobject]@{
        Ok          = $true
        Error       = $null
        Id          = [string]$info.id
        Title       = $(if ($info.title) { [string]$info.title } else { '(no title)' })
        Duration    = $info.duration
        DurationText= (Format-YtToFileDuration -Seconds $info.duration)
        ViewCount   = $info.view_count
        ViewText    = (Format-YtToFileCount -N $info.view_count)
        LikeCount   = $info.like_count
        LikeText    = (Format-YtToFileCount -N $info.like_count)
        Channel     = $uploader
        Thumbnail   = $thumb
        UploadDate  = $(if ($info.upload_date) { [string]$info.upload_date } else { $null })
        IsLive      = [bool]($info.is_live)
        WebpageUrl  = $(if ($info.webpage_url) { [string]$info.webpage_url } else { $Url.Trim() })
        ApproxBytes = (Get-YtToFileApproxSizeFromInfo -Info $info)
        ApproxSize  = (Format-YtToFileSize -Bytes (Get-YtToFileApproxSizeFromInfo -Info $info))
        Ext         = $(if ($info.ext) { [string]$info.ext } else { $null })
    }
}
