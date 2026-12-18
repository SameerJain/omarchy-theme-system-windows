use super::*;
use sha2::{Digest, Sha256};
use std::{io::Read, os::windows::process::CommandExt, process::Command};

fn download(url: &str, out: &Path) -> Result<()> {
    let status = Command::new(PathBuf::from(env::var("SystemRoot")?).join("System32/curl.exe"))
        .creation_flags(0x08000000)
        .args([
            "-q",
            "--proto",
            "=https",
            "-fsSL",
            "--max-time",
            "240",
            "--max-filesize",
            "536870912",
            "-o",
        ])
        .arg(out)
        .arg(url)
        .status()?;
    ensure!(
        status.success(),
        "Download failed. Check the repository and connection."
    );
    Ok(())
}
fn unpack(archive: &Path, dir: &Path) -> Result<PathBuf> {
    let mut z = zip::ZipArchive::new(fs::File::open(archive)?)?;
    ensure!(z.len() < 20000, "Too many files");
    let mut remaining = 1024_u64 * 1024 * 1024;
    let mut colors = None;
    for i in 0..z.len() {
        let file = z.by_index(i)?;
        if file.is_dir() {
            continue;
        }
        let name = file.enclosed_name().context("Invalid archive path")?;
        ensure!(name.components().all(|p|matches!(p,std::path::Component::Normal(s) if !s.to_string_lossy().contains(':'))),"Unsafe archive path");
        let dest = dir.join(name);
        fs::create_dir_all(dest.parent().unwrap())?;
        let mut out = fs::File::create_new(&dest)?;
        let size = std::io::copy(&mut file.take(remaining + 1), &mut out)?;
        remaining = remaining.checked_sub(size).context("Archive too large")?;
        if dest.ends_with("colors.toml")
            && colors
                .as_ref()
                .is_none_or(|p: &PathBuf| p.components().count() > dest.components().count())
        {
            colors = Some(dest)
        }
    }
    colors.context("Missing colors.toml")
}
pub fn install(root: &Path, url: &str) -> Result<String> {
    let re = regex::Regex::new(
        r"^https://github\.com/([A-Za-z0-9_-]+)/([A-Za-z0-9_-][A-Za-z0-9_.-]*?)(?:\.git)?/?$",
    )?;
    let parts = re
        .captures(url.trim())
        .context("Enter a GitHub repository URL")?;
    let repo = parts[2].to_lowercase();
    let name = repo
        .trim_start_matches("omarchy-")
        .trim_end_matches("-theme")
        .trim_end_matches(".theme");
    ensure!(
        !name.is_empty() && !name.starts_with('.') && !name.ends_with('.'),
        "Invalid theme name"
    );
    let dest = root.join("themes").join(name);
    ensure!(!dest.exists(), "Theme {name} already exists");
    let tmp = tempfile::tempdir_in(root)?;
    let zip = tmp.path().join("theme.zip");
    download(
        &format!(
            "https://github.com/{}/{}/archive/HEAD.zip",
            &parts[1], &parts[2]
        ),
        &zip,
    )?;
    let file = unpack(&zip, &tmp.path().join("extracted"))?;
    let staged = tmp.path().join("ready").join(name);
    fs::create_dir_all(staged.parent().unwrap())?;
    fs::rename(file.parent().unwrap(), &staged)?;
    let meta = staged.join("windows.json");
    let mut p = prefs(&meta)?;
    p["section"] = json!("non-omarchy");
    p["source"] = json!(url);
    write(meta, p.to_string())?;
    palette::load(&staged)?;
    fs::rename(staged, dest)?;
    Ok(format!("Installed {name}"))
}
fn version(s: &str) -> Result<Vec<u32>> {
    s.trim()
        .trim_start_matches('v')
        .split('.')
        .map(|n| Ok(n.parse()?))
        .collect()
}
/// The latest release tag, when it is newer than this build.
pub fn available() -> Result<Option<String>> {
    let tmp = tempfile::tempdir()?;
    let api = tmp.path().join("release.json");
    download(
        "https://api.github.com/repos/SameerJain/omarchy-theme-system-windows/releases/latest",
        &api,
    )?;
    let release = prefs(api)?;
    let tag = release["tag_name"].as_str().context("No release tag")?;
    Ok((version(tag)? > version(env!("CARGO_PKG_VERSION"))?).then(|| tag.to_owned()))
}
pub fn update(root: &Path) -> Result<String> {
    let Some(tag) = available()? else {
        return Ok("Up to date".into());
    };
    ensure!(
        !root.join(".git").exists(),
        "Update this checkout with git pull --ff-only and rebuild"
    );
    let tmp = tempfile::tempdir_in(root)?;
    let url = format!(
        "https://github.com/SameerJain/omarchy-theme-system-windows/releases/download/{tag}/OmarchyThemeSystem-win-x64.zip"
    );
    let zip = tmp.path().join("release.zip");
    let checksum = tmp.path().join("sha256");
    download(&format!("{url}.sha256"), &checksum)?;
    download(&url, &zip)?;
    let mut hasher = Sha256::new();
    std::io::copy(&mut fs::File::open(&zip)?, &mut hasher)?;
    ensure!(
        read(checksum)?.split_whitespace().next() == Some(&format!("{:x}", hasher.finalize())),
        "Checksum mismatch"
    );
    unpack(&zip, tmp.path())?;
    let stage = tmp.path().join("OmarchyThemeSystem");
    ensure!(
        version(&read(stage.join("VERSION"))?)? == version(&tag)?
            && stage.join("dist/OmarchyThemeSystem.exe").is_file(),
        "Unexpected package"
    );
    fn copy(from: &Path, to: &Path) -> Result<()> {
        for entry in fs::read_dir(from)? {
            let entry = entry?;
            let path = to.join(entry.file_name());
            ensure!(!path.is_symlink(), "Linked destination");
            if entry.path().is_dir() {
                copy(&entry.path(), &path)?
            } else {
                write(path, fs::read(entry.path())?)?
            }
        }
        Ok(())
    }
    for item in ["themes", "templates", "icons"] {
        copy(&stage.join(item), &root.join(item))?
    }
    let exe = root.join("dist/OmarchyThemeSystem.exe");
    let old = exe.with_extension(format!("previous-{}", env!("CARGO_PKG_VERSION")));
    fs::rename(&exe, &old)?;
    if let Err(e) = fs::rename(stage.join("dist/OmarchyThemeSystem.exe"), &exe) {
        fs::rename(old, exe)?;
        return Err(e.into());
    }
    write(root.join("VERSION"), &tag)?;
    Ok(format!(
        "Updated to {tag}. Exit the tray app and reopen Omarchy."
    ))
}

#[cfg(test)]
mod tests {
    use super::*;

    fn archive(dir: &Path, names: &[&str]) -> Result<PathBuf> {
        let path = dir.join("a.zip");
        let mut z = zip::ZipWriter::new(fs::File::create(&path)?);
        for name in names {
            z.start_file(*name, zip::write::SimpleFileOptions::default())?;
            z.write_all(b"x")?;
        }
        z.finish()?;
        Ok(path)
    }

    #[test]
    fn unpack_finds_the_top_palette_and_rejects_escapes() -> Result<()> {
        let tmp = tempfile::tempdir()?;
        let out = tmp.path().join("out");
        let zip = archive(tmp.path(), &["r/old/colors.toml", "r/colors.toml"])?;
        assert_eq!(unpack(&zip, &out)?, out.join("r/colors.toml"));
        for bad in ["../colors.toml", "a:b/colors.toml", "C:/colors.toml"] {
            let zip = archive(tmp.path(), &[bad])?;
            assert!(unpack(&zip, &tmp.path().join("bad")).is_err(), "{bad}");
        }
        assert!(!tmp.path().join("colors.toml").exists());
        assert!(version("v2.10.0")? > version("2.9.9\n")?);
        Ok(())
    }
}
