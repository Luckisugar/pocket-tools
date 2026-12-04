param($Root, $Job, $Bus, $Gate, $Cancel, $ProcSlot, $Progress)

Set-Location $Root
. (Join-Path $Root "src\Lib\Core.ps1")

function Push-Msg([string]$Kind, [string]$Text, $Extra) {
    $msg = [pscustomobject]@{ Kind = $Kind; Text = $Text; Extra = $Extra }
    [System.Threading.Monitor]::Enter($Gate)
    try { $Bus.Add($msg) } finally { [System.Threading.Monitor]::Exit($Gate) }
}

try {
    switch ($Job.Op) {
        "auth" {
            Push-Msg "log" "Waiting for the browser sign-in." $null
            $account = Request-YouTubeAuth -Root $Root -Client $Job.Client -Cancel $Cancel
            $label = Get-AccountLabel $account
            Push-Msg "log" ("Signed in: " + $label) $null
            Push-Msg "log" "While the Google consent screen stays in Testing, this sign-in lasts about 7 days. Then add the account again." $null
            Push-Msg "log" "A free YouTube API quota is about six uploads a day." $null
            Push-Msg "accounts" "" $account.channelId
        }
        "mux" {
            Push-Msg "log" "Building the preview." $null
            $clips = @(@($Job.Clips) | Where-Object { $_ })
            $audios = @(@($Job.Audios) | Where-Object { $_ })
            if ($audios.Count -eq 0 -and $Job.Audio) { $audios = @($Job.Audio) }
            if ($clips.Count -gt 0) {
                $null = Invoke-ClipJoin -Ffmpeg $Job.Ffmpeg -Clips $clips -Audios $audios -OutFile $Job.OutFile -ThumbFile $Job.ThumbFile -Format $Job.Format -TrimShort $Job.Trim -Duration $Job.Duration -Cancel $Cancel -ProcSlot $ProcSlot -Progress $Progress
            } else {
                $null = Invoke-StillMux -Ffmpeg $Job.Ffmpeg -Image $Job.Image -Audios $audios -OutFile $Job.OutFile -ThumbFile $Job.ThumbFile -Format $Job.Format -TrimShort $Job.Trim -Duration $Job.Duration -Cancel $Cancel -ProcSlot $ProcSlot -Progress $Progress
            }
            $size = (Get-Item -LiteralPath $Job.OutFile).Length
            Push-Msg "log" ("Preview ready. " + (Format-ByteSize $size)) $null
            Push-Msg "preview" "" ([pscustomobject]@{
                Video = $Job.OutFile
                Thumb = $Job.ThumbFile
                Size  = $size
                Format = $Job.Format
                Trim = [bool]$Job.Trim
                AudioSig = $Job.AudioSig
                ClipSig = $Job.ClipSig
                Image = $Job.Image
                ImageTicks = $Job.ImageTicks
            })
        }
        "upload" {
            Push-Msg "log" "Uploading to YouTube." $null
            if ($Progress) { $Progress.Prefix = "Uploading" }
            $result = Send-YouTubeVideo -Root $Root -Account $Job.Account -Client $Job.Client -File $Job.File -Thumb $Job.Thumb -Privacy $Job.Privacy -Kids $Job.Kids -Synthetic $Job.Synthetic -Notify $Job.Notify -Description $Job.Description -Cancel $Cancel -Progress $Progress
            Push-Msg "log" ("Uploaded " + $result.Url) $null
            if ($result.ThumbNote) { Push-Msg "log" $result.ThumbNote $null }
            else { Push-Msg "log" "Custom thumbnail set. The video frame is the same picture." $null }
            Push-Msg "log" "YouTube still shows the view count, the date, and the length. Processing can take a while before the link plays." $null
            if ($Job.Format -eq "short") {
                Push-Msg "log" ("Shorts link, after processing: https://www.youtube.com/shorts/" + $result.Id) $null
            }
            Push-Msg "done" $result.Url $result.Id
        }
        "winget" {
            Push-Msg "log" "Installing ffmpeg with winget." $null
            Install-FfmpegWinget
            Push-Msg "log" "ffmpeg install finished. Running Preflight again." $null
            Push-Msg "preflight" "" $null
        }
        default { throw "Unknown job $($Job.Op)" }
    }
} catch {
    $stack = $_.ScriptStackTrace
    Push-Msg "error" $_.Exception.Message $stack
} finally {
    Push-Msg "busy" "0" $null
}
