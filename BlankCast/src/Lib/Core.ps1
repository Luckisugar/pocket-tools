# BlankCast core. No UI. pwsh 7 preferred. Windows PowerShell 5.1 can run it if Argument strings stay quoted.

$script:AppVersion = "1.0.0"
$script:ShortMaxSeconds = 179

if (-not ("BlankCast.ErrPump" -as [type])) {
    Add-Type -TypeDefinition @"
using System.Collections.Generic;
using System.IO;
using System.Threading;
namespace BlankCast {
  public class ErrPump {
    public List<string> Lines = new List<string>();
    Thread thread;
    public void Start(StreamReader reader) {
      thread = new Thread(() => {
        try {
          string line;
          while ((line = reader.ReadLine()) != null) Lines.Add(line);
        } catch { }
      });
      thread.IsBackground = true;
      thread.Start();
    }
    public void Wait() {
      if (thread != null) thread.Join(4000);
    }
  }
}
"@
}

function Get-BlankTitle {
    return (([string][char]0x3164) * 10) + " " + (([string][char]0x3164) * 6)
}

function Get-BlankChannelChar {
    return [string][char]0x0674
}

function Format-ByteSize([int64]$Bytes) {
    if ($Bytes -lt 1MB) { return ("{0:N1} MB" -f ($Bytes / 1MB)) }
    return ("{0:N0} MB" -f ($Bytes / 1MB))
}

function Format-Clock([double]$Seconds) {
    $s = [int][math]::Floor($Seconds)
    $h = [int]($s / 3600)
    $m = [int](($s % 3600) / 60)
    $r = $s % 60
    if ($h -gt 0) { return ("{0}:{1:00}:{2:00}" -f $h, $m, $r) }
    return ("{0}:{1:00}" -f $m, $r)
}

function Format-ChapterStamp([int]$Seconds) {
    $h = [int]($Seconds / 3600)
    $m = [int](($Seconds % 3600) / 60)
    $r = $Seconds % 60
    if ($h -gt 0) { return ("{0}:{1:00}:{2:00}" -f $h, $m, $r) }
    return ("{0:00}:{1:00}" -f $m, $r)
}

function Quote-ProcArg([string]$Text) {
    if ($null -eq $Text) { return '""' }
    if ($Text -notmatch '[\s"]') { return $Text }
    return '"' + ($Text -replace '"', '\"') + '"'
}

function Find-Tool([string]$Name) {
    $machine = [Environment]::GetEnvironmentVariable("Path", "Machine")
    $user = [Environment]::GetEnvironmentVariable("Path", "User")
    if ($machine -or $user) { $env:Path = "$machine;$user" }
    $cmd = Get-Command $Name -ErrorAction SilentlyContinue
    if ($cmd -and $cmd.Source) { return $cmd.Source }
    $pkg = Join-Path $env:LOCALAPPDATA "Microsoft\WinGet\Packages"
    if (Test-Path $pkg) {
        $hit = Get-ChildItem -Path $pkg -Filter "$Name.exe" -Recurse -ErrorAction SilentlyContinue |
            Where-Object { $_.FullName -match 'Gyan\.FFmpeg|ffmpeg' } |
            Select-Object -First 1
        if ($hit) { return $hit.FullName }
    }
    $links = Join-Path $env:LOCALAPPDATA "Microsoft\WinGet\Links\$Name.exe"
    if (Test-Path $links) { return $links }
    return $null
}

function Get-FreeBytes([string]$Path) {
    $item = Get-Item -LiteralPath $Path
    $drive = $item.PSDrive
    if (-not $drive) { return [int64]0 }
    $info = Get-PSDrive -Name $drive.Name -ErrorAction SilentlyContinue
    if (-not $info) { return [int64]0 }
    return [int64]$info.Free
}

function Test-GoogleReachable {
    $client = New-Object System.Net.Sockets.TcpClient
    try {
        $wait = $client.BeginConnect("www.googleapis.com", 443, $null, $null)
        $ok = $wait.AsyncWaitHandle.WaitOne(1500, $false)
        if (-not $ok) { return $false }
        $client.EndConnect($wait)
        return $true
    } catch {
        return $false
    } finally {
        $client.Dispose()
    }
}

function Read-JsonFile([string]$Path) {
    $raw = [IO.File]::ReadAllText($Path, [Text.UTF8Encoding]::new($false))
    return $raw | ConvertFrom-Json
}

function Write-JsonFile([string]$Path, $Object) {
    $dir = Split-Path -Parent $Path
    if ($dir -and -not (Test-Path -LiteralPath $dir)) {
        New-Item -ItemType Directory -Path $dir | Out-Null
    }
    $json = $Object | ConvertTo-Json -Depth 8 -Compress
    [IO.File]::WriteAllText($Path, $json, [Text.UTF8Encoding]::new($false))
}

function Get-OAuthClient([string]$Root) {
    $dirs = @($Root, (Join-Path $Root "secrets"))
    foreach ($dir in $dirs) {
        if (-not (Test-Path -LiteralPath $dir)) { continue }
        $files = Get-ChildItem -LiteralPath $dir -File -Filter *.json -ErrorAction SilentlyContinue
        foreach ($file in $files) {
            if ($file.Name -eq "token.json") { continue }
            try { $json = Read-JsonFile $file.FullName } catch { continue }
            $block = $null
            if ($json.installed) { $block = $json.installed }
            elseif ($json.web) { $block = $json.web }
            elseif ($json.client_id) { $block = $json }
            if ($block -and $block.client_id -and $block.client_secret) {
                return [pscustomobject]@{
                    Path         = $file.FullName
                    ClientId     = [string]$block.client_id
                    ClientSecret = [string]$block.client_secret
                }
            }
        }
    }
    return $null
}

function Get-AccountDir([string]$Root) {
    return (Join-Path $Root "secrets\accounts")
}

function Get-Accounts([string]$Root) {
    $dir = Get-AccountDir $Root
    if (-not (Test-Path -LiteralPath $dir)) { return @() }
    $list = @()
    foreach ($file in (Get-ChildItem -LiteralPath $dir -Filter *.json -File -ErrorAction SilentlyContinue)) {
        try {
            $a = Read-JsonFile $file.FullName
        } catch { continue }
        if (-not $a.channelId -or -not $a.refresh_token) { continue }
        $list += [pscustomobject]@{
            channelId     = [string]$a.channelId
            title         = [string]$a.title
            handle        = [string]$a.handle
            refresh_token = [string]$a.refresh_token
            access_token  = [string]$a.access_token
            expires_at    = [string]$a.expires_at
            Path          = $file.FullName
        }
    }
    return @($list | Sort-Object handle, channelId)
}

function Test-InvisibleLabel([string]$Text) {
    if ([string]::IsNullOrWhiteSpace($Text)) { return $true }
    foreach ($ch in $Text.ToCharArray()) {
        $code = [int]$ch
        if ($code -eq 0x3164 -or $code -eq 0x2800 -or $code -eq 0x0674 -or $code -eq 0x1160) { continue }
        if ([char]::IsWhiteSpace($ch)) { continue }
        return $false
    }
    return $true
}

function Get-AccountLabel($Account) {
    $handle = [string]$Account.handle
    if ([string]::IsNullOrWhiteSpace($handle)) { $handle = [string]$Account.channelId }
    if ($handle -and $handle.Substring(0, 1) -ne "@") { $handle = "@$handle" }
    $title = [string]$Account.title
    if (Test-InvisibleLabel $title) { return $handle }
    return "$handle   $title"
}

function Save-Account([string]$Root, $Account) {
    $dir = Get-AccountDir $Root
    $path = Join-Path $dir ("{0}.json" -f $Account.channelId)
    $obj = [ordered]@{
        channelId     = [string]$Account.channelId
        title         = [string]$Account.title
        handle        = [string]$Account.handle
        refresh_token = [string]$Account.refresh_token
        access_token  = [string]$Account.access_token
        expires_at    = [string]$Account.expires_at
    }
    Write-JsonFile $path $obj
    return $path
}

function Remove-Account([string]$Root, [string]$ChannelId) {
    $path = Join-Path (Get-AccountDir $Root) ("{0}.json" -f $ChannelId)
    if (Test-Path -LiteralPath $path) { Remove-Item -LiteralPath $path -Force }
    $active = Join-Path $Root "secrets\active-account.txt"
    if (Test-Path -LiteralPath $active) {
        $cur = [IO.File]::ReadAllText($active).Trim()
        if ($cur -eq $ChannelId) { Remove-Item -LiteralPath $active -Force }
    }
}

function Get-ActiveAccountId([string]$Root) {
    $active = Join-Path $Root "secrets\active-account.txt"
    if (-not (Test-Path -LiteralPath $active)) { return "" }
    return [IO.File]::ReadAllText($active).Trim()
}

function Set-ActiveAccountId([string]$Root, [string]$ChannelId) {
    $path = Join-Path $Root "secrets\active-account.txt"
    $dir = Split-Path -Parent $path
    if (-not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Path $dir | Out-Null }
    [IO.File]::WriteAllText($path, $ChannelId, [Text.UTF8Encoding]::new($false))
}

function Parse-Chapters {
    param(
        [string]$Text,
        [double]$Duration = -1
    )
    $em = [char]0x2014
    $en = [char]0x2013
    $pattern = "^(?:(\d+):)?(\d{1,2}):(\d{2})(?:\s*[\-$en$em`:]\s*|\s+)(.+)$"
    $items = @()
    $problems = @()
    $warnings = @()
    $lineNo = 0
    foreach ($raw in ($Text -split "\r?\n")) {
        $lineNo++
        $line = $raw.Trim()
        if ($line -eq "" -or $line.StartsWith("#")) { continue }
        if ($line -notmatch $pattern) {
            $problems += "Line ${lineNo} is not a timestamp and a song name."
            continue
        }
        $hours = 0
        $hasHours = $false
        if ($Matches[1]) {
            $hours = [int]$Matches[1]
            $hasHours = $true
        }
        $mins = [int]$Matches[2]
        $secs = [int]$Matches[3]
        $name = $Matches[4].Trim()
        if ($secs -ge 60 -or ($hasHours -and $mins -ge 60)) {
            $problems += "Line ${lineNo} has a clock that does not fit."
            continue
        }
        if ([string]::IsNullOrWhiteSpace($name)) {
            $problems += "Line ${lineNo} is missing the song name."
            continue
        }
        $total = ($hours * 3600) + ($mins * 60) + $secs
        $items += [pscustomobject]@{ Sec = $total; Name = $name; Line = $lineNo }
    }
    if ($items.Count -gt 0 -and $items[0].Sec -ne 0) {
        $problems += "The first timestamp has to be 00:00."
    }
    for ($i = 1; $i -lt @($items).Count; $i++) {
        if ($items[$i].Sec -le $items[$i - 1].Sec) {
            $problems += ("Line {0} is not later than the line above it." -f $items[$i].Line)
        } elseif (($items[$i].Sec - $items[$i - 1].Sec) -lt 10) {
            $problems += ("Line {0} starts less than 10 seconds after the previous song." -f $items[$i].Line)
        }
    }
    $seen = @{}
    foreach ($item in @($items)) {
        if ($seen.ContainsKey([string]$item.Sec)) {
            $problems += ("Line {0} repeats a timestamp." -f $item.Line)
        }
        $seen[[string]$item.Sec] = $true
        if ($Duration -ge 0 -and $item.Sec -ge [int][math]::Floor($Duration)) {
            $problems += ("{0} starts after the audio ends." -f $item.Name)
        }
    }
    if (@($items).Count -gt 0 -and @($items).Count -lt 3) {
        $warnings += "YouTube shows the chapter bar when the description has at least three timestamps."
    }
    if ($Duration -ge 0 -and @($items).Count -gt 0) {
        $last = @($items)[-1].Sec
        if (($Duration - $last) -lt 10) {
            $warnings += "The last song has less than 10 seconds before the video ends. YouTube may hide the chapter bar."
        }
    }
    $lines = @()
    foreach ($item in $items) {
        $lines += ("{0} {1} {2}" -f (Format-ChapterStamp $item.Sec), ([string][char]0x2014), $item.Name)
    }
    $description = ""
    if ($lines.Count -gt 0) { $description = ($lines -join "`n") }
    if ($description.Length -gt 5000) {
        $problems += "The chapter list is over YouTube's 5000 character description limit."
    }
    return [pscustomobject]@{
        Items       = @($items)
        Errors      = @($problems)
        Warnings    = @($warnings)
        Description = [string]$description
    }
}

function Get-MediaDuration([string]$Ffprobe, [string]$Path) {
    $out = & $Ffprobe -v error -show_entries format=duration -of default=nw=1:nk=1 -- $Path 2>$null
    if (-not $out) { throw "Could not read the length of $Path" }
    return [double]($out | Select-Object -First 1)
}

function Get-SizeEstimate([double]$Seconds) {
    $seconds = [math]::Max(1, $Seconds)
    return [int64]($seconds * (192000 + 120000) / 8)
}

function Invoke-StillMux {
    param(
        [string]$Ffmpeg,
        [string]$Image,
        [string]$Audio,
        [string]$OutFile,
        [string]$ThumbFile,
        [ValidateSet("video", "short")][string]$Format,
        [bool]$TrimShort,
        [double]$Duration,
        [System.Threading.CancellationToken]$Cancel,
        $ProcSlot,
        $Progress
    )
    if ($Format -eq "short") {
        $vf = "scale=1080:1920:force_original_aspect_ratio=decrease,pad=1080:1920:(ow-iw)/2:(oh-ih)/2:color=black,format=yuv420p"
        $tvf = "scale=1080:1920:force_original_aspect_ratio=decrease,pad=1080:1920:(ow-iw)/2:(oh-ih)/2:color=black"
    } else {
        $vf = "scale=1920:1080:force_original_aspect_ratio=decrease,pad=1920:1080:(ow-iw)/2:(oh-ih)/2:color=black,format=yuv420p"
        $tvf = "scale=1280:720:force_original_aspect_ratio=decrease,pad=1280:720:(ow-iw)/2:(oh-ih)/2:color=black"
    }
    $outDir = Split-Path -Parent $OutFile
    if (-not (Test-Path -LiteralPath $outDir)) { New-Item -ItemType Directory -Path $outDir | Out-Null }
    $target = $Duration
    if ($TrimShort) { $target = [math]::Min($Duration, $script:ShortMaxSeconds) }
    if ($Progress) { $Progress.Prefix = "Building" }

    $argList = @(
        "-y", "-hide_banner", "-loglevel", "error", "-nostdin",
        "-progress", "pipe:1",
        "-loop", "1", "-framerate", "1", "-i", $Image,
        "-i", $Audio,
        "-map", "0:v:0", "-map", "1:a:0",
        "-vf", $vf,
        "-c:v", "libx264", "-tune", "stillimage", "-preset", "veryfast", "-crf", "32",
        "-r", "1", "-pix_fmt", "yuv420p",
        "-c:a", "aac", "-b:a", "192k", "-ar", "48000", "-ac", "2",
        "-shortest"
    )
    if ($TrimShort) { $argList += @("-t", ([string]$script:ShortMaxSeconds)) }
    $argList += $OutFile
    Invoke-Ffmpeg -Ffmpeg $Ffmpeg -ArgList $argList -Cancel $Cancel -ProcSlot $ProcSlot -Duration $target -Progress $Progress

    $thumbArgs = @("-y", "-hide_banner", "-loglevel", "error", "-nostdin", "-i", $Image, "-vf", $tvf, "-frames:v", "1", "-q:v", "3", $ThumbFile)
    Invoke-Ffmpeg -Ffmpeg $Ffmpeg -ArgList $thumbArgs -Cancel $Cancel -ProcSlot $ProcSlot -Duration 1 -Progress $null
    if ((Test-Path -LiteralPath $ThumbFile) -and ((Get-Item -LiteralPath $ThumbFile).Length -gt 2MB)) {
        $thumbArgs = @("-y", "-hide_banner", "-loglevel", "error", "-nostdin", "-i", $Image, "-vf", $tvf, "-frames:v", "1", "-q:v", "10", $ThumbFile)
        Invoke-Ffmpeg -Ffmpeg $Ffmpeg -ArgList $thumbArgs -Cancel $Cancel -ProcSlot $ProcSlot -Duration 1 -Progress $null
    }
}

function Invoke-Ffmpeg {
    param(
        [string]$Ffmpeg,
        [string[]]$ArgList,
        [System.Threading.CancellationToken]$Cancel,
        $ProcSlot,
        [double]$Duration,
        $Progress
    )
    $psi = New-Object System.Diagnostics.ProcessStartInfo
    $psi.FileName = $Ffmpeg
    $psi.Arguments = (($ArgList | ForEach-Object { Quote-ProcArg $_ }) -join " ")
    $psi.UseShellExecute = $false
    $psi.RedirectStandardOutput = $true
    $psi.RedirectStandardError = $true
    $psi.CreateNoWindow = $true
    $psi.StandardOutputEncoding = [Text.UTF8Encoding]::new($false)
    $psi.StandardErrorEncoding = [Text.UTF8Encoding]::new($false)
    $proc = New-Object System.Diagnostics.Process
    $proc.StartInfo = $psi
    $null = $proc.Start()
    if ($ProcSlot) { $ProcSlot.Proc = $proc }
    $errPump = New-Object BlankCast.ErrPump
    $errPump.Start($proc.StandardError)
    try {
        while (-not $proc.StandardOutput.EndOfStream) {
            if ($Cancel -and $Cancel.IsCancellationRequested) {
                try { $proc.Kill($true) } catch { try { $proc.Kill() } catch { } }
                throw "Cancelled."
            }
            $line = $proc.StandardOutput.ReadLine()
            if (-not $line) { continue }
            $sec = $null
            if ($line -match '^out_time_us=(\d+)$') { $sec = [double]$Matches[1] / 1000000.0 }
            elseif ($line -match '^out_time_ms=(\d+)$') { $sec = [double]$Matches[1] / 1000000.0 }
            if ($null -ne $sec -and $Duration -gt 0 -and $Progress) {
                $pct = [int][math]::Min(99, [math]::Floor(100.0 * $sec / $Duration))
                $Progress.Percent = $pct
                $prefix = [string]$Progress.Prefix
                if (-not $prefix) { $prefix = "Working" }
                $Progress.Label = "$prefix $pct%"
            }
        }
        $proc.WaitForExit()
        $errPump.Wait()
        if ($Cancel -and $Cancel.IsCancellationRequested) { throw "Cancelled." }
        if ($proc.ExitCode -ne 0) {
            $msg = ($errPump.Lines -join " ").Trim()
            if (-not $msg) { $msg = "ffmpeg exited with code $($proc.ExitCode)." }
            throw $msg
        }
        if ($Progress) { $Progress.Percent = 100; $Progress.Label = ([string]$Progress.Prefix) + " 100%" }
    } finally {
        if ($ProcSlot) { $ProcSlot.Proc = $null }
        if (-not $proc.HasExited) {
            try { $proc.Kill() } catch { }
        }
        $proc.Dispose()
    }
}

function New-Loopback {
    $listener = New-Object System.Net.Sockets.TcpListener([System.Net.IPAddress]::Loopback, 0)
    $listener.Start()
    $port = ([System.Net.IPEndPoint]$listener.LocalEndpoint).Port
    return [pscustomobject]@{ Listener = $listener; Port = $port; Redirect = "http://127.0.0.1:$port/" }
}

function Receive-OAuthCode {
    param($Loop, [string]$ExpectedState, [System.Threading.CancellationToken]$Cancel)
    $listener = $Loop.Listener
    try {
        $deadline = [datetime]::UtcNow.AddMinutes(3)
        while (-not $listener.Pending()) {
            if ($Cancel -and $Cancel.IsCancellationRequested) { throw "Cancelled." }
            if ([datetime]::UtcNow -gt $deadline) { throw "The browser sign-in timed out." }
            Start-Sleep -Milliseconds 150
        }
        $tcp = $listener.AcceptTcpClient()
        try {
            $stream = $tcp.GetStream()
            $stream.ReadTimeout = 5000
            $buffer = New-Object byte[] 16384
            $read = $stream.Read($buffer, 0, $buffer.Length)
            $script:OauthRequestText = [Text.Encoding]::ASCII.GetString($buffer, 0, $read)
            $html = @"
<!DOCTYPE html><html><head><meta charset="utf-8"><title>BlankCast</title></head>
<body style="font-family:Segoe UI,sans-serif;background:#161618;color:#ececec;padding:40px">
<p>BlankCast has the sign-in. You can close this tab.</p>
<p>O BlankCast recebeu o login. Pode fechar esta aba.</p>
</body></html>
"@
            $bytes = [Text.Encoding]::UTF8.GetBytes($html)
            $head = [Text.Encoding]::ASCII.GetBytes("HTTP/1.1 200 OK`r`nContent-Type: text/html; charset=utf-8`r`nContent-Length: $($bytes.Length)`r`nConnection: close`r`n`r`n")
            $stream.Write($head, 0, $head.Length)
            $stream.Write($bytes, 0, $bytes.Length)
            $stream.Flush()
        } finally {
            $tcp.Close()
        }
        $req = $script:OauthRequestText
        $q = @{}
        if ($req -match '\?(\S+)\s') {
            foreach ($pair in ($Matches[1] -split '&')) {
                $bits = $pair -split '=', 2
                if ($bits.Count -eq 2) {
                    $q[$bits[0]] = [Uri]::UnescapeDataString($bits[1])
                }
            }
        }
        if ($q["error"]) { throw ("Google returned: " + $q["error"]) }
        if ($ExpectedState -and $q["state"] -ne $ExpectedState) { throw "Sign-in state did not match. Try again." }
        if (-not $q["code"]) { throw "The browser came back without a code." }
        return $q["code"]
    } finally {
        $listener.Stop()
    }
}

function Invoke-TokenPost([hashtable]$Fields) {
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    $body = ($Fields.GetEnumerator() | ForEach-Object {
        "{0}={1}" -f [Uri]::EscapeDataString([string]$_.Key), [Uri]::EscapeDataString([string]$_.Value)
    }) -join "&"
    $bytes = [Text.Encoding]::ASCII.GetBytes($body)
    return Invoke-RawRequest -Method "POST" -Url "https://oauth2.googleapis.com/token" -Token $null -Body $bytes -ContentType "application/x-www-form-urlencoded" -Headers @{}
}

function Invoke-RawRequest {
    param(
        [string]$Method,
        [string]$Url,
        [string]$Token,
        [byte[]]$Body,
        [string]$ContentType,
        [hashtable]$Headers
    )
    $req = [System.Net.HttpWebRequest]::Create($Url)
    $req.Method = $Method
    $req.Timeout = 1000 * 60 * 30
    $req.ReadWriteTimeout = 1000 * 60 * 30
    $req.AllowAutoRedirect = $false
    $req.UserAgent = "BlankCast/$script:AppVersion"
    try { $req.ServicePoint.Expect100Continue = $false } catch { }
    if ($Token) { $req.Headers["Authorization"] = "Bearer $Token" }
    if ($Headers) {
        foreach ($key in $Headers.Keys) { $req.Headers[$key] = [string]$Headers[$key] }
    }
    if ($null -ne $Body) {
        $req.ContentType = $ContentType
        $req.ContentLength = $Body.Length
        $stream = $req.GetRequestStream()
        $stream.Write($Body, 0, $Body.Length)
        $stream.Close()
    } else {
        $req.ContentLength = 0
    }
    $resp = $null
    try {
        $resp = $req.GetResponse()
    } catch [System.Net.WebException] {
        $resp = $_.Exception.Response
        if (-not $resp) { throw }
    }
    $status = [int]$resp.StatusCode
    $reader = New-Object IO.StreamReader($resp.GetResponseStream())
    $text = $reader.ReadToEnd()
    $reader.Close()
    $location = $resp.Headers["Location"]
    $range = $resp.Headers["Range"]
    $resp.Close()
    return [pscustomobject]@{ Status = $status; Text = $text; Location = $location; Range = $range }
}

function Request-YouTubeAuth {
    param(
        [string]$Root,
        $Client,
        [System.Threading.CancellationToken]$Cancel
    )
    $loop = New-Loopback
    $state = [Guid]::NewGuid().ToString("N")
    $scope = "https://www.googleapis.com/auth/youtube.upload https://www.googleapis.com/auth/youtube.readonly"
    $url = "https://accounts.google.com/o/oauth2/v2/auth?response_type=code" +
        "&client_id=" + [Uri]::EscapeDataString($Client.ClientId) +
        "&redirect_uri=" + [Uri]::EscapeDataString($loop.Redirect) +
        "&scope=" + [Uri]::EscapeDataString($scope) +
        "&access_type=offline&prompt=select_account%20consent&include_granted_scopes=true" +
        "&state=" + $state
    Start-Process $url | Out-Null
    $code = Receive-OAuthCode -Loop $loop -ExpectedState $state -Cancel $Cancel
    $token = Invoke-TokenPost @{
        code          = $code
        client_id     = $Client.ClientId
        client_secret = $Client.ClientSecret
        redirect_uri  = $loop.Redirect
        grant_type    = "authorization_code"
    }
    if ($token.Status -ne 200) { throw ("Google token exchange failed: " + $token.Text) }
    $auth = $token.Text | ConvertFrom-Json
    if (-not $auth.refresh_token) { throw "Google did not return a refresh token. Remove BlankCast at myaccount.google.com/permissions and sign in again." }
    $account = [pscustomobject]@{
        channelId     = ""
        title         = ""
        handle        = ""
        refresh_token = [string]$auth.refresh_token
        access_token  = [string]$auth.access_token
        expires_at    = ([datetime]::UtcNow.AddSeconds([int]$auth.expires_in)).ToString("o")
    }
    $me = Get-MineChannel -Token $account.access_token
    $account.channelId = [string]$me.id
    $account.title = [string]$me.snippet.title
    $handle = [string]$me.snippet.customUrl
    if ($handle -and -not $handle.StartsWith("@")) { $handle = "@$handle" }
    $account.handle = $handle
    Save-Account -Root $Root -Account $account | Out-Null
    Set-ActiveAccountId -Root $Root -ChannelId $account.channelId
    return $account
}

function Get-MineChannel([string]$Token) {
    $res = Invoke-RawRequest -Method "GET" -Url "https://www.googleapis.com/youtube/v3/channels?part=snippet&mine=true" -Token $Token -Body $null -ContentType "" -Headers @{}
    if ($res.Status -ne 200) { throw ("Could not read the channel: " + $res.Text) }
    $json = $res.Text | ConvertFrom-Json
    if (-not $json.items -or $json.items.Count -lt 1) { throw "This Google account has no YouTube channel." }
    return $json.items[0]
}

function Update-AccessToken {
    param([string]$Root, $Account, $Client)
    $fresh = $false
    if ($Account.access_token -and $Account.expires_at) {
        try {
            $exp = [datetime]::Parse($Account.expires_at).ToUniversalTime()
            $fresh = $exp -gt [datetime]::UtcNow.AddMinutes(2)
        } catch { $fresh = $false }
    }
    if ($fresh) { return $Account }
    $token = Invoke-TokenPost @{
        client_id     = $Client.ClientId
        client_secret = $Client.ClientSecret
        refresh_token = $Account.refresh_token
        grant_type    = "refresh_token"
    }
    if ($token.Status -ne 200) { throw ("Could not refresh the sign-in: " + $token.Text) }
    $auth = $token.Text | ConvertFrom-Json
    $Account.access_token = [string]$auth.access_token
    $Account.expires_at = ([datetime]::UtcNow.AddSeconds([int]$auth.expires_in)).ToString("o")
    if ($auth.refresh_token) { $Account.refresh_token = [string]$auth.refresh_token }
    Save-Account -Root $Root -Account $Account | Out-Null
    return $Account
}

function Get-ApiMessage([string]$Text) {
    try {
        $json = $Text | ConvertFrom-Json
        if ($json.error.message) { return [string]$json.error.message }
    } catch { }
    if ($Text -and $Text.Length -gt 600) { return $Text.Substring(0, 600) }
    return $Text
}

function New-UploadBody {
    param([string]$Privacy, [bool]$Kids, [bool]$Synthetic, [string]$Description)
    $title = Get-BlankTitle
    $desc = $Description
    if ([string]::IsNullOrWhiteSpace($desc)) { $desc = [string][char]0x3164 }
    $obj = [ordered]@{
        snippet = [ordered]@{
            title       = $title
            description = $desc
            categoryId  = "10"
        }
        status = [ordered]@{
            privacyStatus           = $Privacy
            embeddable              = $true
            license                 = "youtube"
            publicStatsViewable     = $false
            selfDeclaredMadeForKids = [bool]$Kids
            containsSyntheticMedia  = [bool]$Synthetic
        }
        paidProductPlacementDetails = [ordered]@{
            hasPaidProductPlacement = $false
        }
    }
    return ($obj | ConvertTo-Json -Depth 6 -Compress)
}

function Send-YouTubeVideo {
    param(
        [string]$Root,
        $Account,
        $Client,
        [string]$File,
        [string]$Thumb,
        [string]$Privacy,
        [bool]$Kids,
        [bool]$Synthetic,
        [bool]$Notify,
        [string]$Description,
        [System.Threading.CancellationToken]$Cancel,
        $Progress
    )
    $Account = Update-AccessToken -Root $Root -Account $Account -Client $Client
    $info = Get-Item -LiteralPath $File
    $total = [int64]$info.Length
    $notifyBit = "false"
    if ($Notify) { $notifyBit = "true" }
    $bodyJson = New-UploadBody -Privacy $Privacy -Kids $Kids -Synthetic $Synthetic -Description $Description
    $startUrl = "https://www.googleapis.com/upload/youtube/v3/videos?uploadType=resumable&part=snippet,status,paidProductPlacementDetails&notifySubscribers=$notifyBit"
    $bodyBytes = [Text.Encoding]::UTF8.GetBytes($bodyJson)
    $headers = @{
        "X-Upload-Content-Length" = [string]$total
        "X-Upload-Content-Type"   = "video/mp4"
    }
    $start = Invoke-RawRequest -Method "POST" -Url $startUrl -Token $Account.access_token -Body $bodyBytes -ContentType "application/json; charset=UTF-8" -Headers $headers
    if ($start.Status -eq 400 -and $start.Text -match "paidProductPlacement|containsSyntheticMedia") {
        $slim = $bodyJson | ConvertFrom-Json
        $retryObj = [ordered]@{
            snippet = $slim.snippet
            status  = [ordered]@{
                privacyStatus           = $Privacy
                embeddable              = $true
                license                 = "youtube"
                publicStatsViewable     = $false
                selfDeclaredMadeForKids = [bool]$Kids
            }
        }
        $startUrl = "https://www.googleapis.com/upload/youtube/v3/videos?uploadType=resumable&part=snippet,status&notifySubscribers=$notifyBit"
        $bodyBytes = [Text.Encoding]::UTF8.GetBytes(($retryObj | ConvertTo-Json -Depth 6 -Compress))
        $start = Invoke-RawRequest -Method "POST" -Url $startUrl -Token $Account.access_token -Body $bodyBytes -ContentType "application/json; charset=UTF-8" -Headers $headers
    }
    if ($start.Status -ge 400 -or -not $start.Location) {
        throw ("Upload did not start: " + (Get-ApiMessage $start.Text))
    }
    $session = $start.Location
    $chunk = 8MB
    $fs = [IO.File]::Open($File, [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]::Read)
    try {
        $offset = [int64]0
        while ($offset -lt $total) {
            if ($Cancel -and $Cancel.IsCancellationRequested) { throw "Cancelled." }
            $len = [int][math]::Min($chunk, $total - $offset)
            $buf = New-Object byte[] $len
            $got = 0
            while ($got -lt $len) {
                $n = $fs.Read($buf, $got, $len - $got)
                if ($n -le 0) { throw "The preview file ended early." }
                $got += $n
            }
            $end = $offset + $len - 1
            $range = "bytes ${offset}-${end}/${total}"
            $putHeaders = @{ "Content-Range" = $range }
            $attempt = 0
            $put = $null
            while ($attempt -lt 3) {
                $attempt++
                $put = Invoke-RawRequest -Method "PUT" -Url $session -Token $Account.access_token -Body $buf -ContentType "video/mp4" -Headers $putHeaders
                if ($put.Status -eq 401 -and $attempt -eq 1) {
                    $Account = Update-AccessToken -Root $Root -Account $Account -Client $Client
                    continue
                }
                if ($put.Status -ge 500) { Start-Sleep -Seconds (2 * $attempt); continue }
                break
            }
            if ($put.Status -eq 200 -or $put.Status -eq 201) {
                if ($Progress) { $Progress.Percent = 100; $Progress.Label = "Uploading 100%" }
                $video = $put.Text | ConvertFrom-Json
                $thumbNote = ""
                if ($Thumb -and (Test-Path -LiteralPath $Thumb)) {
                    $thumbNote = Send-YouTubeThumb -Token $Account.access_token -VideoId $video.id -Thumb $Thumb
                }
                return [pscustomobject]@{
                    Id        = [string]$video.id
                    Url       = ("https://www.youtube.com/watch?v=" + $video.id)
                    ThumbNote = $thumbNote
                    Title     = [string]$video.snippet.title
                }
            }
            if ($put.Status -eq 308) {
                $offset = $end + 1
                if ($put.Range -match 'bytes=0-(\d+)') { $offset = [int64]$Matches[1] + 1 }
                if ($Progress -and $total -gt 0) {
                    $pctUp = [int][math]::Min(99, [math]::Floor(100.0 * $offset / $total))
                    $Progress.Percent = $pctUp
                    $Progress.Label = "Uploading $pctUp%"
                }
                continue
            }
            throw ("Upload failed ({0}): {1}" -f $put.Status, (Get-ApiMessage $put.Text))
        }
    } finally {
        $fs.Dispose()
    }
    throw "Upload ended before YouTube accepted the file."
}

function Send-YouTubeThumb {
    param([string]$Token, [string]$VideoId, [string]$Thumb)
    $bytes = [IO.File]::ReadAllBytes($Thumb)
    $url = "https://www.googleapis.com/upload/youtube/v3/thumbnails/set?videoId=$VideoId&uploadType=media"
    $res = Invoke-RawRequest -Method "POST" -Url $url -Token $Token -Body $bytes -ContentType "image/jpeg" -Headers @{}
    if ($res.Status -ge 400) {
        return ("Thumbnail was not set: " + (Get-ApiMessage $res.Text))
    }
    return ""
}

function Install-FfmpegWinget {
    $winget = Get-Command winget -ErrorAction SilentlyContinue
    if (-not $winget) { throw "winget is not on this PC. Install ffmpeg from https://ffmpeg.org/download.html and reopen BlankCast." }
    $p = Start-Process -FilePath $winget.Source -ArgumentList @(
        "install", "--id", "Gyan.FFmpeg", "-e",
        "--accept-source-agreements", "--accept-package-agreements", "--disable-interactivity"
    ) -Wait -PassThru -NoNewWindow
    if ($p.ExitCode -ne 0) { throw "winget exited with code $($p.ExitCode)." }
}

function Invoke-SelfTest([string]$Root) {
    $fails = @()
    $title = Get-BlankTitle
    $codes = @($title.ToCharArray() | ForEach-Object { [int]$_ })
    $expect = (@(0x3164) * 10) + @(32) + (@(0x3164) * 6)
    if (($codes -join ",") -ne ($expect -join ",")) { $fails += "blank title codepoints" }
    $dash = [char]0x2014
    $good = Parse-Chapters -Text ("00:00 {0} Sunset Convenience`n02:44 {0} Tokyo Lemonade`n1:02:15 {0} Mango Skyline" -f $dash) -Duration 5499
    if ($good.Errors.Count -gt 0) { $fails += ("good chapters: " + ($good.Errors -join "; ")) }
    if ($good.Items.Count -ne 3 -or $good.Items[1].Sec -ne 164 -or $good.Items[2].Sec -ne 3735) { $fails += "chapter times parsed wrong" }
    $gap = Parse-Chapters -Text "0:00 A`n0:05 B`n0:20 C"
    if ($gap.Errors.Count -lt 1) { $fails += "short gap was accepted" }
    $first = Parse-Chapters -Text "0:01 A`n0:20 B`n0:40 C"
    if (($first.Errors -join " ") -notmatch "00:00") { $fails += "missing 00:00 was accepted" }
    $ff = Find-Tool "ffmpeg"
    $fp = Find-Tool "ffprobe"
    if (-not $ff -or -not $fp) { $fails += "ffmpeg or ffprobe not found" }
    else {
        $dir = Join-Path $Root "work"
        if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Path $dir | Out-Null }
        $png = Join-Path $dir "selftest.png"
        $wav = Join-Path $dir "selftest.wav"
        $mp4 = Join-Path $dir "selftest.mp4"
        $short = Join-Path $dir "selftest-short.mp4"
        $thumb = Join-Path $dir "selftest-thumb.jpg"
        Add-Type -AssemblyName System.Drawing
        $bmp = New-Object System.Drawing.Bitmap 320, 180
        $g = [System.Drawing.Graphics]::FromImage($bmp)
        $g.Clear([System.Drawing.Color]::FromArgb(30, 40, 60))
        $bmp.Save($png, [System.Drawing.Imaging.ImageFormat]::Png)
        $g.Dispose(); $bmp.Dispose()
        $cts = New-Object System.Threading.CancellationTokenSource
        $slot = @{ Proc = $null }
        & $ff -y -hide_banner -loglevel error -f lavfi -i "sine=frequency=440:sample_rate=48000:duration=1" -c:a pcm_s16le $wav
        if ($LASTEXITCODE -ne 0) { $fails += "could not make the test tone" }
        else {
            Invoke-StillMux -Ffmpeg $ff -Image $png -Audio $wav -OutFile $mp4 -ThumbFile $thumb -Format video -TrimShort $false -Duration 1 -Cancel $cts.Token -ProcSlot $slot -Progress $null
            $dur = Get-MediaDuration -Ffprobe $fp -Path $mp4
            if ($dur -lt 0.8 -or $dur -gt 1.6) { $fails += "mux duration $dur" }
            if (-not (Test-Path $thumb)) { $fails += "thumb missing" }
            $shortThumb = Join-Path $dir "selftest-short-thumb.jpg"
            Invoke-StillMux -Ffmpeg $ff -Image $png -Audio $wav -OutFile $short -ThumbFile $shortThumb -Format short -TrimShort $false -Duration 1 -Cancel $cts.Token -ProcSlot $slot -Progress $null
            $probe = & $fp -v error -select_streams v:0 -show_entries stream=width,height -of csv=p=0 -- $short
            $bits = ($probe | Select-Object -First 1) -split ","
            if ([int]$bits[1] -le [int]$bits[0]) { $fails += "short frame is not vertical ($probe)" }
        }
        Remove-Item -LiteralPath $png, $wav, $mp4, $short, $thumb, (Join-Path $dir "selftest-short-thumb.jpg") -ErrorAction SilentlyContinue
    }
    if ($fails.Count -gt 0) {
        $fails | ForEach-Object { Write-Output $_ }
        return 1
    }
    Write-Output "selftest ok"
    return 0
}
