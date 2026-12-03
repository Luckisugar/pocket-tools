function Get-WeqPlaybackDevices {
    $list = New-Object System.Collections.Generic.List[object]
    $render = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\MMDevices\Audio\Render'
    if (-not (Test-Path -LiteralPath $render)) { return $list }
    Get-ChildItem -LiteralPath $render -ErrorAction SilentlyContinue | ForEach-Object {
        try {
            $ip = Get-ItemProperty -LiteralPath $_.PSPath -ErrorAction Stop
            $state = [int]$ip.DeviceState
            $active = (($state -band 1) -eq 1)
            $disabled = (($state -band 2) -eq 2)
            $notPresent = (($state -band 4) -eq 4)
            if ($notPresent -or $disabled) { return }
            $propPath = Join-Path $_.PSPath 'Properties'
            $name = $null
            try {
                $p = Get-ItemProperty -LiteralPath $propPath -ErrorAction Stop
                $name = $p.'{a45c254e-df1c-4efd-8020-67d146a850e0},2'
                if (-not $name) {
                    $hit = $p.PSObject.Properties | Where-Object { $_.Name -like '*a45c254e-df1c-4efd-8020-67d146a850e0},2' } | Select-Object -First 1
                    if ($hit) { $name = [string]$hit.Value }
                }
            } catch { }
            if (-not $name) { $name = $_.PSChildName }
            [void]$list.Add([pscustomobject]@{
                    Id     = $_.PSChildName
                    Name   = [string]$name
                    Active = $active
                    State  = $state
                })
        } catch { }
    }
    $grouped = $list | Group-Object Name
    foreach ($g in $grouped) {
        if ($g.Count -lt 2) { continue }
        foreach ($item in $g.Group) {
            $short = $item.Id.Trim('{}')
            if ($short.Length -gt 8) { $short = $short.Substring(0, 8) }
            $item.Name = '{0} [{1}]' -f $item.Name, $short
        }
    }
    return @($list | Sort-Object Name)
}

function Initialize-WeqCoreAudio {
    if ($script:WeqAudioReady) { return $true }
    if ('WeqCoreAudio' -as [type]) {
        $script:WeqAudioReady = $true
        return $true
    }
    $code = @'
using System;
using System.Runtime.InteropServices;

public static class WeqCoreAudio {
    [ComImport, Guid("BCDE0395-E52F-467C-8E3D-C4579291692E")]
    private class MMDeviceEnumeratorCom {}

    [Guid("A95664D2-9614-4F35-A746-DE8DB63617E6"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    private interface IMMDeviceEnumerator {
        int EnumAudioEndpoints(int dataFlow, int stateMask, out IntPtr devices);
        int GetDefaultAudioEndpoint(int dataFlow, int role, out IMMDevice device);
        int GetDevice(string id, out IMMDevice device);
        int RegisterEndpointNotificationCallback(IntPtr client);
        int UnregisterEndpointNotificationCallback(IntPtr client);
    }

    [Guid("D666063F-1587-4E43-81F1-B948E807363F"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    private interface IMMDevice {
        int Activate(ref Guid iid, int dwClsCtx, IntPtr pActivationParams, [MarshalAs(UnmanagedType.IUnknown)] out object ppInterface);
        int OpenPropertyStore(int stgmAccess, out IntPtr ppProperties);
        int GetId([MarshalAs(UnmanagedType.LPWStr)] out string ppstrId);
        int GetState(out int pdwState);
    }

    [Guid("5CDF2C82-841E-4546-9722-0CF74078229A"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    private interface IAudioEndpointVolume {
        int RegisterControlChangeNotify(IntPtr p);
        int UnregisterControlChangeNotify(IntPtr p);
        int GetChannelCount(out uint count);
        int SetMasterVolumeLevel(float levelDB, Guid guid);
        int SetMasterVolumeLevelScalar(float level, Guid guid);
        int GetMasterVolumeLevel(out float levelDB);
        int GetMasterVolumeLevelScalar(out float level);
        int SetChannelVolumeLevel(uint nChannel, float fLevelDB, Guid guid);
        int SetChannelVolumeLevelScalar(uint nChannel, float fLevel, Guid guid);
        int GetChannelVolumeLevel(uint nChannel, out float pfLevelDB);
        int GetChannelVolumeLevelScalar(uint nChannel, out float pfLevel);
        int SetMute([MarshalAs(UnmanagedType.Bool)] bool bMute, Guid guid);
        int GetMute(out bool pbMute);
    }

    private static IAudioEndpointVolume GetVolume() {
        IMMDeviceEnumerator en = (IMMDeviceEnumerator)new MMDeviceEnumeratorCom();
        IMMDevice dev;
        int hr = en.GetDefaultAudioEndpoint(0, 0, out dev);
        if (hr != 0 || dev == null) throw new InvalidOperationException("No default playback device.");
        Guid iid = new Guid("5CDF2C82-841E-4546-9722-0CF74078229A");
        object obj;
        hr = dev.Activate(ref iid, 1, IntPtr.Zero, out obj);
        if (hr != 0 || obj == null) throw new InvalidOperationException("Could not open endpoint volume.");
        return (IAudioEndpointVolume)obj;
    }

    public static int GetVolumePercent() {
        IAudioEndpointVolume v = GetVolume();
        float s;
        v.GetMasterVolumeLevelScalar(out s);
        if (s < 0f) s = 0f;
        if (s > 1f) s = 1f;
        return (int)Math.Round(s * 100.0);
    }

    public static void SetVolumePercent(int percent) {
        if (percent < 0) percent = 0;
        if (percent > 100) percent = 100;
        IAudioEndpointVolume v = GetVolume();
        Guid g = Guid.Empty;
        v.SetMasterVolumeLevelScalar(percent / 100f, g);
    }

    public static bool GetMute() {
        IAudioEndpointVolume v = GetVolume();
        bool m;
        v.GetMute(out m);
        return m;
    }

    public static void SetMute(bool mute) {
        IAudioEndpointVolume v = GetVolume();
        Guid g = Guid.Empty;
        v.SetMute(mute, g);
    }
}
'@
    try {
        Add-Type -TypeDefinition $code -Language CSharp -ErrorAction Stop | Out-Null
        $script:WeqAudioReady = $true
        return $true
    } catch {
        $script:WeqAudioReady = $false
        $script:WeqAudioError = $_.Exception.Message
        return $false
    }
}

function Get-WeqMasterVolume {
    if (-not (Initialize-WeqCoreAudio)) { return $null }
    try { return [WeqCoreAudio]::GetVolumePercent() } catch { return $null }
}

function Set-WeqMasterVolume {
    param([int]$Percent)
    if (-not (Initialize-WeqCoreAudio)) { return $false }
    try {
        [WeqCoreAudio]::SetVolumePercent($Percent)
        return $true
    } catch {
        return $false
    }
}

function Get-WeqMute {
    if (-not (Initialize-WeqCoreAudio)) { return $null }
    try { return [WeqCoreAudio]::GetMute() } catch { return $null }
}

function Set-WeqMute {
    param([bool]$Mute)
    if (-not (Initialize-WeqCoreAudio)) { return $false }
    try {
        [WeqCoreAudio]::SetMute($Mute)
        return $true
    } catch {
        return $false
    }
}
