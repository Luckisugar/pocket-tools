function Get-YtToFileFile {
    param(
        [Parameter(Mandatory)][string]$Url,
        [Parameter(Mandatory)][string]$OutFile,
        [scriptblock]$OnLog = { param($m) Write-Host $m }
    )
    try {
        Import-Module BitsTransfer -ErrorAction Stop
        Start-BitsTransfer -Source $Url -Destination $OutFile -ErrorAction Stop
        & $OnLog '[deps] Downloaded via BITS'
        return
    } catch {
        & $OnLog '[deps] BITS unavailable, using Invoke-WebRequest...'
        Invoke-WebRequest -Uri $Url -OutFile $OutFile -UseBasicParsing
    }
}

function Install-YtToFileDeno {
    param(
        [Parameter(Mandatory)]$Paths,
        [scriptblock]$OnLog = { param($m) Write-Host $m }
    )

    Ensure-YtToFileFolders -Paths $Paths
    try {
        [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    } catch {}

    # Official Windows x64 zip from denoland releases
    $denoUrl = 'https://github.com/denoland/deno/releases/latest/download/deno-x86_64-pc-windows-msvc.zip'
    $zip = Join-Path $Paths.Temp 'deno-win64.zip'
    $extract = Join-Path $Paths.Temp 'deno-extract'
    & $OnLog '[deps] Downloading Deno (JS runtime for yt-dlp / YouTube)...'
    try {
        if (Test-Path -LiteralPath $extract) {
            Remove-Item -LiteralPath $extract -Recurse -Force -ErrorAction SilentlyContinue
        }
        New-Item -ItemType Directory -Path $extract -Force | Out-Null
        Get-YtToFileFile -Url $denoUrl -OutFile $zip -OnLog $OnLog

        $len = (Get-Item -LiteralPath $zip).Length
        if ($len -lt 1MB) {
            throw "deno zip too small ($len bytes) - download likely incomplete"
        }
        & $OnLog ("[deps] deno zip size={0:N0} bytes. Extracting..." -f $len)
        Expand-Archive -LiteralPath $zip -DestinationPath $extract -Force

        $bin = Get-ChildItem -Path $extract -Recurse -Filter 'deno.exe' -ErrorAction SilentlyContinue |
            Select-Object -First 1
        if (-not $bin) { throw 'deno.exe not found inside zip' }

        # Place next to yt-dlp.exe so yt-dlp can find it; also used via --js-runtimes
        Copy-Item -LiteralPath $bin.FullName -Destination $Paths.Deno -Force
        & $OnLog "[deps] Deno OK -> $($Paths.Deno)"
        try {
            $v = & $Paths.Deno --version 2>&1 | Select-Object -First 1
            if ($v) { & $OnLog "[deps] $v" }
        } catch {}
        return $true
    } catch {
        & $OnLog "[deps] Deno FAILED: $($_.Exception.Message)"
        throw
    } finally {
        Remove-Item -LiteralPath $zip -Force -ErrorAction SilentlyContinue
        Remove-Item -LiteralPath $extract -Recurse -Force -ErrorAction SilentlyContinue
    }
}

function Install-YtToFileDeps {
    param(
        [Parameter(Mandatory)]$Paths,
        [scriptblock]$OnLog = { param($m) Write-Host $m }
    )

    Ensure-YtToFileFolders -Paths $Paths
    & $OnLog '[deps] Installing yt-dlp + ffmpeg + Deno into vendor\ (portable, no admin)...'

    try {
        [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    } catch {}

    # --- yt-dlp ---
    $ytUrl = 'https://github.com/yt-dlp/yt-dlp/releases/latest/download/yt-dlp.exe'
    $ytTmp = Join-Path $Paths.Temp 'yt-dlp.exe.download'
    & $OnLog '[deps] Downloading yt-dlp.exe from GitHub...'
    try {
        Invoke-WebRequest -Uri $ytUrl -OutFile $ytTmp -UseBasicParsing
        Move-Item -LiteralPath $ytTmp -Destination $Paths.YtDlp -Force
        & $OnLog "[deps] yt-dlp OK -> $($Paths.YtDlp)"
    } catch {
        & $OnLog "[deps] yt-dlp FAILED: $($_.Exception.Message)"
        throw
    }

    # --- Deno (required for full YouTube format extraction / kills JS runtime warning) ---
    Install-YtToFileDeno -Paths $Paths -OnLog $OnLog

    # --- ffmpeg (yt-dlp's own Windows GPL build - reliable GitHub release) ---
    $ffUrl = 'https://github.com/yt-dlp/FFmpeg-Builds/releases/download/latest/ffmpeg-master-latest-win64-gpl.zip'
    $zip = Join-Path $Paths.Temp 'ffmpeg-win64.zip'
    $extract = Join-Path $Paths.Temp 'ffmpeg-extract'
    & $OnLog '[deps] Downloading ffmpeg (GitHub, may take a minute)...'
    try {
        if (Test-Path -LiteralPath $extract) {
            Remove-Item -LiteralPath $extract -Recurse -Force -ErrorAction SilentlyContinue
        }
        New-Item -ItemType Directory -Path $extract -Force | Out-Null

        Get-YtToFileFile -Url $ffUrl -OutFile $zip -OnLog $OnLog

        $len = (Get-Item -LiteralPath $zip).Length
        if ($len -lt 1MB) {
            throw "ffmpeg zip too small ($len bytes) - download likely incomplete"
        }
        & $OnLog ("[deps] zip size={0:N0} bytes. Extracting..." -f $len)
        Expand-Archive -LiteralPath $zip -DestinationPath $extract -Force

        $ffBin = Get-ChildItem -Path $extract -Recurse -Filter 'ffmpeg.exe' -ErrorAction SilentlyContinue |
            Select-Object -First 1
        if (-not $ffBin) { throw 'ffmpeg.exe not found inside zip' }

        $binDir = $ffBin.Directory.FullName
        foreach ($name in @('ffmpeg.exe', 'ffprobe.exe', 'ffplay.exe')) {
            $src = Join-Path $binDir $name
            if (Test-Path -LiteralPath $src) {
                Copy-Item -LiteralPath $src -Destination (Join-Path $Paths.FfmpegDir $name) -Force
            }
        }
        & $OnLog "[deps] ffmpeg OK -> $($Paths.Ffmpeg)"
    } catch {
        & $OnLog "[deps] ffmpeg FAILED: $($_.Exception.Message)"
        throw
    } finally {
        Remove-Item -LiteralPath $zip -Force -ErrorAction SilentlyContinue
        Remove-Item -LiteralPath $extract -Recurse -Force -ErrorAction SilentlyContinue
        Remove-Item -LiteralPath $ytTmp -Force -ErrorAction SilentlyContinue
    }

    & $OnLog '[deps] Done. Re-run Preflight.'
    return $true
}

function Update-YtDlp {
    param(
        [Parameter(Mandatory)]$Paths,
        [scriptblock]$OnLog = { param($m) Write-Host $m }
    )
    $yt = Resolve-YtDlpPath -Paths $Paths
    if (-not $yt) {
        & $OnLog '[deps] yt-dlp missing - run Install deps first.'
        return $false
    }
    & $OnLog '[deps] yt-dlp -U ...'
    try {
        $out = & $yt -U 2>&1 | Out-String
        & $OnLog $out.Trim()
        return $true
    } catch {
        & $OnLog "[deps] update failed: $($_.Exception.Message)"
        return $false
    }
}
