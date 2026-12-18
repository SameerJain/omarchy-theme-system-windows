use super::*;
const ANSI: [&str; 16] = [
    "black",
    "red",
    "green",
    "yellow",
    "blue",
    "magenta",
    "cyan",
    "white",
    "brightBlack",
    "brightRed",
    "brightGreen",
    "brightYellow",
    "brightBlue",
    "brightMagenta",
    "brightCyan",
    "brightWhite",
];
fn rgb(s: &str) -> [u8; 3] {
    let n = u32::from_str_radix(s.trim_start_matches('#'), 16).unwrap_or_default();
    [(n >> 16) as u8, (n >> 8) as u8, n as u8]
}
fn blend(a: &str, b: &str, p: f64) -> String {
    let mut s = String::from("#");
    for (x, y) in rgb(a).into_iter().zip(rgb(b)) {
        s.push_str(&format!(
            "{:02x}",
            (x as f64 * (1. - p) + y as f64 * p).round_ties_even() as u8
        ));
    }
    s
}
fn lum(s: &str) -> f64 {
    rgb(s)
        .into_iter()
        .zip([0.2126, 0.7152, 0.0722])
        .map(|(v, w)| {
            let x = v as f64 / 255.;
            w * if x <= 0.03928 {
                x / 12.92
            } else {
                ((x + 0.055) / 1.055).powf(2.4)
            }
        })
        .sum::<f64>()
        + 0.05
}
fn contrast(a: &Value, b: &Value) -> f64 {
    let (a, b) = (lum(a.as_str().unwrap()), lum(b.as_str().unwrap()));
    a.max(b) / a.min(b)
}
pub fn load(dir: &Path) -> Result<Value> {
    let name = dir.file_name().unwrap().to_string_lossy();
    ensure!(
        name.chars()
            .all(|ch| ch.is_alphanumeric() || "-_ .".contains(ch))
            && !name.starts_with('.'),
        "Invalid theme folder"
    );
    let title = name
        .split('-')
        .map(|w| {
            let mut chars = w.chars();
            chars
                .next()
                .map(|c| c.to_uppercase().to_string() + chars.as_str())
                .unwrap_or_default()
        })
        .collect::<Vec<_>>()
        .join(" ");
    let mut t = json!({});
    for line in read(dir.join("colors.toml"))?.lines() {
        if let Some((k, v)) = line.split_once('=') {
            let v = v.trim().trim_start_matches('"');
            if let Some(hex) = v
                .get(..7)
                .filter(|h| h.starts_with('#') && h[1..].bytes().all(|x| x.is_ascii_hexdigit()))
            {
                t[k.trim()] = json!(hex.to_lowercase())
            }
        }
    }
    for (i, k) in ANSI.iter().enumerate() {
        t[*k] = t[format!("color{i}")].clone()
    }
    for (dst, src) in [
        ("selectionForeground", "selection_foreground"),
        ("selectionBackground", "selection_background"),
        ("foregroundBright", "foreground"),
    ] {
        t[dst] = t[src].clone()
    }
    let light = dir.join("light.mode").exists();
    t["windows"] = json!({"personalizeAppsLight":light as u8,"personalizeSystemLight":light as u8,"colorPrevalence":(!light) as u8});
    t["flowLauncher"] = json!({"theme":if light{"Win11Light"}else{"Win11Dark"}});
    t["extra"] = json!({"border":t["color8"],"gutter":t["color8"],"orange":t["color3"],"purple":t["color5"],"teal":t["color6"]});
    if !t["active_border_color"].is_null() {
        t["extra"]["activeBorder"] = t["active_border_color"].clone()
    }
    t["backgroundDark"] = json!(blend(
        t["background"].as_str().unwrap_or_default(),
        "#000000",
        0.25
    ));
    t["displayName"] = json!(title);
    t["section"] = json!("omarchy");
    let vs = prefs(dir.join("vscode.json"))?;
    t["vscode"] = json!({"extension":vs["extension"],"colorTheme":vs["name"]});
    let custom = prefs(dir.join("windows.json"))?;
    for (k, v) in custom.as_object().unwrap() {
        if let (Some(orig), Some(over)) = (t[k].as_object_mut(), v.as_object()) {
            orig.extend(over.clone())
        } else {
            t[k] = v.clone()
        }
    }
    t["name"] = json!(name);
    ensure!(
        t["displayName"].is_string()
            && ANSI
                .iter()
                .chain(
                    [
                        "background",
                        "foreground",
                        "accent",
                        "cursor",
                        "selectionForeground",
                        "selectionBackground",
                        "backgroundDark",
                        "foregroundBright"
                    ]
                    .iter()
                )
                .all(|k| t[*k].as_str().is_some_and(|h| h.len() == 7
                    && h.starts_with('#')
                    && h[1..].bytes().all(|b| b.is_ascii_hexdigit()))),
        "Incomplete palette {name}"
    );
    // "white" is a dim grey that some themes make too faint for comments.
    t["muted"] = ["white", "brightBlack", "foreground"]
        .iter()
        .map(|k| &t[*k])
        .find(|v| contrast(v, &t["background"]) >= 3.)
        .unwrap_or(&t["foreground"])
        .clone();
    let label = format!("Omarchy {}", t["displayName"].as_str().unwrap());
    if t["windowsTerminal"]["schemeName"].is_null() {
        t["windowsTerminal"] = json!({"schemeName":label})
    }
    if t["vscode"]["colorTheme"].is_null() && t["vscode"]["extension"].is_null() {
        t["vscode"] = json!({"extension":"omarchy-local.palette-themes","colorTheme":label})
    }
    Ok(t)
}
pub fn themes(root: &Path) -> Result<Vec<Value>> {
    let mut list = vec![];
    for entry in fs::read_dir(root.join("themes"))? {
        let path = entry?.path();
        if path.join("colors.toml").is_file() {
            match load(&path) {
                Ok(t) => list.push(t),
                Err(e) => eprintln!("{}: {e}", path.display()),
            }
        }
    }
    list.sort_by(|a, b| a["name"].as_str().cmp(&b["name"].as_str()));
    ensure!(!list.is_empty(), "No valid themes");
    Ok(list)
}
pub fn render(c: &Context, name: &str) -> Result<String> {
    let mut t = c.t.clone();
    t["theme_type"] = json!(if t["windows"]["personalizeAppsLight"] == 1 {
        "light"
    } else {
        "dark"
    });
    for (i, k) in ANSI.iter().enumerate() {
        if i >= 8 {
            t[format!("bright_{}", ANSI[i - 8])] = t[*k].clone();
        }
        for key in [
            format!("color{i}"),
            k.to_lowercase(),
            format!("{k}_foreground"),
        ] {
            t[key] = t[*k].clone()
        }
    }
    let [r, g, b] = rgb(t["background"].as_str().unwrap());
    t["background_rgb"] = json!(format!("{r},{g},{b}"));
    let template = read(c.root.join("templates").join(name))?;
    let mut result = String::new();
    for (i, part) in template.split("{{").enumerate() {
        if i == 0 {
            result.push_str(part);
            continue;
        }
        let (expr, tail) = part.split_once("}}").context("Bad template")?;
        match expr.split_whitespace().collect::<Vec<_>>().as_slice() {
            ["mix", a, b, p] => result.push_str(&blend(
                t[*a].as_str().unwrap_or(a),
                t[*b].as_str().unwrap_or(b),
                p.trim_end_matches('%').parse::<f64>()? / 100.,
            )),
            [k] => result.push_str(
                t[*k]
                    .as_str()
                    .with_context(|| format!("Unknown template variable {k}"))?,
            ),
            _ => anyhow::bail!("Invalid expression {expr}"),
        }
        result.push_str(tail)
    }
    Ok(result)
}
#[test]
fn bundled() {
    let root = Path::new(env!("CARGO_MANIFEST_DIR")).parent().unwrap();
    let all = themes(root).unwrap();
    let folders = fs::read_dir(root.join("themes")).unwrap().count();
    assert_eq!(all.len(), folders, "a theme folder failed to load");
    for t in &all {
        let name = &t["name"];
        assert!(
            contrast(&t["foreground"], &t["background"]) >= 4.5,
            "{name}"
        );
        assert!(
            contrast(&t["muted"], &t["background"]) >= 3.,
            "{name} muted"
        );
        assert!(t["vscode"]["colorTheme"].is_string(), "{name} editor theme");
        assert!(
            ["omarchy", "non-omarchy"].contains(&t["section"].as_str().unwrap()),
            "{name} section"
        );
    }
    assert_eq!(
        all.iter().find(|t| t["name"] == "nord").unwrap()["background"],
        "#2e3440"
    );
}
