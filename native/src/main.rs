#![cfg_attr(not(debug_assertions), windows_subsystem = "windows")]

use eframe::egui;
use serde::{Deserialize, Serialize};
use std::{
    fs,
    path::{Path, PathBuf},
    process::Command,
};

#[derive(Default, Serialize, Deserialize)]
struct Preferences {
    theme: Option<String>,
    #[serde(rename = "changeDaily")]
    change_daily: bool,
}

struct Picker {
    root: PathBuf,
    themes: Vec<String>,
    search: String,
    selected: usize,
    daily: bool,
    status: String,
}

impl Picker {
    fn new(root: PathBuf) -> Self {
        let prefs_path = data_dir().join("picker.json");
        let app_path = data_dir().join("app.json");
        let prefs = read_json::<Preferences>(&prefs_path).unwrap_or_default();
        let daily = read_json::<Preferences>(&app_path).is_some_and(|p| p.change_daily);
        let mut themes = fs::read_dir(root.join("themes"))
            .into_iter()
            .flatten()
            .flatten()
            .filter(|entry| entry.file_type().is_ok_and(|t| t.is_dir()))
            .filter(|entry| entry.path().join("colors.toml").is_file())
            .filter_map(|entry| entry.file_name().into_string().ok())
            .collect::<Vec<_>>();
        themes.sort_unstable();
        let selected = prefs
            .theme
            .as_deref()
            .and_then(|name| themes.iter().position(|t| t == name))
            .unwrap_or(0);
        Self {
            root,
            themes,
            search: String::new(),
            selected,
            daily,
            status: "Select a theme, then Apply.".into(),
        }
    }

    fn filtered(&self) -> Vec<usize> {
        let query = self.search.to_lowercase();
        self.themes
            .iter()
            .enumerate()
            .filter(|(_, name)| query.is_empty() || name.to_lowercase().contains(&query))
            .map(|(i, _)| i)
            .collect()
    }

    fn save_daily(&mut self) {
        let path = data_dir().join("app.json");
        let mut prefs =
            read_json::<serde_json::Value>(&path).unwrap_or_else(|| serde_json::json!({}));
        prefs["changeDaily"] = serde_json::Value::Bool(self.daily);
        if self.daily {
            prefs["lastDailyDate"] = serde_json::Value::String(chrono_today());
        }
        if let Err(error) = write_json(&path, &prefs) {
            self.status = format!("Could not save daily setting: {error}");
            return;
        }
        self.status = if self.daily {
            "A new random theme every day, starting tomorrow."
        } else {
            "Daily theme change is off."
        }
        .into();
    }

    fn apply(&mut self, theme: &str) {
        let prefs_path = data_dir().join("picker.json");
        let mut prefs =
            read_json::<serde_json::Value>(&prefs_path).unwrap_or_else(|| serde_json::json!({}));
        prefs["theme"] = serde_json::Value::String(theme.to_string());
        if let Err(error) = write_json(&prefs_path, &prefs) {
            self.status = format!("Could not save selected theme: {error}");
            return;
        }
        let script = self.root.join("scripts").join("Set-OmarchyTheme.ps1");
        // shortcut: integration execution remains PowerShell until Rust parity tests pass, upgrade when every integration has fixture coverage.
        let result = Command::new("powershell.exe")
            .args(["-NoProfile", "-ExecutionPolicy", "Bypass", "-File"])
            .arg(script)
            .args(["-Theme", theme])
            .spawn();
        self.status = match result {
            Ok(_) => format!("Applying {theme}..."),
            Err(error) => format!("Could not start apply: {error}"),
        };
    }
}

impl eframe::App for Picker {
    fn ui(&mut self, ui: &mut egui::Ui, _frame: &mut eframe::Frame) {
        egui::CentralPanel::default().show(ui, |ui| {
            ui.heading("Omarchy Theme System for Windows");
            ui.label("Native picker preview — integrations remain on the tested applier until parity is complete.");
            ui.add_space(8.0);
            ui.text_edit_singleline(&mut self.search);
            ui.add_space(8.0);
            egui::ScrollArea::vertical().max_height(500.0).show(ui, |ui| {
                for index in self.filtered() {
                    let name = &self.themes[index];
                    if ui.selectable_label(index == self.selected, name).clicked() { self.selected = index; }
                }
            });
            ui.add_space(8.0);
            if ui.checkbox(&mut self.daily, "New random theme every day").clicked() { self.save_daily(); }
            ui.horizontal(|ui| {
                if ui.button("Apply").clicked() { if let Some(theme) = self.themes.get(self.selected).cloned() { self.apply(&theme); } }
                if ui.button("Close").clicked() { ui.send_viewport_cmd(egui::ViewportCommand::Close); }
            });
            ui.label(&self.status);
        });
    }
}

fn data_dir() -> PathBuf {
    PathBuf::from(std::env::var_os("LOCALAPPDATA").unwrap_or_default()).join("OmarchyThemeSystem")
}

fn read_json<T: for<'a> Deserialize<'a>>(path: &Path) -> Option<T> {
    fs::read_to_string(path)
        .ok()
        .and_then(|text| serde_json::from_str(&text).ok())
}

fn write_json<T: Serialize>(path: &Path, value: &T) -> std::io::Result<()> {
    if let Some(parent) = path.parent() {
        fs::create_dir_all(parent)?;
    }
    fs::write(
        path,
        serde_json::to_vec_pretty(value).expect("JSON serialization cannot fail"),
    )
}

fn chrono_today() -> String {
    chrono::Local::now().format("%Y-%m-%d").to_string()
}

fn main() -> eframe::Result {
    let mut root = match std::env::current_exe() {
        Ok(path) => path.parent().map(Path::to_path_buf).unwrap_or_default(),
        Err(error) => {
            eprintln!("Could not locate the native app: {error}");
            return Ok(());
        }
    };
    while !root.join("themes").is_dir() && root.pop() {}
    if !root.join("themes").is_dir() {
        eprintln!("Could not find themes next to the native app");
        return Ok(());
    }
    let options = eframe::NativeOptions {
        viewport: egui::ViewportBuilder::default().with_inner_size([920.0, 760.0]),
        ..Default::default()
    };
    eframe::run_native(
        "Omarchy Theme System for Windows",
        options,
        Box::new(|_cc| Ok(Box::new(Picker::new(root)))),
    )
}
