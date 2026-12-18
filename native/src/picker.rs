use super::*;
use eframe::egui::{self, Color32, RichText, Vec2};
use rand::seq::SliceRandom;
use std::{sync::mpsc, thread, time::Duration};

fn detected(d: &Value) -> bool {
    if let Some(key) = d["registry"].as_str() {
        return winreg::RegKey::predef(winreg::enums::HKEY_CURRENT_USER)
            .open_subkey(key)
            .is_ok();
    }
    if let Some(name) = d["command"].as_str() {
        return env::split_paths(&env::var_os("PATH").unwrap_or_default())
            .filter(|d| d.is_absolute())
            .any(|dir| {
                ["exe", "cmd", "bat"]
                    .iter()
                    .any(|ext| dir.join(format!("{name}.{ext}")).is_file())
            });
    }
    d["paths"].as_array().is_none_or(|paths| {
        paths.iter().any(|p| {
            let path = p.as_str().unwrap();
            let path = Path::new(path);
            if path.is_absolute() {
                return path.exists();
            }
            let mut parts = path.components();
            env::var_os(parts.next().unwrap().as_os_str())
                .is_some_and(|base| PathBuf::from(base).join(parts.as_path()).exists())
        })
    })
}
fn color(t: &Value, k: &str) -> Color32 {
    Color32::from_hex(t[k].as_str().unwrap()).unwrap()
}
fn matches(t: &Value, q: &str) -> bool {
    ["displayName", "name"]
        .iter()
        .any(|k| t[*k].as_str().unwrap().to_lowercase().contains(q))
}
fn wallpapers(dir: PathBuf) -> Vec<PathBuf> {
    let mut files: Vec<_> = fs::read_dir(dir)
        .into_iter()
        .flatten()
        .flatten()
        .map(|e| e.path())
        .filter(|p| {
            matches!(
                p.extension()
                    .and_then(|e| e.to_str())
                    .unwrap_or("")
                    .to_lowercase()
                    .as_str(),
                "png" | "jpg" | "jpeg" | "webp" | "bmp"
            )
        })
        .collect();
    files.sort();
    files
}
struct Picker {
    root: PathBuf,
    list: Vec<Value>,
    idx: usize,
    search: String,
    fan: bool,
    defs: Vec<(Value, bool, bool)>,
    daily: bool,
    status: String,
    logs: String,
    url: String,
    custom: String,
    walls: Vec<PathBuf>,
    wall: usize,
    texture: Option<egui::TextureHandle>,
    pending: Option<mpsc::Receiver<Result<egui::ColorImage>>>,
    job: Option<thread::JoinHandle<Result<String>>>,
    progress: Option<mpsc::Receiver<String>>,
    smoke: bool,
    first: bool,
}
impl Picker {
    fn select(&mut self, i: usize) {
        self.idx = i;
        self.fan = self.list[i]["section"] == "non-omarchy";
        self.wall = 0;
        self.custom.clear();
        let dir = self
            .root
            .join("themes")
            .join(self.list[i]["name"].as_str().unwrap());
        self.walls = wallpapers(dir.join("backgrounds"));
        if self.walls.is_empty() && dir.join("preview.png").exists() {
            self.walls.push(dir.join("preview.png"))
        }
        self.walls.extend(wallpapers(
            PathBuf::from(env::var_os("USERPROFILE").unwrap()).join("Pictures"),
        ));
        self.preview()
    }
    fn preview(&mut self) {
        self.texture = None;
        self.pending = None;
        if self.wall == 1 {
            return;
        }
        let path = if !self.custom.is_empty() {
            PathBuf::from(&self.custom)
        } else if let Some(p) = self.walls.get(self.wall.saturating_sub(2)) {
            p.clone()
        } else {
            return;
        };
        let (tx, rx) = mpsc::channel();
        self.pending = Some(rx);
        thread::spawn(move || {
            thread::sleep(Duration::from_millis(60));
            let _ = tx.send((|| {
                let im = image::open(path)?.thumbnail(1200, 650).to_rgba8();
                Ok(egui::ColorImage::from_rgba_unmultiplied(
                    [im.width() as usize, im.height() as usize],
                    &im,
                ))
            })());
        });
    }
    fn apply(&mut self, restore: bool) {
        let keys: Vec<_> = self
            .defs
            .iter()
            .filter(|(_, _, on)| *on)
            .map(|(d, _, _)| d["key"].as_str().unwrap().to_owned())
            .collect();
        let root = self.root.clone();
        let name = self.list[self.idx]["name"].as_str().unwrap().to_owned();
        let wall = match self.wall {
            1 => "keep".into(),
            0 => self.custom.clone(),
            i => self.walls[i - 2].display().to_string(),
        };
        let (tx, rx) = mpsc::channel();
        self.progress = Some(rx);
        self.logs.clear();
        self.job = Some(thread::spawn(move || {
            apply(&root, &name, &keys, &wall, restore, false, |s| {
                let _ = tx.send(s.to_owned());
            })?;
            Ok(if restore {
                "Restore finished".into()
            } else {
                format!("Applied {name}")
            })
        }));
    }
    fn save_daily(&self) -> Result<()> {
        let path = data_dir().join("app.json");
        let mut p = prefs(&path)?;
        p["changeDaily"] = json!(self.daily);
        if self.daily {
            tray::startup(true)?;
            p["lastDailyDate"] = json!(chrono::Local::now().format("%Y-%m-%d").to_string())
        }
        write(path, p.to_string())
    }
    fn poll(&mut self, ui: &egui::Ui) {
        if let Some(rx) = &self.pending
            && let Ok(im) = rx.try_recv()
        {
            match im {
                Ok(im) => {
                    self.texture = Some(ui.ctx().load_texture("wallpaper", im, Default::default()))
                }
                Err(e) => self.status = format!("Preview unavailable · {e}"),
            }
            self.pending = None;
        }
        if let Some(rx) = &self.progress {
            for s in rx.try_iter() {
                self.status = format!("Processing {s}…");
                self.logs.push_str(&format!("{s}\n"))
            }
        }
        if self.job.as_ref().is_some_and(|j| j.is_finished()) {
            let result = self
                .job
                .take()
                .unwrap()
                .join()
                .unwrap_or_else(|_| Err(anyhow::anyhow!("Worker stopped")));
            self.status = match result {
                Ok(msg) => {
                    if msg.starts_with("Installed ")
                        && let Ok(list) = themes(&self.root)
                    {
                        self.list = list;
                        self.search.clear();
                        self.select(
                            self.list
                                .iter()
                                .position(|t| t["name"] == &msg[10..])
                                .unwrap_or(0),
                        )
                    }
                    msg
                }
                Err(e) => {
                    self.logs.push_str(&format!("{e:#}"));
                    format!("{e:#}")
                        .lines()
                        .next()
                        .unwrap_or("See details")
                        .into()
                }
            };
        }
        if self.job.is_some() || self.pending.is_some() || self.smoke {
            ui.ctx().request_repaint_after(Duration::from_millis(50))
        }
    }
}
impl eframe::App for Picker {
    fn ui(&mut self, ui: &mut egui::Ui, _: &mut eframe::Frame) {
        self.poll(ui);
        if self.job.is_some() && ui.input(|i| i.viewport().close_requested()) {
            ui.send_viewport_cmd(egui::ViewportCommand::CancelClose);
        }
        if self.smoke && !self.first && self.pending.is_none() {
            if let Some(path) = env::var_os("OMARCHY_SCREENSHOT") {
                self.smoke = false;
                let ctx = ui.ctx().clone();
                ui.ctx().request_screenshot(move |image| {
                    let bytes: Vec<_> = image.pixels().iter().flat_map(|p| p.to_array()).collect();
                    image::save_buffer(
                        path,
                        &bytes,
                        image.width() as u32,
                        image.height() as u32,
                        image::ColorType::Rgba8,
                    )
                    .unwrap();
                    ctx.send_viewport_cmd(egui::ViewportCommand::Close);
                });
            } else {
                ui.send_viewport_cmd(egui::ViewportCommand::Close)
            }
        }
        egui::CentralPanel::default()
            .frame(
                egui::Frame::new()
                    .fill(Color32::from_rgb(22, 25, 33))
                    .inner_margin(18),
            )
            .show(ui, |ui| {
                ui.spacing_mut().item_spacing = Vec2::new(10., 9.);
                ui.spacing_mut().interact_size.y = 28.;
                ui.horizontal(|ui| {
                    ui.heading("Omarchy");
                    ui.weak(env!("CARGO_PKG_VERSION"));
                    ui.separator();
                    if ui
                        .checkbox(&mut self.daily, "New random theme every day")
                        .changed()
                    {
                        self.status = match self.save_daily() {
                            Ok(()) => if self.daily {
                                "Daily changes start tomorrow"
                            } else {
                                "Daily changes off"
                            }
                            .into(),
                            Err(e) => {
                                self.daily = !self.daily;
                                e.to_string()
                            }
                        }
                    }
                    ui.with_layout(egui::Layout::right_to_left(egui::Align::Center), |ui| {
                        if ui
                            .add_enabled(self.job.is_none(), egui::Button::new("Update"))
                            .clicked()
                        {
                            let root = self.root.clone();
                            self.status = "Checking GitHub…".into();
                            self.job = Some(thread::spawn(move || updates::update(&root)))
                        }
                        ui.menu_button("Install theme", |ui| {
                            ui.label("Only install themes from repositories you trust.");
                            ui.add(
                                egui::TextEdit::singleline(&mut self.url)
                                    .align(egui::Align2::LEFT_CENTER)
                                    .hint_text("https://github.com/owner/theme")
                                    .desired_width(300.),
                            );
                            if ui
                                .add_enabled(self.job.is_none(), egui::Button::new("Install"))
                                .clicked()
                            {
                                let root = self.root.clone();
                                let url = self.url.clone();
                                self.status = "Downloading theme…".into();
                                self.job =
                                    Some(thread::spawn(move || updates::install(&root, &url)));
                                ui.close()
                            }
                        });
                    });
                });
                ui.separator();
                let height = ui.available_height() - 58.;
                let mut next = None;
                let initial = self.first;
                let mut enter = false;
                let prior = self.wall;
                let mut custom_changed = false;
                ui.horizontal_top(|ui| {
                    ui.allocate_ui_with_layout(
                        Vec2::new(225., height),
                        egui::Layout::top_down(egui::Align::Min),
                        |ui| {
                            let field = ui.add(
                                egui::TextEdit::singleline(&mut self.search)
                                    .align(egui::Align2::LEFT_CENTER)
                                    .hint_text("Search themes")
                                    .desired_width(220.),
                            );
                            enter =
                                field.lost_focus() && ui.input(|i| i.key_pressed(egui::Key::Enter));
                            if self.first {
                                field.request_focus();
                                self.first = false
                            }
                            let q = self.search.trim().to_lowercase();
                            ui.horizontal(|ui| {
                                for (fan, label) in [(false, "Omarchy"), (true, "Non-Omarchy")] {
                                    let n = self
                                        .list
                                        .iter()
                                        .filter(|t| (t["section"] == "non-omarchy") == fan)
                                        .count();
                                    ui.selectable_value(&mut self.fan, fan, format!("{label} {n}"));
                                }
                            });
                            // A search covers both sections.
                            let mut ids: Vec<usize> = self
                                .list
                                .iter()
                                .enumerate()
                                .filter(|(_, t)| {
                                    matches(t, &q)
                                        && (!q.is_empty()
                                            || (t["section"] == "non-omarchy") == self.fan)
                                })
                                .map(|(i, _)| i)
                                .collect();
                            ids.sort_by_key(|i| self.list[*i]["section"] == "non-omarchy");
                            if field.changed() && !ids.contains(&self.idx) {
                                next = ids.first().copied()
                            }
                            if ids.is_empty() {
                                ui.label("No matching themes");
                            } else if field.has_focus() || ui.memory(|m| m.focused().is_none()) {
                                let pos = ids.iter().position(|i| *i == self.idx).unwrap_or(0);
                                if ui.input(|i| i.key_pressed(egui::Key::ArrowDown)) {
                                    next = Some(ids[(pos + 1) % ids.len()])
                                }
                                if ui.input(|i| i.key_pressed(egui::Key::ArrowUp)) {
                                    next = Some(ids[(pos + ids.len() - 1) % ids.len()])
                                }
                            }
                            egui::ScrollArea::vertical()
                                .id_salt(("themes", self.fan))
                                .max_height(height - 78.)
                                .show(ui, |ui| {
                                    let mut last = None;
                                    for i in ids {
                                        let t = &self.list[i];
                                        let fan = t["section"] == "non-omarchy";
                                        if !q.is_empty() && last != Some(fan) {
                                            ui.strong(if fan { "Non-Omarchy" } else { "Omarchy" });
                                            last = Some(fan)
                                        }
                                        ui.horizontal(|ui| {
                                            let (rect, _) = ui.allocate_exact_size(
                                                Vec2::new(32., 16.),
                                                egui::Sense::hover(),
                                            );
                                            for (j, k) in ["background", "accent", "green", "red"]
                                                .iter()
                                                .enumerate()
                                            {
                                                ui.painter().rect_filled(
                                                    egui::Rect::from_min_size(
                                                        rect.min + Vec2::new(j as f32 * 8., 0.),
                                                        Vec2::new(8., 16.),
                                                    ),
                                                    1.,
                                                    color(t, k),
                                                );
                                            }
                                            let r = ui.selectable_label(
                                                i == self.idx,
                                                t["displayName"].as_str().unwrap(),
                                            );
                                            if r.clicked() {
                                                next = Some(i)
                                            }
                                            if next == Some(i) || initial && self.idx == i {
                                                r.scroll_to_me(None)
                                            }
                                        });
                                    }
                                });
                        },
                    );
                    if let Some(i) = next {
                        self.select(i)
                    }
                    let t = &self.list[self.idx];
                    let width = ui.available_width();
                    ui.allocate_ui_with_layout(
                        Vec2::new(width, height),
                        egui::Layout::top_down(egui::Align::Min),
                        |ui| {
                            ui.horizontal(|ui| {
                                ui.heading(t["displayName"].as_str().unwrap());
                                if ui.button("Random").clicked() {
                                    next = (0..self.list.len())
                                        .filter(|i| {
                                            *i != self.idx
                                                && matches(
                                                    &self.list[*i],
                                                    &self.search.to_lowercase(),
                                                )
                                        })
                                        .collect::<Vec<_>>()
                                        .choose(&mut rand::thread_rng())
                                        .copied()
                                }
                            });
                            let (rect, _) = ui.allocate_exact_size(
                                Vec2::new(width, height * 0.39),
                                egui::Sense::hover(),
                            );
                            let paint = ui.painter_at(rect);
                            paint.rect_filled(rect, 8., color(t, "background"));
                            if let Some(tex) = &self.texture {
                                let size = tex.resolution_vec2();
                                let size =
                                    size * (rect.width() / size.x).max(rect.height() / size.y);
                                paint.image(
                                    tex.id(),
                                    egui::Rect::from_center_size(rect.center(), size),
                                    egui::Rect::from_min_max(egui::Pos2::ZERO, egui::pos2(1., 1.)),
                                    Color32::WHITE,
                                );
                            }
                            let card = egui::Rect::from_min_size(
                                rect.left_bottom() + Vec2::new(14., -100.),
                                Vec2::new(260., 86.),
                            );
                            paint.rect_filled(card, 6., color(t, "background"));
                            for (i, (txt, k)) in [
                                ("~  omarchy", "green"),
                                (t["name"].as_str().unwrap(), "foreground"),
                                (t["accent"].as_str().unwrap(), "accent"),
                            ]
                            .iter()
                            .enumerate()
                            {
                                paint.text(
                                    card.min + Vec2::new(12., 10. + i as f32 * 22.),
                                    egui::Align2::LEFT_TOP,
                                    txt,
                                    egui::FontId::monospace(14.),
                                    color(t, k),
                                );
                            }
                            let before = self.wall;
                            ui.horizontal(|ui| {
                                egui::ComboBox::from_id_salt("wallpaper")
                                    .width(200.)
                                    .selected_text(match self.wall {
                                        0 => "Theme wallpaper".into(),
                                        1 => "Keep wallpaper".into(),
                                        i => self.walls[i - 2]
                                            .file_name()
                                            .unwrap()
                                            .to_string_lossy()
                                            .into_owned(),
                                    })
                                    .show_ui(ui, |ui| {
                                        ui.selectable_value(&mut self.wall, 0, "Theme wallpaper");
                                        ui.selectable_value(&mut self.wall, 1, "Keep wallpaper");
                                        for (i, p) in self.walls.iter().enumerate() {
                                            ui.selectable_value(
                                                &mut self.wall,
                                                i + 2,
                                                p.file_name().unwrap().to_string_lossy(),
                                            );
                                        }
                                    });
                                custom_changed = ui
                                    .add(
                                        egui::TextEdit::singleline(&mut self.custom)
                                            .align(egui::Align2::LEFT_CENTER)
                                            .hint_text("Custom image path"),
                                    )
                                    .changed();
                            });
                            if self.wall != before {
                                self.custom.clear()
                            }
                            ui.horizontal(|ui| {
                                ui.strong(format!(
                                    "{} apps selected",
                                    self.defs.iter().filter(|a| a.2).count()
                                ));
                                if ui.button("Select detected").clicked() {
                                    for (_, found, on) in &mut self.defs {
                                        *on = *found
                                    }
                                }
                                if ui.button("Clear").clicked() {
                                    for a in &mut self.defs {
                                        a.2 = false
                                    }
                                }
                            });
                            egui::ScrollArea::vertical()
                                .id_salt("apps")
                                .max_height(height * 0.61 - 165.)
                                .show(ui, |ui| {
                                    let cols = (width / 190.).floor().max(1.) as usize;
                                    for row in self.defs.chunks_mut(cols) {
                                        ui.columns(cols, |uis| {
                                            for (ui, (d, found, on)) in uis.iter_mut().zip(row) {
                                                let label = d["label"].as_str().unwrap();
                                                ui.checkbox(
                                                    on,
                                                    if *found {
                                                        label.into()
                                                    } else {
                                                        RichText::new(label).weak()
                                                    },
                                                )
                                                .on_hover_text(format!(
                                                    "{} {}",
                                                    if *found {
                                                        "Detected."
                                                    } else {
                                                        "Not detected."
                                                    },
                                                    d["note"].as_str().unwrap_or("")
                                                ));
                                            }
                                        })
                                    }
                                });
                        },
                    );
                });
                if let Some(i) = next
                    && i != self.idx
                {
                    self.select(i)
                }
                if custom_changed {
                    self.wall = 0
                }
                if prior != self.wall || custom_changed {
                    self.preview()
                }
                ui.separator();
                ui.horizontal(|ui| {
                    let busy = self.job.is_some();
                    if busy {
                        ui.spinner();
                    }
                    let ready = !busy && self.defs.iter().any(|a| a.2);
                    let valid = matches(&self.list[self.idx], &self.search.trim().to_lowercase());
                    if ui
                        .add_enabled(
                            ready && valid,
                            egui::Button::new(RichText::new("Apply theme").color(Color32::BLACK))
                                .fill(Color32::from_rgb(149, 202, 247)),
                        )
                        .clicked()
                        || ready && valid && enter
                    {
                        self.apply(false)
                    }
                    if ui
                        .add_enabled(ready, egui::Button::new("Restore originals"))
                        .clicked()
                    {
                        self.apply(true)
                    }
                    if !self.logs.is_empty() {
                        ui.menu_button("Details", |ui| {
                            egui::ScrollArea::vertical()
                                .max_height(240.)
                                .show(ui, |ui| {
                                    ui.label(&self.logs);
                                });
                        });
                    }
                    ui.add(egui::Label::new(&self.status).truncate())
                        .on_hover_text(&self.status);
                });
                if ui.input(|i| i.key_pressed(egui::Key::Escape)) {
                    if !self.search.is_empty() {
                        self.search.clear()
                    } else if self.job.is_none() {
                        ui.send_viewport_cmd(egui::ViewportCommand::Close)
                    }
                }
            });
    }
}
pub fn open(root: &Path, smoke: bool) -> Result<()> {
    fs::create_dir_all(data_dir())?;
    let instance = fs::File::create(data_dir().join("picker.lock"))?;
    if !smoke && instance.try_lock().is_err() {
        use windows_sys::Win32::UI::WindowsAndMessaging::*;
        unsafe {
            let hwnd = FindWindowW(
                std::ptr::null(),
                windows_sys::core::w!("Omarchy Theme System for Windows"),
            );
            if !hwnd.is_null() {
                ShowWindow(hwnd, SW_RESTORE);
                SetForegroundWindow(hwnd);
            }
        }
        return Ok(());
    }
    let list = themes(root)?;
    let p = prefs(data_dir().join("picker.json"))?;
    let idx = list
        .iter()
        .position(|t| t["name"] == selected(&p))
        .unwrap_or(0);
    let daily = prefs(data_dir().join("app.json"))?["changeDaily"] == true;
    let defs = apps()
        .into_iter()
        .map(|d| {
            let found = detected(&d);
            let on = if p.get("apps").is_none() {
                found
            } else {
                p["apps"].as_array().is_some_and(|a| a.contains(&d["key"]))
            };
            (d, found, on)
        })
        .collect();
    let mut app = Picker {
        root: root.into(),
        list,
        idx,
        defs,
        daily,
        search: String::new(),
        fan: false,
        status: "".into(),
        logs: String::new(),
        url: String::new(),
        custom: String::new(),
        walls: vec![],
        wall: 0,
        texture: None,
        pending: None,
        job: None,
        progress: None,
        smoke,
        first: true,
    };
    app.select(idx);
    let options = eframe::NativeOptions {
        viewport: egui::ViewportBuilder::default()
            .with_inner_size(if smoke && env::var_os("OMARCHY_SMALL").is_some() {
                [820., 560.]
            } else {
                [1020., 740.]
            })
            .with_min_inner_size([820., 560.]),
        ..Default::default()
    };
    eframe::run_native(
        "Omarchy Theme System for Windows",
        options,
        Box::new(move |cc| {
            let mut visuals = egui::Visuals::dark();
            visuals.widgets.noninteractive.fg_stroke.color = Color32::from_rgb(231, 235, 245);
            visuals.weak_text_color = Some(Color32::from_rgb(163, 174, 194));
            visuals.selection.bg_fill = Color32::from_rgb(42, 73, 105);
            cc.egui_ctx.set_visuals(visuals);
            Ok(Box::new(app))
        }),
    )
    .map_err(|e| anyhow::anyhow!("{e}"))
}
