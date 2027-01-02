//! The launcher itself: where it keeps things, and how it becomes its own newest version.

use std::path::PathBuf;
use std::process::Command;

use sha2::{Digest, Sha256};

use crate::net::{self, Feed, Result};

pub const VERSION: &str = env!("CARGO_PKG_VERSION");
/// Given to the launcher that an update starts, so that it does not look for one again.
pub const UPDATED: &str = "--updated";

/// The folder with the game in it.
pub fn home() -> Option<PathBuf> {
    let base = if cfg!(windows) {
        PathBuf::from(std::env::var_os("LOCALAPPDATA")?)
    } else {
        let sub = if cfg!(target_os = "macos") { "Library/Application Support" } else { ".local/share" };
        PathBuf::from(std::env::var_os("HOME")?).join(sub)
    };
    Some(base.join("Loamhold Launcher"))
}

/// "1.10.0" is newer than "1.9.3".
pub fn newer(a: &str, b: &str) -> bool {
    let n = |v: &str| v.split('.').map(|x| x.parse().unwrap_or(0)).collect::<Vec<u64>>();
    n(a) > n(b)
}

/// Replace this program with the newest one and start that. True when it did: this one must quit then.
pub fn update(feed: &Feed) -> Result<bool> {
    let about: serde_json::Value =
        serde_json::from_str(&net::text(&feed.launcher("version.json"))?).map_err(|e| e.to_string())?;
    if !newer(about["version"].as_str().unwrap_or_default(), VERSION) {
        return Ok(false);
    }
    let (file, sum) = if cfg!(target_os = "macos") {
        ("Loamhold-Launcher-mac.zip", &about["mac_sha256"])
    } else {
        ("Loamhold-Launcher.exe", &about["windows_sha256"])
    };
    let new = net::bytes(&feed.launcher(file))?;
    let is: String = Sha256::digest(&new).iter().map(|b| format!("{b:02x}")).collect();
    if Some(is.as_str()) != sum.as_str() {
        return Err("the new launcher did not arrive whole".into());
    }
    replace(&new)?;
    Ok(true)
}

/// On Windows a running program can't be overwritten, but it can be renamed.
#[cfg(not(target_os = "macos"))]
fn replace(new: &[u8]) -> Result<()> {
    let io = |e: std::io::Error| format!("cannot replace the launcher: {e}");
    let me = std::env::current_exe().map_err(io)?;
    let (fresh, old) = (me.with_extension("new"), me.with_extension("old"));
    std::fs::write(&fresh, new).map_err(io)?;
    #[cfg(unix)]
    std::fs::set_permissions(&fresh, std::os::unix::fs::PermissionsExt::from_mode(0o755)).map_err(io)?;
    let _ = std::fs::remove_file(&old);
    std::fs::rename(&me, &old).map_err(io)?;
    if let Err(e) = std::fs::rename(&fresh, &me) {
        let _ = std::fs::rename(&old, &me);
        return Err(io(e));
    }
    Command::new(&me).arg(UPDATED).spawn().map_err(io)?;
    Ok(())
}

/// Erase the launcher that an update replaced.
pub fn tidy() {
    if let Ok(me) = std::env::current_exe()
        && !cfg!(target_os = "macos")
    {
        let _ = std::fs::remove_file(me.with_extension("old"));
    }
}

#[cfg(target_os = "macos")]
pub use mac::*;

#[cfg(target_os = "macos")]
mod mac {
    use super::*;
    use std::path::Path;

    const APP: &str = "Loamhold Launcher.app";

    fn bundle() -> Option<PathBuf> {
        let exe = std::env::current_exe().ok()?;
        exe.ancestors().find(|p| p.extension().is_some_and(|e| e == "app")).map(Path::to_path_buf)
    }

    fn run(program: &str, args: &[&std::ffi::OsStr]) -> Result<()> {
        match Command::new(program).args(args).output() {
            Ok(o) if o.status.success() => Ok(()),
            Ok(o) => Err(String::from_utf8_lossy(&o.stderr).trim().to_string()),
            Err(e) => Err(format!("{program}: {e}")),
        }
    }

    fn start(app: &Path) -> Result<()> {
        run("/usr/bin/open", &["-n".as_ref(), app.as_ref(), "--args".as_ref(), UPDATED.as_ref()])
    }

    pub(super) fn replace(new: &[u8]) -> Result<()> {
        let io = |e: std::io::Error| format!("cannot replace the launcher: {e}");
        let app = bundle().ok_or("the launcher is not an app")?;
        // Beside the app, so that the exchange is two renames. A Mac runs an app straight out of
        // Downloads from a place that can't be written to: this fails there, until it is moved.
        let tmp = app.with_file_name(".Loamhold Launcher update");
        let _ = std::fs::remove_dir_all(&tmp);
        std::fs::create_dir(&tmp).map_err(io)?;
        let done = (|| {
            let zip = tmp.join("new.zip");
            std::fs::write(&zip, new).map_err(io)?;
            run("/usr/bin/ditto", &["-x".as_ref(), "-k".as_ref(), zip.as_ref(), tmp.as_ref()])?;
            run("/usr/bin/codesign", &["--verify".as_ref(), "--strict".as_ref(), tmp.join(APP).as_ref()])?;
            std::fs::rename(&app, tmp.join("old.app")).map_err(io)?;
            std::fs::rename(tmp.join(APP), &app).map_err(|e| {
                let _ = std::fs::rename(tmp.join("old.app"), &app);
                io(e)
            })
        })();
        let _ = std::fs::remove_dir_all(&tmp);
        done?;
        start(&app)
    }

    /// Is the launcher somewhere else than in an Applications folder?
    pub fn homeless() -> bool {
        bundle().is_some_and(|b| b.parent().and_then(Path::file_name).is_some_and(|d| d != "Applications"))
    }

    /// Copy the launcher to Applications and start it there.
    pub fn settle() -> Result<()> {
        let from = bundle().ok_or("the launcher is not an app")?;
        let own = PathBuf::from(std::env::var_os("HOME").unwrap_or_default()).join("Applications");
        let mut why = String::new();
        for folder in [PathBuf::from("/Applications"), own] {
            let to = folder.join(APP);
            let _ = std::fs::create_dir(&folder);
            match run("/usr/bin/ditto", &[from.as_ref(), to.as_ref()]) {
                Ok(()) => {
                    // It was already allowed to open. Left on, the mark would keep it from updating itself.
                    let _ = run("/usr/bin/xattr", &["-dr".as_ref(), "com.apple.quarantine".as_ref(), to.as_ref()]);
                    return start(&to);
                }
                Err(e) => why = e,
            }
        }
        Err(format!("Could not move to Applications: {why}"))
    }
}
