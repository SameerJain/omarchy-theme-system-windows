using System.Diagnostics;
using System.Net.Http;
using System.Text.Json;
using System.Text.Json.Nodes;
using Microsoft.Win32;

// Omarchy Theme System tray app: lives in the notification area, switches themes from its menu,
// and opens the picker. A second launch (shortcut, Ctrl+Alt+O) just opens the picker.
static class App
{
    const string Name = "Omarchy Theme System for Windows";
    const string RunKey = @"Software\Microsoft\Windows\CurrentVersion\Run";
    const string UninstallKey = @"Software\Microsoft\Windows\CurrentVersion\Uninstall\OmarchyThemeSystem";
    static string Root = "";
    static readonly string Exe = Environment.ProcessPath!;
    static readonly string DataDir = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "OmarchyThemeSystem");
    static readonly string PickerPrefs = Path.Combine(DataDir, "picker.json");
    static readonly string AppPrefs = Path.Combine(DataDir, "app.json");
    static NotifyIcon? tray;
    static SynchronizationContext? ui;

    [STAThread]
    static void Main(string[] args)
    {
        var root = new DirectoryInfo(AppContext.BaseDirectory);
        for (var i = 0; i < 6 && root != null && !File.Exists(Path.Combine(root.FullName, "picker", "OmarchyPicker.ps1")); i++) root = root.Parent;
        if (root == null || !File.Exists(Path.Combine(root.FullName, "picker", "OmarchyPicker.ps1")))
        {
            MessageBox.Show("Omarchy Theme System for Windows could not find its picker files next to the app.", Name);
            return;
        }
        Root = root.FullName;

        if (args.Contains("--uninstall")) { Uninstall(); return; }
        var startup = args.Contains("--startup");

        using var single = new Mutex(true, "OmarchyThemeSystemTray", out var first);
        if (!first) { if (!startup) OpenPicker(); return; }

        Register();
        ApplicationConfiguration.Initialize();
        ui = new WindowsFormsSynchronizationContext();
        tray = new NotifyIcon { Icon = Icon.ExtractAssociatedIcon(Exe), Text = "Omarchy Theme System", Visible = true };
        tray.DoubleClick += (_, _) => OpenPicker();
        tray.ContextMenuStrip = new ContextMenuStrip();
        tray.ContextMenuStrip.Opening += (_, _) => BuildMenu();
        BuildMenu();

        if (startup) MaybeApplyDaily();
        if (startup && !DailyOn() && Prefs(AppPrefs)?["randomizeOnStartup"]?.GetValue<bool>() == true) ApplyRandom();
        CheckForUpdate();
        if (!startup) OpenPicker();
        // a running tray app rolls the daily theme over at midnight without a restart
        var dailyTicker = new System.Windows.Forms.Timer { Interval = 60_000 };
        dailyTicker.Tick += (_, _) => MaybeApplyDaily();
        dailyTicker.Start();
        Application.Run();
        tray.Visible = false;
    }

    // quiet GitHub check: a balloon tip when a newer release exists, failures stay silent
    static void CheckForUpdate()
    {
        _ = Task.Run(async () =>
        {
            try
            {
                using var http = new HttpClient { Timeout = TimeSpan.FromSeconds(5) };
                http.DefaultRequestHeaders.UserAgent.ParseAdd("OmarchyThemeSystem");
                using var res = await http.GetAsync("https://api.github.com/repos/SameerJain/omarchy-theme-system-windows/releases/latest");
                if (!res.IsSuccessStatusCode) return;
                var json = await res.Content.ReadAsStringAsync();
                var latest = JsonNode.Parse(json)?["tag_name"]?.GetValue<string>()?.TrimStart('v');
                if (string.IsNullOrEmpty(latest)) return;
                var current = File.Exists(Path.Combine(Root, "VERSION")) ? File.ReadAllText(Path.Combine(Root, "VERSION")).Trim().TrimStart('v') : "";
                if (Version.TryParse(latest, out var next) && Version.TryParse(current, out var installed) && next > installed)
                    ui?.Post(_ => tray?.ShowBalloonTip(4000, "Omarchy", $"Version {latest} is available. Open the picker and press Update.", ToolTipIcon.Info), null);
            }
            catch { }
        });
    }

    static void BuildMenu()
    {
        var m = tray!.ContextMenuStrip!;
        m.Items.Clear();
        m.Items.Add("Open picker", null, (_, _) => OpenPicker()).Font = new Font(m.Font, FontStyle.Bold);
        m.Items.Add("Random theme", null, (_, _) => ApplyRandom());
        var themes = new ToolStripMenuItem("Omarchy");
        var nonThemes = new ToolStripMenuItem("Non-Omarchy");
        var current = CurrentTheme();
        foreach (var t in Themes())
        {
            var item = new ToolStripMenuItem(DisplayTitle(t), null, (_, _) => Apply(t)) { Checked = t == current };
            (IsNonOmarchy(t) ? nonThemes : themes).DropDownItems.Add(item);
        }
        m.Items.Add(themes);
        if (nonThemes.DropDownItems.Count > 0) m.Items.Add(nonThemes);
        m.Items.Add(new ToolStripSeparator());
        var onStart = new ToolStripMenuItem("Start with Windows") { Checked = Registry.CurrentUser.OpenSubKey(RunKey)?.GetValue("OmarchyThemeSystem") != null };
        onStart.Click += (_, _) => SetStartup(!onStart.Checked);
        m.Items.Add(onStart);
        var random = new ToolStripMenuItem("Random theme at startup") { Checked = Prefs(AppPrefs)?["randomizeOnStartup"]?.GetValue<bool>() == true };
        random.Click += (_, _) =>
        {
            var p = Prefs(AppPrefs) ?? new JsonObject();
            p["randomizeOnStartup"] = !random.Checked;
            Save(AppPrefs, p);
            if (!random.Checked) SetStartup(true);
        };
        m.Items.Add(random);
        var daily = new ToolStripMenuItem("Change theme daily") { Checked = DailyOn() };
        daily.Click += (_, _) =>
        {
            var p = Prefs(AppPrefs) ?? new JsonObject();
            p["changeDaily"] = !daily.Checked;
            if (!daily.Checked) p["lastDailyDate"] = DateTime.Today.ToString("yyyy-MM-dd");
            Save(AppPrefs, p);
            if (!daily.Checked) { SetStartup(true); ApplyRandom(); }
        };
        m.Items.Add(daily);
        m.Items.Add("Pre-install all themes", null, (_, _) => Preinstall());
        m.Items.Add(new ToolStripSeparator());
        m.Items.Add("Exit", null, (_, _) => Application.Exit());
    }

    static IEnumerable<string> Themes() =>
        Directory.GetDirectories(Path.Combine(Root, "themes"))
            .Where(d => File.Exists(Path.Combine(d, "colors.toml")))
            .Select(d => Path.GetFileName(d)!)
            .OrderBy(n => n);

    static string Title(string name) =>
        string.Join(' ', name.Split('-').Select(w => w.Length > 0 ? char.ToUpper(w[0]) + w[1..] : w));

    // windows.json may override the title (IBM, VHS80, ...) and marks Non-Omarchy themes
    static JsonNode? WindowsJson(string name)
    {
        try { return JsonNode.Parse(File.ReadAllText(Path.Combine(Root, "themes", name, "windows.json"))); } catch { return null; }
    }

    static bool IsNonOmarchy(string name) { try { return WindowsJson(name)?["section"]?.GetValue<string>() == "non-omarchy"; } catch { return false; } }

    static string DisplayTitle(string name) { try { var d = WindowsJson(name)?["displayName"]?.GetValue<string>(); if (!string.IsNullOrEmpty(d)) return d; } catch { } return Title(name); }

    static string? CurrentTheme()
    {
        var theme = Prefs(PickerPrefs)?["theme"];
        // Some PowerShell saves wrapped the single selection in a JSON array.
        if (theme is JsonArray { Count: 1 } list) theme = list[0];
        return theme is JsonValue value && value.TryGetValue<string>(out var name) ? name : null;
    }

    static bool DailyOn() => Prefs(AppPrefs)?["changeDaily"]?.GetValue<bool>() == true;

    // Applies a random theme at most once per calendar day while daily change is on.
    static void MaybeApplyDaily()
    {
        if (!DailyOn()) return;
        var today = DateTime.Today.ToString("yyyy-MM-dd");
        if (Prefs(AppPrefs)?["lastDailyDate"]?.GetValue<string>() == today) return;
        var p = Prefs(AppPrefs) ?? new JsonObject();
        p["lastDailyDate"] = today;
        Save(AppPrefs, p);
        ApplyRandom();
    }

    static void Preinstall()
    {
        var theme = CurrentTheme() ?? "tokyo-night";
        var script = Path.Combine(Root, "scripts", "Set-OmarchyTheme.ps1");
        var proc = Run("powershell.exe", $"-NoProfile -ExecutionPolicy Bypass -File \"{script}\" -Theme {theme} -Preinstall");
        tray?.ShowBalloonTip(2000, "Omarchy", "Pre-installing all theme assets...", ToolTipIcon.None);
        if (proc != null)
        {
            proc.EnableRaisingEvents = true;
            proc.Exited += (_, _) => ui?.Post(_ => tray?.ShowBalloonTip(2000, "Omarchy", "Pre-install finished", ToolTipIcon.None), null);
        }
    }

    static void ApplyRandom()
    {
        var current = CurrentTheme();
        var options = Themes().Where(t => t != current).ToArray();
        if (options.Length > 0) Apply(options[Random.Shared.Next(options.Length)]);
    }

    // same applier and app choices as the picker, so both stay in step
    static void Apply(string theme)
    {
        var p = Prefs(PickerPrefs) ?? new JsonObject();
        var apps = p["apps"] is JsonArray a && a.Count > 0 ? string.Join(',', a.Select(x => x!.GetValue<string>())) : "all";
        p["theme"] = theme;
        Save(PickerPrefs, p);
        var script = Path.Combine(Root, "scripts", "Set-OmarchyTheme.ps1");
        var proc = Run("powershell.exe", $"-NoProfile -ExecutionPolicy Bypass -File \"{script}\" -Theme {theme} -Apps {apps}");
        tray?.ShowBalloonTip(2000, "Omarchy", $"Applying {DisplayTitle(theme)}...", ToolTipIcon.None);
        if (proc != null)
        {
            proc.EnableRaisingEvents = true;
            // Exited fires on a worker thread; the tray belongs to the UI thread
            proc.Exited += (_, _) => ui?.Post(_ => tray?.ShowBalloonTip(2000, "Omarchy", $"{DisplayTitle(theme)} applied", ToolTipIcon.None), null);
        }
    }

    static void OpenPicker() =>
        Run("powershell.exe", $"-NoProfile -ExecutionPolicy Bypass -File \"{Path.Combine(Root, "picker", "OmarchyPicker.ps1")}\"");

    static Process? Run(string file, string args) =>
        Process.Start(new ProcessStartInfo(file, args) { UseShellExecute = false, CreateNoWindow = true, WindowStyle = ProcessWindowStyle.Hidden });

    static void SetStartup(bool on)
    {
        using var k = Registry.CurrentUser.CreateSubKey(RunKey);
        if (on) k.SetValue("OmarchyThemeSystem", $"\"{Exe}\" --startup"); else k.DeleteValue("OmarchyThemeSystem", false);
    }

    // a Start menu entry and an Apps & features entry, refreshed on every launch so a moved folder still works
    static void Register()
    {
        try
        {
            var lnk = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.Programs), "Omarchy Theme System.lnk");
            dynamic shell = Activator.CreateInstance(Type.GetTypeFromProgID("WScript.Shell")!)!;
            var s = shell.CreateShortcut(lnk);
            s.TargetPath = Exe;
            s.WorkingDirectory = Path.GetDirectoryName(Exe);
            s.Description = Name;
            s.Save();
            using var k = Registry.CurrentUser.CreateSubKey(UninstallKey);
            k.SetValue("DisplayName", Name);
            k.SetValue("DisplayIcon", Exe);
            k.SetValue("Publisher", "Omarchy Theme System for Windows");
            k.SetValue("DisplayVersion", File.Exists(Path.Combine(Root, "VERSION")) ? File.ReadAllText(Path.Combine(Root, "VERSION")).Trim().TrimStart('v') : "");
            k.SetValue("InstallLocation", Root);
            k.SetValue("UninstallString", $"\"{Exe}\" --uninstall");
            k.SetValue("NoModify", 1); k.SetValue("NoRepair", 1);
        }
        catch { }
    }

    // removes what the app added to Windows; the theme itself stays until "Normal" is applied in the picker
    static void Uninstall()
    {
        if (MessageBox.Show("Remove Omarchy Theme System from the Start menu, startup and Apps & features?\n\nYour current look stays. To put back your original look first, pick \"Normal\" in the picker.", Name, MessageBoxButtons.OKCancel) != DialogResult.OK) return;
        foreach (var p in Process.GetProcessesByName(Path.GetFileNameWithoutExtension(Exe)).Where(p => p.Id != Environment.ProcessId)) { try { p.Kill(); } catch { } }
        SetStartup(false);
        File.Delete(Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.Programs), "Omarchy Theme System.lnk"));
        Registry.CurrentUser.DeleteSubKeyTree(UninstallKey, false);
        MessageBox.Show($"Done. You can now delete the folder:\n{Root}", Name);
        Process.Start("explorer.exe", $"\"{Root}\"");
    }

    static JsonNode? Prefs(string path)
    {
        try { return JsonNode.Parse(File.ReadAllText(path)); } catch { return null; }
    }

    static void Save(string path, JsonNode node)
    {
        Directory.CreateDirectory(DataDir);
        File.WriteAllText(path, node.ToJsonString(new JsonSerializerOptions { WriteIndented = true }));
    }
}
