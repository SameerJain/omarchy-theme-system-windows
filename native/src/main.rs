#![cfg_attr(not(debug_assertions), windows_subsystem = "windows")]
use anyhow::{Context as _, Result, ensure};
use serde_json::{Value, json};
use std::{
    env, fs,
    io::Write,
    path::{Path, PathBuf},
};
mod palette;
use palette::{render, themes};
mod clients;
mod community;
mod desktop;
mod editors;
mod history;
mod picker;
mod shell;
mod tray;
mod updates;
mod web;

pub struct Context {
    pub root: PathBuf,
    pub home: PathBuf,
    pub local: PathBuf,
    pub roaming: PathBuf,
    pub t: Value,
    pub restore: bool,
    pub test: bool,
    pub preinstall: bool,
    pub wallpaper: String,
}
fn data_dir() -> PathBuf {
    PathBuf::from(env::var_os("LOCALAPPDATA").unwrap()).join("OmarchyThemeSystem")
}
fn read(path: impl AsRef<Path>) -> Result<String> {
    Ok(fs::read_to_string(path.as_ref())
        .with_context(|| path.as_ref().display().to_string())?
        .trim_start_matches('\u{feff}')
        .to_owned())
}
fn prefs(path: impl AsRef<Path>) -> Result<Value> {
    let path = path.as_ref();
    if !path.try_exists()? {
        return Ok(json!({}));
    }
    let v: Value =
        serde_json::from_str(&read(path)?).with_context(|| format!("Check {}", path.display()))?;
    ensure!(v.is_object(), "Expected JSON object in {}", path.display());
    Ok(v)
}
fn write(path: impl AsRef<Path>, data: impl AsRef<[u8]>) -> Result<()> {
    let path = path.as_ref();
    let dir = path.parent().context("Missing parent")?;
    fs::create_dir_all(dir)?;
    let mut tmp = tempfile::NamedTempFile::new_in(dir)?;
    tmp.write_all(data.as_ref())?;
    tmp.persist(path)
        .with_context(|| path.display().to_string())?;
    Ok(())
}
fn bak(p: &Path) -> PathBuf {
    let mut b = p.as_os_str().to_owned();
    b.push(".bak-omarchy");
    b.into()
}
fn backup(path: impl AsRef<Path>) -> Result<()> {
    let p = path.as_ref();
    let b = bak(p);
    if p.try_exists()? && !b.try_exists()? {
        write(b, fs::read(p)?)?
    }
    Ok(())
}
fn restore(path: impl AsRef<Path>) -> Result<bool> {
    let p = path.as_ref();
    let b = bak(p);
    if !b.try_exists()? {
        return Ok(false);
    }
    write(p, fs::read(b)?)?;
    Ok(true)
}
fn apps() -> Vec<Value> {
    serde_json::from_str(include_str!("../../integrations/apps.json")).unwrap()
}
fn chosen(p: &Value) -> Result<Vec<String>> {
    let list: Vec<String> =
        serde_json::from_value(p["apps"].clone()).context("Choose apps in the picker first")?;
    ensure!(!list.is_empty(), "Choose at least one app");
    Ok(list)
}
fn selected(p: &Value) -> &str {
    p["theme"]
        .as_str()
        .or_else(|| p["theme"][0].as_str())
        .unwrap_or("tokyo-night")
}
fn apply_lock() -> Result<fs::File> {
    fs::create_dir_all(data_dir())?;
    let lock = fs::File::create(data_dir().join("apply.lock"))?;
    lock.try_lock().context("Another theme change is running")?;
    Ok(lock)
}
fn apply_saved(root: &Path, theme: &str, preinstall: bool) -> Result<()> {
    change(root, theme, None, None, false, preinstall, |_| {})
}
fn change(
    root: &Path,
    theme: &str,
    keys: Option<&[String]>,
    wallpaper: Option<&str>,
    reset: bool,
    preinstall: bool,
    progress: impl Fn(&str),
) -> Result<()> {
    let _lock = apply_lock()?;
    let mut state = history::load()?;
    let saved_keys;
    let keys = match keys {
        Some(keys) => keys,
        None if preinstall => &[],
        None => {
            saved_keys = chosen(&state)?;
            &saved_keys
        }
    };
    let saved_wall = history::wallpaper(&state, theme);
    let wallpaper = if reset || preinstall {
        ""
    } else {
        wallpaper.unwrap_or(&saved_wall)
    };
    let defs = apps();
    ensure!(
        preinstall
            || (!keys.is_empty() && keys.iter().all(|k| defs.iter().any(|d| d["key"] == *k))),
        "Invalid app selection"
    );
    let mut palettes = themes(root)?;
    if !preinstall {
        if reset {
            palettes.truncate(1)
        } else {
            palettes.retain(|t| t["name"] == theme);
            ensure!(palettes.len() == 1, "Unknown theme {theme}")
        }
    }
    let mut errors = vec![];
    let mut done = vec![];
    for t in palettes {
        let c = context(root, t, wallpaper, reset, preinstall)?;
        for def in &defs {
            let key = def["key"].as_str().unwrap();
            if preinstall {
                if !matches!(
                    key,
                    "terminal" | "vscode" | "cursor" | "obsidian" | "btop" | "opencode"
                ) {
                    continue;
                }
            } else if !keys.iter().any(|k| k == key) {
                continue;
            }
            if key == "windows" && !c.test && state["active"]["windows"]["wallpaper"] == "keep" {
                let path = desktop::current_wallpaper()?;
                history::capture_kept_wall(&mut state, &path);
            }
            progress(def["label"].as_str().unwrap());
            match history::result(
                &mut state,
                key,
                run(&c, key),
                if reset {
                    "Restored"
                } else {
                    c.t["name"].as_str().unwrap()
                },
                &progress,
            ) {
                Ok(()) => done.push(key),
                Err(e) => errors.push(e),
            }
        }
    }
    if !preinstall {
        history::record(&mut state, theme, keys, wallpaper, reset, &done);
        history::save(&state)?;
    }
    check_errors(errors)
}
fn context(
    root: &Path,
    t: Value,
    wallpaper: &str,
    restore: bool,
    preinstall: bool,
) -> Result<Context> {
    ensure!(
        wallpaper.is_empty()
            || wallpaper.eq_ignore_ascii_case("keep")
            || Path::new(wallpaper).is_file(),
        "Wallpaper file not found"
    );
    Ok(Context {
        root: root.into(),
        home: env::var("USERPROFILE")?.into(),
        local: env::var("LOCALAPPDATA")?.into(),
        roaming: env::var("APPDATA")?.into(),
        t,
        restore,
        test: env::var_os("OMARCHY_TEST").is_some(),
        preinstall,
        wallpaper: wallpaper.into(),
    })
}
fn run(c: &Context, key: &str) -> Result<()> {
    let action = match key {
        "windows" | "icons" | "console" | "office" => desktop::run,
        "discord" | "obsidian" | "qbittorrent" | "flow" | "powertoys" => clients::run,
        "vscode" | "cursor" | "jetbrains" | "nvim" | "terminal" => editors::run,
        "chrome" | "chromium" | "edge" | "brave" | "firefox" | "zen" | "thunderbird"
        | "omarchywm" | "rainmeter" | "spotify" => web::run,
        _ => shell::run,
    };
    action(c, key)
}
fn check_errors(errors: Vec<String>) -> Result<()> {
    ensure!(
        errors.is_empty(),
        "{} app(s) need attention, the rest are done\n{}",
        errors.len(),
        errors.join("\n")
    );
    Ok(())
}
fn start() -> Result<()> {
    let exe = env::current_exe()?;
    let root = exe
        .ancestors()
        .skip(1)
        .take(5)
        .find(|p| p.join("themes").is_dir() && p.join("VERSION").is_file())
        .context("Keep dist next to themes and VERSION")?;
    let args: Vec<String> = env::args().skip(1).collect();
    if web::browser_setup(&args)? {
        return Ok(());
    }
    let has = |s: &str| args.iter().any(|a| a.eq_ignore_ascii_case(s));
    let arg = |s: &str| {
        args.windows(2)
            .find(|a| a[0].eq_ignore_ascii_case(s))
            .map(|a| a[1].as_str())
            .unwrap_or("")
    };
    if has("--picker") || has("--smoke") {
        return picker::open(root, has("--smoke"));
    }
    if has("--undo") {
        return history::undo(root, None, |s| println!("{s}")).map(|_| ());
    }
    if has("--install") {
        return community::install(root, arg("--install")).map(|_| ());
    }
    if has("--apply") || has("-Restore") || has("-Theme") || has("-Preinstall") {
        let keys = arg("-Apps")
            .split(',')
            .map(String::from)
            .collect::<Vec<_>>();
        return change(
            root,
            arg("-Theme"),
            Some(&keys),
            has("-Wallpaper").then(|| arg("-Wallpaper")),
            has("-Restore"),
            has("-Preinstall"),
            |s| println!("{s}"),
        );
    }
    tray::start(root)
}
fn main() {
    if let Err(e) = start() {
        eprintln!("{e:#}");
        let _ = write(data_dir().join("error.log"), format!("{e:#}"));
        std::process::exit(1)
    }
}
#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn prefs_migration() -> Result<()> {
        let dir = tempfile::tempdir()?;
        let path = dir.path().join("prefs");
        write(
            &path,
            "\u{feff}".to_owned() + r#"{"theme":["nord"],"apps":["vscode"]}"#,
        )?;
        let p = prefs(&path)?;
        assert_eq!(selected(&p), "nord");
        assert_eq!(chosen(&p)?, ["vscode"]);
        for bad in [json!({}), json!({"apps":[]}), json!({"apps":true})] {
            assert!(chosen(&bad).is_err())
        }
        write(&path, "[")?;
        assert!(prefs(path).is_err());
        Ok(())
    }
    #[test]
    fn first_backup_survives() -> Result<()> {
        let dir = tempfile::tempdir()?;
        let path = dir.path().join("a");
        write(&path, [255])?;
        backup(&path)?;
        write(&path, "b")?;
        backup(&path)?;
        assert!(restore(&path)?);
        assert_eq!(fs::read(path)?, [255]);
        Ok(())
    }
}
