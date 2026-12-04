// SunoFile.exe - no console. Sits next to src\SunoFile.ps1.
// Build: build-exe.bat
// Unsigned build. SmartScreen may say unknown publisher. More info, then Run anyway.
using System;
using System.Diagnostics;
using System.IO;
using System.Windows.Forms;

internal static class Program
{
    [STAThread]
    private static void Main()
    {
        try
        {
            string root = AppDomain.CurrentDomain.BaseDirectory;
            string ps1 = Path.Combine(root, "src", "SunoFile.ps1");
            if (!File.Exists(ps1))
            {
                MessageBox.Show(
                    "src\\SunoFile.ps1 was not next to SunoFile.exe.\n\nKeep the whole folder together.",
                    "SunoFile",
                    MessageBoxButtons.OK,
                    MessageBoxIcon.Error);
                return;
            }

            string ps = FindPwsh();
            if (ps == null)
            {
                MessageBox.Show(
                    "SunoFile needs PowerShell 7.\n\nwinget install --id Microsoft.PowerShell -e\nhttps://aka.ms/powershell",
                    "SunoFile",
                    MessageBoxButtons.OK,
                    MessageBoxIcon.Error);
                return;
            }

            var psi = new ProcessStartInfo
            {
                FileName = ps,
                Arguments = "-NoProfile -STA -WindowStyle Hidden -File " + Quote(ps1),
                WorkingDirectory = root,
                UseShellExecute = false,
                CreateNoWindow = true
            };
            Process.Start(psi);
        }
        catch (Exception ex)
        {
            MessageBox.Show(
                "SunoFile did not start.\n\n" + ex.Message,
                "SunoFile",
                MessageBoxButtons.OK,
                MessageBoxIcon.Error);
        }
    }

    private static string FindPwsh()
    {
        string pf = Environment.GetFolderPath(Environment.SpecialFolder.ProgramFiles);
        string home = Path.Combine(pf, "PowerShell");
        if (Directory.Exists(home))
        {
            foreach (string dir in Directory.GetDirectories(home))
            {
                string candidate = Path.Combine(dir, "pwsh.exe");
                if (File.Exists(candidate)) return candidate;
            }
        }

        string local = Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData);
        string apps = Path.Combine(local, "Microsoft", "WindowsApps");
        if (Directory.Exists(apps))
        {
            foreach (string dir in Directory.GetDirectories(apps, "Microsoft.PowerShell_*"))
            {
                string candidate = Path.Combine(dir, "pwsh.exe");
                if (File.Exists(candidate)) return candidate;
            }
        }

        string pathEnv = Environment.GetEnvironmentVariable("PATH") ?? "";
        foreach (string part in pathEnv.Split(';'))
        {
            if (string.IsNullOrWhiteSpace(part)) continue;
            try
            {
                string candidate = Path.Combine(part.Trim(), "pwsh.exe");
                if (File.Exists(candidate)) return candidate;
            }
            catch (Exception)
            {
            }
        }
        return null;
    }

    private static string Quote(string value)
    {
        if (string.IsNullOrEmpty(value)) return "\"\"";
        return "\"" + value.Replace("\"", "\\\"") + "\"";
    }
}
