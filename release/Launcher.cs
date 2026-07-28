// YTtoFile.exe - tiny launcher (no console). Sits next to YTtoFile.ps1.
// Build: csc /nologo /target:winexe /out:YTtoFile.exe Launcher.cs
// Unsigned free build: SmartScreen may warn once ("Unknown publisher") - More info -> Run anyway.
using System;
using System.Diagnostics;
using System.IO;
using System.Windows.Forms;

internal static class Program
{
    [STAThread]
    private static void Main(string[] args)
    {
        try
        {
            string root = AppDomain.CurrentDomain.BaseDirectory;
            string ps1 = Path.Combine(root, "YTtoFile.ps1");
            if (!File.Exists(ps1))
            {
                MessageBox.Show(
                    "YTtoFile.ps1 not found next to YTtoFile.exe.\n\nKeep the whole folder together (do not move only the .exe).",
                    "YTtoFile",
                    MessageBoxButtons.OK,
                    MessageBoxIcon.Error);
                return;
            }

            string ps = FindPowerShell();
            if (ps == null)
            {
                MessageBox.Show(
                    "PowerShell was not found on this PC.\n\nWindows PowerShell 5.1 is required (built into Windows 10/11).",
                    "YTtoFile",
                    MessageBoxButtons.OK,
                    MessageBoxIcon.Error);
                return;
            }

            // Pass through optional args (e.g. -UiLanguage pt-BR)
            string extra = "";
            if (args != null && args.Length > 0)
            {
                for (int i = 0; i < args.Length; i++)
                {
                    extra += " " + Quote(args[i]);
                }
            }

            var psi = new ProcessStartInfo
            {
                FileName = ps,
                Arguments = "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File "
                    + Quote(ps1) + extra,
                WorkingDirectory = root,
                UseShellExecute = false,
                CreateNoWindow = true
            };

            Process.Start(psi);
        }
        catch (Exception ex)
        {
            MessageBox.Show(
                "Failed to start YTtoFile:\n\n" + ex.Message,
                "YTtoFile",
                MessageBoxButtons.OK,
                MessageBoxIcon.Error);
        }
    }

    private static string FindPowerShell()
    {
        // Prefer Windows PowerShell 5.1 (System32) - matches the tool's design
        string sys = Environment.GetFolderPath(Environment.SpecialFolder.System);
        string ps51 = Path.Combine(sys, "WindowsPowerShell", "v1.0", "powershell.exe");
        if (File.Exists(ps51)) return ps51;

        // Fallback: PowerShell 7+ if present
        string pf = Environment.GetFolderPath(Environment.SpecialFolder.ProgramFiles);
        string pwsh = Path.Combine(pf, "PowerShell", "7", "pwsh.exe");
        if (File.Exists(pwsh)) return pwsh;

        return null;
    }

    private static string Quote(string s)
    {
        if (string.IsNullOrEmpty(s)) return "\"\"";
        return "\"" + s.Replace("\"", "\\\"") + "\"";
    }
}
