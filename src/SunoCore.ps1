# SunoFile engine. Dot-sourced by the GUI and by -NonInteractive.
# Saves the audio a Suno song page already plays. No account, no password.

$script:SunoSrc = $PSScriptRoot
$script:SunoRoot = Split-Path -Parent $PSScriptRoot
$script:SunoVersion = '0.1.0'
$verFile = Join-Path $script:SunoRoot 'VERSION'
if (Test-Path -LiteralPath $verFile) {
    $script:SunoVersion = (Get-Content -LiteralPath $verFile -Raw).Trim()
}
$script:SunoUA = 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36'
$script:SunoCryptoError = ''

function Initialize-SunoCrypto {
    if ('SunoFileCrypto' -as [type]) { return }
    $code = @'
using System;
using System.Security.Cryptography;

public static class SunoFileCrypto {
    public static byte[] Unwrap(byte[] userKey, byte[] wrapped, byte[] aad) {
        if (wrapped == null || wrapped.Length < 28)
            throw new InvalidOperationException("short wrap");
        int ctLen = wrapped.Length - 28;
        byte[] nonce = new byte[12];
        byte[] tag = new byte[16];
        byte[] ct = new byte[ctLen];
        Buffer.BlockCopy(wrapped, 0, nonce, 0, 12);
        Buffer.BlockCopy(wrapped, 12, ct, 0, ctLen);
        Buffer.BlockCopy(wrapped, 12 + ctLen, tag, 0, 16);
        byte[] plain = new byte[ctLen];
        using (AesGcm gcm = new AesGcm(userKey, 16)) {
            gcm.Decrypt(nonce, ct, tag, plain, aad);
        }
        return plain;
    }

    public static byte[] DecryptCtr(byte[] cipher, byte[] key, byte[] counter) {
        if (cipher == null) throw new InvalidOperationException("empty audio");
        if (counter == null || counter.Length != 16)
            throw new InvalidOperationException("bad counter");
        using (Aes aes = Aes.Create()) {
            aes.Mode = CipherMode.ECB;
            aes.Padding = PaddingMode.None;
            aes.Key = key;
            using (ICryptoTransform enc = aes.CreateEncryptor()) {
                byte[] plain = new byte[cipher.Length];
                byte[] ctr = new byte[16];
                Buffer.BlockCopy(counter, 0, ctr, 0, 16);
                byte[] block = new byte[16];
                int offset = 0;
                while (offset < cipher.Length) {
                    enc.TransformBlock(ctr, 0, 16, block, 0);
                    int n = Math.Min(16, cipher.Length - offset);
                    for (int i = 0; i < n; i++)
                        plain[offset + i] = (byte)(cipher[offset + i] ^ block[i]);
                    for (int i = 15; i >= 0; i--) {
                        ctr[i] = (byte)(ctr[i] + 1);
                        if (ctr[i] != 0) break;
                    }
                    offset += 16;
                }
                return plain;
            }
        }
    }
}
'@
    Add-Type -TypeDefinition $code -Language CSharp -ReferencedAssemblies @('System.Security.Cryptography.dll')
}

try {
    Initialize-SunoCrypto
} catch {
    $script:SunoCryptoError = $_.Exception.Message
}

function Get-SunoSongsDir {
    $pref = Join-Path $script:SunoRoot 'output-folder.txt'
    if (Test-Path -LiteralPath $pref) {
        $picked = (Get-Content -LiteralPath $pref -Raw).Trim()
        if ($picked) { return $picked }
    }
    return (Join-Path $script:SunoRoot 'songs')
}

function Set-SunoSongsDir {
    param([Parameter(Mandatory)][string]$Path)
    $pref = Join-Path $script:SunoRoot 'output-folder.txt'
    Set-Content -LiteralPath $pref -Value $Path.Trim() -Encoding ascii
}

function Find-SunoFfmpeg {
    $cache = Join-Path $script:SunoRoot 'ffmpeg-path.txt'
    if (Test-Path -LiteralPath $cache) {
        $cached = (Get-Content -LiteralPath $cache -Raw).Trim()
        if ($cached -and (Test-Path -LiteralPath $cached)) { return $cached }
    }
    $cmd = Get-Command ffmpeg -ErrorAction SilentlyContinue
    if ($cmd -and $cmd.Source -and (Test-Path -LiteralPath $cmd.Source)) {
        Set-Content -LiteralPath $cache -Value $cmd.Source -Encoding ascii
        return $cmd.Source
    }
    $wingetRoot = Join-Path $env:LOCALAPPDATA 'Microsoft\WinGet\Packages'
    if (Test-Path -LiteralPath $wingetRoot) {
        $dirs = @(Get-ChildItem -LiteralPath $wingetRoot -Directory -Filter 'Gyan.FFmpeg*' -ErrorAction SilentlyContinue)
        foreach ($dir in $dirs) {
            $hit = Get-ChildItem -LiteralPath $dir.FullName -Filter ffmpeg.exe -Recurse -ErrorAction SilentlyContinue |
                Where-Object { $_.FullName -match '\\bin\\ffmpeg\.exe$' } |
                Select-Object -First 1
            if ($hit) {
                Set-Content -LiteralPath $cache -Value $hit.FullName -Encoding ascii
                return $hit.FullName
            }
        }
    }
    $flat = @(
        (Join-Path $env:LOCALAPPDATA 'Microsoft\WinGet\Links\ffmpeg.exe'),
        'C:\ffmpeg\bin\ffmpeg.exe',
        (Join-Path $env:ProgramFiles 'ffmpeg\bin\ffmpeg.exe')
    )
    foreach ($one in $flat) {
        if ($one -and (Test-Path -LiteralPath $one)) {
            Set-Content -LiteralPath $cache -Value $one -Encoding ascii
            return $one
        }
    }
    return $null
}

function Install-SunoFfmpeg {
    $winget = Get-Command winget -ErrorAction SilentlyContinue
    if (-not $winget) {
        return [pscustomobject]@{ Ok = $false; Code = 'no_winget'; Detail = 'winget missing'; Path = '' }
    }
    $work = Join-Path (Get-SunoSongsDir) '.work'
    New-Item -ItemType Directory -Force -Path $work | Out-Null
    $outLog = Join-Path $work 'winget-out.txt'
    $errLog = Join-Path $work 'winget-err.txt'
    $args = @(
        'install', '--id', 'Gyan.FFmpeg', '-e', '--scope', 'user',
        '--accept-package-agreements', '--accept-source-agreements'
    )
    $proc = Start-Process -FilePath $winget.Source -ArgumentList $args -Wait -PassThru -WindowStyle Hidden `
        -RedirectStandardOutput $outLog -RedirectStandardError $errLog
    $detail = ''
    foreach ($file in @($outLog, $errLog)) {
        if (Test-Path -LiteralPath $file) {
            $detail += (Get-Content -LiteralPath $file -Raw -ErrorAction SilentlyContinue)
        }
    }
    $detail = $detail.Trim()
    if ($detail.Length -gt 1800) { $detail = $detail.Substring($detail.Length - 1800) }
    $path = Find-SunoFfmpeg
    if ($path) {
        return [pscustomobject]@{ Ok = $true; Code = 'ffmpeg'; Detail = $detail; Path = $path }
    }
    return [pscustomobject]@{ Ok = $false; Code = 'ffmpeg_install'; Detail = $detail; Path = '' }
}

function Invoke-SunoPreflight {
    $checks = New-Object System.Collections.Generic.List[object]
    $ver = $PSVersionTable.PSVersion
    if ($ver.Major -ge 7) {
        $checks.Add([pscustomobject]@{ Name = 'pwsh'; Level = 'Pass'; DetailKey = 'DetailPwsh'; DetailArg = $ver.ToString() })
    } else {
        $checks.Add([pscustomobject]@{ Name = 'pwsh'; Level = 'Fail'; DetailKey = 'DetailPwsh'; DetailArg = $ver.ToString() })
    }

    if (('SunoFileCrypto' -as [type]) -and -not $script:SunoCryptoError) {
        $checks.Add([pscustomobject]@{ Name = 'crypto'; Level = 'Pass'; DetailKey = 'DetailCryptoOk'; DetailArg = '' })
    } else {
        $checks.Add([pscustomobject]@{ Name = 'crypto'; Level = 'Fail'; DetailKey = 'DetailCryptoBad'; DetailArg = [string]$script:SunoCryptoError })
    }

    $dir = Get-SunoSongsDir
    try {
        New-Item -ItemType Directory -Force -Path $dir | Out-Null
        $probe = Join-Path $dir '.write-probe'
        Set-Content -LiteralPath $probe -Value 'ok' -Encoding ascii
        Remove-Item -LiteralPath $probe -Force
        $checks.Add([pscustomobject]@{ Name = 'folder'; Level = 'Pass'; DetailKey = 'DetailFolderOk'; DetailArg = $dir })
    } catch {
        $checks.Add([pscustomobject]@{ Name = 'folder'; Level = 'Fail'; DetailKey = 'DetailFolderBad'; DetailArg = $dir })
    }

    $netOk = $false
    try {
        $headers = @{ 'User-Agent' = $script:SunoUA }
        $resp = Invoke-WebRequest -Uri 'https://suno.com/' -Method Head -Headers $headers -TimeoutSec 12 -UseBasicParsing -MaximumRedirection 4
        if ([int]$resp.StatusCode -ge 200 -and [int]$resp.StatusCode -lt 500) { $netOk = $true }
    } catch {
        $netOk = $false
    }
    if ($netOk) {
        $checks.Add([pscustomobject]@{ Name = 'net'; Level = 'Pass'; DetailKey = 'DetailNetOk'; DetailArg = '' })
    } else {
        $checks.Add([pscustomobject]@{ Name = 'net'; Level = 'Warn'; DetailKey = 'DetailNetBad'; DetailArg = '' })
    }

    $ff = Find-SunoFfmpeg
    if ($ff) {
        $checks.Add([pscustomobject]@{ Name = 'ffmpeg'; Level = 'Pass'; DetailKey = 'DetailFfmpegOk'; DetailArg = $ff })
    } else {
        $checks.Add([pscustomobject]@{ Name = 'ffmpeg'; Level = 'Warn'; DetailKey = 'DetailFfmpegBad'; DetailArg = '' })
    }
    return $checks
}

function Get-SunoLinkLines {
    param([string]$Text)
    $seen = @{}
    $out = New-Object System.Collections.Generic.List[string]
    foreach ($raw in ([string]$Text -split '\r?\n')) {
        foreach ($part in ($raw -split '\s+')) {
            $line = $part.Trim().Trim('"', "'", ',', ';', '<', '>')
            if (-not $line) { continue }
            $key = $line.ToLower()
            if ($seen.ContainsKey($key)) { continue }
            $seen[$key] = $true
            $out.Add($line)
        }
    }
    return @($out)
}

function Resolve-SunoPageUrl {
    param([string]$Raw)
    $text = [string]$Raw
    if ($null -eq $text) { return $null }
    $text = $text.Trim()
    if (-not $text) { return $null }
    if ($text -match '^(?i)[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$') {
        return ('https://suno.com/song/' + $text.ToLower())
    }
    if ($text -notmatch '^(?i)https?://') { $text = 'https://' + $text }
    try { $uri = [Uri]$text } catch { return $null }
    if ($uri.Host -notmatch '(?i)(^|\.)suno\.(com|ai)$') { return $null }
    if ($uri.AbsolutePath -match '(?i)^/(playlist|playlists)(/|$)') { return 'playlist' }
    return $uri.AbsoluteUri
}

function Read-SunoField {
    param([string]$Text, [string]$Key)
    if (-not $Text) { return $null }
    $escaped = '\\"' + [regex]::Escape($Key) + '\\":\\"([^\\"]*)\\"'
    $match = [regex]::Match($Text, $escaped)
    if ($match.Success) { return $match.Groups[1].Value }
    $plain = '"' + [regex]::Escape($Key) + '"\s*:\s*"([^"]*)"'
    $match = [regex]::Match($Text, $plain)
    if ($match.Success) { return $match.Groups[1].Value }
    return $null
}

function Read-SunoNumber {
    param([string]$Text, [string]$Key, [switch]$Last)
    if (-not $Text) { return $null }
    $pattern = '\\"' + [regex]::Escape($Key) + '\\":([0-9]+(?:\.[0-9]+)?)'
    $matchesFound = [regex]::Matches($Text, $pattern)
    if ($matchesFound.Count -eq 0) {
        $pattern = '"' + [regex]::Escape($Key) + '"\s*:\s*([0-9]+(?:\.[0-9]+)?)'
        $matchesFound = [regex]::Matches($Text, $pattern)
    }
    if ($matchesFound.Count -eq 0) { return $null }
    $pick = if ($Last) { $matchesFound[$matchesFound.Count - 1] } else { $matchesFound[0] }
    return [double]$pick.Groups[1].Value
}

function Repair-SunoText {
    param([string]$Text)
    if (-not $Text) { return '' }
    $s = $Text.Replace('\u0026', '&').Replace('\/', '/').Replace('\n', ' ')
    return [System.Net.WebUtility]::HtmlDecode($s).Trim()
}

function Get-SunoBinary {
    param(
        [Parameter(Mandatory)][string]$Url,
        [Parameter(Mandatory)][string]$Dest
    )
    $dir = Split-Path -Parent $Dest
    if ($dir) { New-Item -ItemType Directory -Force -Path $dir | Out-Null }
    $headers = @{
        'User-Agent' = $script:SunoUA
        'Referer'    = 'https://suno.com/'
        'Origin'     = 'https://suno.com'
        'Accept'     = '*/*'
    }
    Invoke-WebRequest -Uri $Url -Headers $headers -OutFile $Dest -UseBasicParsing -TimeoutSec 180
}

function Get-SunoClip {
    param([Parameter(Mandatory)][string]$Url)
    $page = Resolve-SunoPageUrl $Url
    if ($page -eq 'playlist') {
        return [pscustomobject]@{ Ok = $false; Code = 'playlist'; Detail = $Url; Clip = $null }
    }
    if (-not $page) {
        $code = if ([string]::IsNullOrWhiteSpace($Url)) { 'empty' } else { 'not_suno' }
        return [pscustomobject]@{ Ok = $false; Code = $code; Detail = $Url; Clip = $null }
    }

    $headers = @{
        'User-Agent'      = $script:SunoUA
        'Accept'          = 'text/html,application/xhtml+xml'
        'Accept-Language' = 'en-US,en;q=0.9'
    }
    try {
        $resp = Invoke-WebRequest -Uri $page -Headers $headers -UseBasicParsing -TimeoutSec 45 -MaximumRedirection 5
    } catch {
        return [pscustomobject]@{ Ok = $false; Code = 'network'; Detail = $_.Exception.Message; Clip = $null }
    }
    $html = if ($resp.Content -is [byte[]]) {
        [Text.Encoding]::UTF8.GetString($resp.Content)
    } else {
        [string]$resp.Content
    }
    if (-not $html) {
        return [pscustomobject]@{ Ok = $false; Code = 'no_song'; Detail = 'empty page'; Clip = $null }
    }

    $id = $null
    $idMatch = [regex]::Match($html, 'image_(?:large_)?([0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12})')
    if ($idMatch.Success) { $id = $idMatch.Groups[1].Value.ToLower() }
    if (-not $id -and $page -match '/song/([0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12})') {
        $id = $Matches[1].ToLower()
    }
    if (-not $id) {
        return [pscustomobject]@{ Ok = $false; Code = 'no_song'; Detail = 'no clip id'; Clip = $null }
    }

    $media = $null
    $mediaRe = 'https://[^"\s<>]+' + [regex]::Escape($id) + '\.m4a'
    $mediaMatch = [regex]::Match($html, $mediaRe)
    if ($mediaMatch.Success) { $media = $mediaMatch.Value }
    if (-not $media) {
        $mediaRe = 'https:\\/\\/[^"\s<>]+' + [regex]::Escape($id) + '\.m4a'
        $mediaMatch = [regex]::Match($html, $mediaRe)
        if ($mediaMatch.Success) { $media = $mediaMatch.Value.Replace('\/', '/') }
    }

    $title = ''
    $titleMatch = [regex]::Match($html, 'property="og:title"\s+content="([^"]*)"')
    if ($titleMatch.Success) { $title = [System.Net.WebUtility]::HtmlDecode($titleMatch.Groups[1].Value).Trim() }

    $artist = ''
    $fullTitle = ''
    $pageTitle = [regex]::Match($html, '<title>([^<]*)</title>')
    if ($pageTitle.Success) { $fullTitle = [System.Net.WebUtility]::HtmlDecode($pageTitle.Groups[1].Value).Trim() }
    if ($title -and $fullTitle) {
        $artistRe = '^' + [regex]::Escape($title) + ' by (.+?) \| Suno'
        $artistMatch = [regex]::Match($fullTitle, $artistRe)
        if ($artistMatch.Success) { $artist = $artistMatch.Groups[1].Value.Trim() }
    }

    $marker = '\"id\":\"' + $id + '\"'
    $idx = $html.IndexOf($marker)
    if ($idx -lt 0) {
        $marker = '"id":"' + $id + '"'
        $idx = $html.IndexOf($marker)
    }
    $before = ''
    $after = ''
    if ($idx -ge 0) {
        $from = [Math]::Max(0, $idx - 3500)
        $before = $html.Substring($from, $idx - $from)
        $afterLen = [Math]::Min(8000, $html.Length - $idx)
        $after = $html.Substring($idx, $afterLen)
    }

    if (-not $title) { $title = Repair-SunoText (Read-SunoField -Text $after -Key 'title') }
    if (-not $artist) {
        $artist = Repair-SunoText (Read-SunoField -Text $after -Key 'display_name')
        if ($artist -match '^(?i)v[0-9]') { $artist = '' }
    }
    if (-not $artist) { $artist = Repair-SunoText (Read-SunoField -Text $after -Key 'handle') }

    $duration = Read-SunoNumber -Text $before -Key 'duration' -Last
    if (-not $duration) { $duration = Read-SunoNumber -Text $after -Key 'duration' }
    if (-not $duration) { $duration = 0 }

    $status = Read-SunoField -Text $after -Key 'status'
    $tags = Repair-SunoText (Read-SunoField -Text ($before + $after) -Key 'tags')
    $model = Read-SunoField -Text $after -Key 'model_name'
    if (-not $model) { $model = Read-SunoField -Text $after -Key 'major_model_version' }

    $cover = $null
    $coverRe = 'https://cdn2\.suno\.ai/image_large_' + [regex]::Escape($id) + '\.jpeg'
    $coverMatch = [regex]::Match($html, $coverRe)
    if ($coverMatch.Success) { $cover = $coverMatch.Value } else { $cover = "https://cdn2.suno.ai/image_large_$id.jpeg" }

    if ($status -and $status -notin @('complete', 'success')) {
        return [pscustomobject]@{ Ok = $false; Code = 'not_ready'; Detail = $status; Clip = $null }
    }
    if (-not $media) {
        return [pscustomobject]@{ Ok = $false; Code = 'no_song'; Detail = 'no audio url'; Clip = $null }
    }
    if (-not $title) { $title = 'Suno song' }

    $clip = [pscustomobject]@{
        Id       = $id
        Title    = $title
        Artist   = $artist
        Duration = [double]$duration
        Tags     = $tags
        Model    = [string]$model
        PageUrl  = $page
        MediaUrl = $media
        CoverUrl = $cover
        Status   = [string]$status
    }
    return [pscustomobject]@{ Ok = $true; Code = 'ok'; Detail = ''; Clip = $clip }
}

function Test-SunoPlayable {
    param([byte[]]$Bytes)
    if ($null -eq $Bytes -or $Bytes.Length -lt 12) { return $false }
    if ($Bytes[4] -eq 0x66 -and $Bytes[5] -eq 0x74 -and $Bytes[6] -eq 0x79 -and $Bytes[7] -eq 0x70) { return $true }
    if ($Bytes[0] -eq 0x1A -and $Bytes[1] -eq 0x45 -and $Bytes[2] -eq 0xDF -and $Bytes[3] -eq 0xA3) { return $true }
    return $false
}

function Unprotect-SunoAudio {
    param(
        [byte[]]$Cipher,
        [string]$ClipId,
        $Rights
    )
    $sha = [System.Security.Cryptography.SHA256]::Create()
    try {
        $userKey = $sha.ComputeHash([Text.Encoding]::UTF8.GetBytes([string]$Rights.Glt))
    } finally {
        $sha.Dispose()
    }
    $aad = [Text.Encoding]::UTF8.GetBytes($ClipId)
    $key = [SunoFileCrypto]::Unwrap($userKey, [Convert]::FromBase64String([string]$Rights.Key), $aad)
    $counter = [SunoFileCrypto]::Unwrap($userKey, [Convert]::FromBase64String([string]$Rights.Iv), $aad)
    return [SunoFileCrypto]::DecryptCtr($Cipher, $key, $counter)
}

function Get-MangoRights {
    param([Parameter(Mandatory)][string]$ClipId)
    $body = @{ content_params = @{ content_id = $ClipId; content_type = 'clip' } } | ConvertTo-Json -Compress
    $headers = @{
        'User-Agent' = $script:SunoUA
        'Accept'     = 'application/json'
        'Origin'     = 'https://suno.com'
        'Referer'    = 'https://suno.com/'
    }
    try {
        $obj = Invoke-RestMethod -Uri 'https://studio-api.prod.suno.com/api/mango/rights' -Method Post -Headers $headers -Body $body -ContentType 'application/json; charset=utf-8' -TimeoutSec 45
    } catch {
        $detail = $_.Exception.Message
        if ($_.ErrorDetails.Message) { $detail = $_.ErrorDetails.Message }
        return [pscustomobject]@{ Ok = $false; Code = 'rights'; Detail = $detail; Key = ''; Iv = ''; Glt = '' }
    }
    if (-not $obj.key -or -not $obj.iv -or -not $obj.glt) {
        return [pscustomobject]@{ Ok = $false; Code = 'rights'; Detail = 'missing playback material'; Key = ''; Iv = ''; Glt = '' }
    }
    return [pscustomobject]@{ Ok = $true; Code = 'ok'; Detail = ''; Key = [string]$obj.key; Iv = [string]$obj.iv; Glt = [string]$obj.glt }
}

function Get-SunoSafeName {
    param($Clip)
    $title = [string]$Clip.Title
    $artist = [string]$Clip.Artist
    if ([string]::IsNullOrWhiteSpace($title)) { $title = [string]$Clip.Id }
    if ([string]::IsNullOrWhiteSpace($artist)) { $base = $title } else { $base = "$artist - $title" }
    foreach ($char in [IO.Path]::GetInvalidFileNameChars()) {
        $base = $base.Replace([string]$char, '')
    }
    $base = ($base -replace '\s+', ' ').Trim().TrimEnd('.', ' ')
    if ([string]::IsNullOrWhiteSpace($base)) { $base = 'suno-song' }
    if ($base.Length -gt 120) { $base = $base.Substring(0, 120).Trim() }
    if ($base -match '^(?i)(CON|PRN|AUX|NUL|COM[1-9]|LPT[1-9])$') { $base = "song-$base" }
    return $base
}

function Save-SunoSong {
    param(
        [Parameter(Mandatory)]$Clip,
        [Parameter(Mandatory)][string]$OutDir,
        [ValidateSet('mp3', 'm4a')][string]$Format = 'mp3',
        [string]$BaseName = '',
        [switch]$Force,
        [scriptblock]$Log
    )
    function Write-Step([string]$Code, [string]$Arg) {
        if ($Log) { & $Log $Code $Arg }
    }

    try {
        New-Item -ItemType Directory -Force -Path $OutDir | Out-Null
    } catch {
        return [pscustomobject]@{ Ok = $false; Code = 'io'; Detail = $_.Exception.Message; Path = '' }
    }

    $work = Join-Path $OutDir '.work'
    New-Item -ItemType Directory -Force -Path $work | Out-Null
    $stamp = [guid]::NewGuid().ToString('n')
    $enc = Join-Path $work "$stamp.enc"
    $dec = Join-Path $work "$stamp.m4a"
    $jpg = Join-Path $work "$stamp.jpg"
    $target = Join-Path $work "$stamp.mp3"
    $moved = $false
    try {
        $base = if ($BaseName) { $BaseName } else { Get-SunoSafeName $Clip }
        $dest = Join-Path $OutDir ($base + '.' + $Format)
        if ((Test-Path -LiteralPath $dest) -and -not $Force) {
            return [pscustomobject]@{ Ok = $false; Code = 'exists'; Detail = $dest; Path = $dest }
        }
        $ff = $null
        if ($Format -eq 'mp3') {
            $ff = Find-SunoFfmpeg
            if (-not $ff) {
                return [pscustomobject]@{ Ok = $false; Code = 'no_ffmpeg'; Detail = ''; Path = '' }
            }
        }

        Write-Step 'fetch' ''
        Get-SunoBinary -Url $Clip.MediaUrl -Dest $enc

        Write-Step 'decrypt' ''
        $rights = Get-MangoRights -ClipId $Clip.Id
        if (-not $rights.Ok) { return $rights }

        $cipher = [IO.File]::ReadAllBytes($enc)
        try {
            $plain = Unprotect-SunoAudio -Cipher $cipher -ClipId $Clip.Id -Rights $rights
        } catch {
            return [pscustomobject]@{ Ok = $false; Code = 'bad_audio'; Detail = $_.Exception.Message; Path = '' }
        }
        if (-not (Test-SunoPlayable $plain)) {
            return [pscustomobject]@{ Ok = $false; Code = 'bad_audio'; Detail = 'container'; Path = '' }
        }
        [IO.File]::WriteAllBytes($dec, $plain)

        if ($Format -eq 'm4a') {
            Move-Item -LiteralPath $dec -Destination $dest -Force
            $moved = $true
            Write-Step 'saved' $dest
            return [pscustomobject]@{ Ok = $true; Code = 'saved'; Detail = ''; Path = $dest }
        }

        $hasCover = $false
        if ($Clip.CoverUrl) {
            try {
                Get-SunoBinary -Url $Clip.CoverUrl -Dest $jpg
                if ((Get-Item -LiteralPath $jpg).Length -gt 32) { $hasCover = $true }
            } catch {
                $hasCover = $false
            }
        }

        Write-Step 'convert' ''
        $title = (([string]$Clip.Title) -replace '[\r\n]', ' ').Trim()
        $artist = (([string]$Clip.Artist) -replace '[\r\n]', ' ').Trim()
        $arg = @('-hide_banner', '-loglevel', 'error', '-y', '-i', $dec)
        if ($hasCover) { $arg += @('-i', $jpg) }
        $arg += @('-map', '0:a:0')
        if ($hasCover) {
            $arg += @('-map', '1:0', '-c:v', 'mjpeg', '-disposition:v:0', 'attached_pic')
        }
        $arg += @(
            '-c:a', 'libmp3lame', '-b:a', '320k',
            '-id3v2_version', '3', '-map_metadata', '-1',
            '-metadata', "title=$title",
            '-metadata', "artist=$artist",
            '-metadata', 'album=Suno',
            '-metadata', "comment=$($Clip.PageUrl)"
        )
        if ($hasCover) {
            $arg += @('-metadata:s:v', 'title=Album cover', '-metadata:s:v', 'comment=Cover (front)')
        }
        $arg += $target
        $ffOut = & $ff @arg 2>&1 | Out-String
        if ($LASTEXITCODE -ne 0 -or -not (Test-Path -LiteralPath $target)) {
            return [pscustomobject]@{ Ok = $false; Code = 'ffmpeg'; Detail = $ffOut.Trim(); Path = '' }
        }
        Move-Item -LiteralPath $target -Destination $dest -Force
        $moved = $true
        Write-Step 'saved' $dest
        return [pscustomobject]@{ Ok = $true; Code = 'saved'; Detail = ''; Path = $dest }
    } catch {
        return [pscustomobject]@{ Ok = $false; Code = 'io'; Detail = $_.Exception.Message; Path = '' }
    } finally {
        foreach ($file in @($enc, $dec, $jpg, $target)) {
            if ($file -and (Test-Path -LiteralPath $file)) {
                Remove-Item -LiteralPath $file -Force -ErrorAction SilentlyContinue
            }
        }
        if ($moved) { }
    }
}
