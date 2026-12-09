// ClaudeMascot.exe: starts Mascot.ps1 (next to the exe) without a console window.
using System;
using System.Diagnostics;
using System.IO;
using System.Windows.Forms;

static class Program
{
    [STAThread]
    static void Main()
    {
        string folder = AppDomain.CurrentDomain.BaseDirectory;
        string script = Path.Combine(folder, "Mascot.ps1");
        if (!File.Exists(script))
        {
            MessageBox.Show("Mascot.ps1 was not found next to ClaudeMascot.exe. Run Install-Windows.cmd again.", "Claude Mascot");
            return;
        }
        string powershell = Path.Combine(Environment.SystemDirectory, @"WindowsPowerShell\v1.0\powershell.exe");
        ProcessStartInfo info = new ProcessStartInfo(powershell,
            "-NoLogo -NoProfile -NonInteractive -WindowStyle Hidden -ExecutionPolicy Bypass -STA -File \"" + script + "\"");
        info.UseShellExecute = false;
        info.CreateNoWindow = true;
        info.WorkingDirectory = folder;
        Process.Start(info);
    }
}
