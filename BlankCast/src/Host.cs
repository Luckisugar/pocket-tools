using System;
using System.Diagnostics;
using System.IO;
using System.Windows.Forms;

// Double-click host. The window is still the PowerShell app in src\.
internal static class Host
{
    private static string LogRoot;

    [STAThread]
    private static int Main()
    {
        string root = AppDomain.CurrentDomain.BaseDirectory;
        LogRoot = root;
        string script = Path.Combine(root, "src", "BlankCast.ps1");
        Log(root, "start script=" + script);
        if (!File.Exists(script))
        {
            MessageBox.Show(
                "BlankCast.ps1 is not next to this program.",
                "BlankCast",
                MessageBoxButtons.OK,
                MessageBoxIcon.Error);
            return 1;
        }

        string shell = FindShell();
        Log(root, "shell=" + (shell == null ? "(none)" : shell));
        if (shell == null)
        {
            MessageBox.Show(
                "PowerShell was not found.",
                "BlankCast",
                MessageBoxButtons.OK,
                MessageBoxIcon.Error);
            return 1;
        }

        ProcessStartInfo psi = new ProcessStartInfo();
        psi.FileName = shell;
        psi.Arguments = "-NoProfile -STA -WindowStyle Hidden -File \"" + script + "\"";
        psi.WorkingDirectory = root;
        psi.UseShellExecute = false;
        psi.CreateNoWindow = true;
        try
        {
            Process child = Process.Start(psi);
            Log(root, "child=" + child.Id);
            child.WaitForExit();
            Log(root, "child-exit=" + child.ExitCode);
            return child.ExitCode;
        }
        catch (Exception ex)
        {
            Log(root, "start-failed " + ex.Message);
            MessageBox.Show(ex.Message, "BlankCast", MessageBoxButtons.OK, MessageBoxIcon.Error);
            return 1;
        }
    }

    private static void Log(string root, string line)
    {
        try
        {
            string dir = Path.Combine(root, "logs");
            Directory.CreateDirectory(dir);
            File.AppendAllText(
                Path.Combine(dir, "host.log"),
                DateTime.Now.ToString("HH:mm:ss ") + line + Environment.NewLine);
        }
        catch (Exception)
        {
        }
    }

    private static string FindShell()
    {
        string programFiles = Environment.GetFolderPath(Environment.SpecialFolder.ProgramFiles);
        string bundled = Path.Combine(programFiles, "PowerShell", "7", "pwsh.exe");
        if (IsRealFile(bundled)) return bundled;

        string best = null;
        Version bestVersion = null;
        string apps = Path.Combine(programFiles, "WindowsApps");
        try
        {
            foreach (string dir in Directory.GetDirectories(apps, "Microsoft.PowerShell_*"))
            {
                if (dir.IndexOf("neutral", StringComparison.OrdinalIgnoreCase) >= 0) continue;
                string exe = Path.Combine(dir, "pwsh.exe");
                if (!IsRealFile(exe))
                {
                    Log(LogRoot, "skip " + exe);
                    continue;
                }
                string name = Path.GetFileName(dir);
                string[] parts = name.Split('_');
                Version version;
                if (parts.Length < 2 || !Version.TryParse(parts[1], out version)) version = new Version(0, 0);
                if (bestVersion == null || version > bestVersion)
                {
                    best = exe;
                    bestVersion = version;
                }
            }
        }
        catch (Exception ex)
        {
            Log(LogRoot, "windowsapps " + ex.Message);
        }
        if (best != null) return best;

        string path = Environment.GetEnvironmentVariable("PATH");
        if (!string.IsNullOrEmpty(path))
        {
            foreach (string dir in path.Split(';'))
            {
                if (string.IsNullOrEmpty(dir)) continue;
                try
                {
                    string exe = Path.Combine(dir.Trim(), "pwsh.exe");
                    if (CanStart(exe)) return exe;
                }
                catch (Exception)
                {
                }
            }
        }

        string windows = Path.Combine(
            Environment.SystemDirectory,
            "WindowsPowerShell",
            "v1.0",
            "powershell.exe");
        if (IsRealFile(windows)) return windows;
        return null;
    }

    private static bool IsRealFile(string path)
    {
        try
        {
            FileInfo info = new FileInfo(path);
            return info.Exists && info.Length > 0;
        }
        catch (Exception)
        {
            return false;
        }
    }

    // Store aliases are zero-byte files that still start pwsh.
    private static bool CanStart(string path)
    {
        try
        {
            return File.Exists(path);
        }
        catch (Exception)
        {
            return false;
        }
    }
}
