using System.Diagnostics;

var root = new DirectoryInfo(AppContext.BaseDirectory);
string? picker = null;
for (var i = 0; i < 6 && root != null; i++, root = root.Parent)
{
    var candidate = Path.Combine(root.FullName, "picker", "OmarchyPicker.ps1");
    if (File.Exists(candidate)) { picker = candidate; break; }
}

if (picker == null)
{
    MessageBox("Omarchy Theme System for Windows could not find its picker files.");
    return;
}

Process.Start(new ProcessStartInfo
{
    FileName = "powershell.exe",
    Arguments = $"-NoProfile -ExecutionPolicy Bypass -File \"{picker}\"",
    UseShellExecute = false,
    CreateNoWindow = true,
    WindowStyle = ProcessWindowStyle.Hidden
});

static void MessageBox(string message)
{
    Process.Start(new ProcessStartInfo
    {
        FileName = "powershell.exe",
        Arguments = $"-NoProfile -Command \"Add-Type -AssemblyName PresentationFramework; [System.Windows.MessageBox]::Show('{message.Replace("'", "''")}')\"",
        UseShellExecute = false,
        CreateNoWindow = true
    });
}
