//! The game on this computer: which version is here, and making it the newest.
//!
//! Everything is in one folder of the launcher's own. The saves are not: the game keeps them
//! elsewhere, so they are the same as for a copy downloaded by hand.
//!
//! ```text
//! Loamhold.app or Loamhold/   the game
//! version                     which one it is
//! new/, download              an update on its way
//! old/                        the version before, until it is erased
//! ```

use std::collections::HashMap;
use std::fs::{self, File};
use std::io::{Read, Seek, SeekFrom};
use std::path::{Path, PathBuf};
use std::process::{Child, Command};
use std::sync::atomic::{AtomicU64, Ordering};
use std::time::Duration;

use crate::net::{self, Result};
use crate::zip::{self, Entry};

const ROOT: &str = if cfg!(target_os = "macos") { "Loamhold.app" } else { "Loamhold" };
const PROGRAM: &str = if cfg!(target_os = "macos") { "Contents/MacOS/Loamhold" } else { "Loamhold.exe" };
/// Unchanged bytes between two wanted parts that are fetched along: cheaper than asking twice.
const GAP: u64 = 128 << 10;

#[derive(Clone, Copy, Debug, PartialEq)]
pub enum Step {
    /// Looking at what is already here.
    Comparing,
    Downloading { got: u64, all: u64 },
    /// From 0 to 1.
    Unpacking(f32),
}

pub struct Game {
    pub home: PathBuf,
    /// Held while the launcher is open, so that two of them never update at once.
    _lock: File,
}

impl Game {
    /// None when another launcher has it.
    pub fn open(home: PathBuf) -> Result<Option<Game>> {
        let io = |e: std::io::Error| format!("cannot use {}: {e}", home.display());
        fs::create_dir_all(&home).map_err(io)?;
        let lock = File::create(home.join("lock")).map_err(io)?;
        match lock.try_lock() {
            Ok(()) => {}
            Err(fs::TryLockError::WouldBlock) => return Ok(None),
            Err(fs::TryLockError::Error(e)) => return Err(io(e)),
        }
        let g = Game { home, _lock: lock };
        // Stopped in the middle of the exchange last time: the old one goes back.
        if !g.dir().exists() && g.home.join("old").join(ROOT).exists() {
            let _ = fs::rename(g.home.join("old").join(ROOT), g.dir());
        }
        Ok(Some(g))
    }

    pub fn dir(&self) -> PathBuf {
        self.home.join(ROOT)
    }

    pub fn version(&self) -> Option<String> {
        let v = fs::read_to_string(self.home.join("version")).ok()?;
        self.dir().join(PROGRAM).is_file().then(|| v.trim().to_string())
    }

    /// Erase what an update left behind. The game does not wait for it.
    pub fn tidy(&self) {
        let _ = fs::remove_dir_all(self.home.join("old"));
        let _ = fs::remove_dir_all(self.home.join("new"));
        let _ = fs::remove_file(self.home.join("download"));
    }

    /// Make the game here the one in the zip at `url`. Only files that differ are downloaded.
    /// Until the very end the game that is here stays as it is.
    pub fn update(&self, url: &str, version: &str, tell: &(dyn Fn(Step) + Sync)) -> Result<()> {
        self.tidy();
        tell(Step::Comparing);
        let part = self.home.join("download");
        let io = |e: std::io::Error| format!("cannot save the update: {e}");

        // The zip's own list of files comes first.
        let size = net::length(url)?;
        File::create(&part).and_then(|f| f.set_len(size)).map_err(io)?;
        let none = AtomicU64::new(0);
        let tail = (size.saturating_sub(zip::TAIL), size);
        net::parts(url, &[tail], &part, &none)?;
        let (from, to) = zip::directory(&read(&part, tail)?)?;
        if to > size {
            return Err("the zip did not arrive whole".into());
        }
        net::parts(url, &[(from, to)], &part, &none)?;
        let entries = zip::entries(&read(&part, (from, to))?, from)?;
        if let Some(e) = entries.iter().find(|e| e.name.split('/').next() != Some(ROOT)) {
            return Err(format!("the zip holds something that is not the game: {}", e.name));
        }

        // What is here already, by what is in it: a file that only moved counts too.
        let here = self.here(&entries);
        let old = |e: &Entry| here.get(&(e.size, e.crc));
        let wanted: Vec<&Entry> = entries.iter().filter(|e| old(e).is_none()).collect();
        let mut spans: Vec<(u64, u64)> = Vec::new();
        for e in &wanted {
            match spans.last_mut() {
                Some(s) if e.at <= s.1 + GAP => s.1 = e.end,
                _ => spans.push((e.at, e.end)),
            }
        }
        let all: u64 = spans.iter().map(|s| s.1 - s.0).sum();
        let got = AtomicU64::new(0);
        let done = AtomicU64::new(0);
        std::thread::scope(|s| {
            let fetching = s.spawn(|| {
                let r = net::parts(url, &spans, &part, &got);
                done.store(1, Ordering::Release);
                r
            });
            while done.load(Ordering::Acquire) == 0 {
                tell(Step::Downloading { got: got.load(Ordering::Relaxed), all });
                std::thread::sleep(Duration::from_millis(50));
            }
            fetching.join().unwrap()
        })?;

        let new = self.home.join("new");
        let mut zip = File::open(&part).map_err(io)?;
        let mut folder = PathBuf::new();
        for (i, e) in entries.iter().enumerate() {
            if i % 64 == 0 {
                tell(Step::Unpacking(i as f32 / entries.len() as f32));
            }
            let to = new.join(&e.name);
            if to.parent() != Some(&folder) {
                folder = to.parent().unwrap().into();
                fs::create_dir_all(&folder).map_err(io)?;
            }
            match old(e) {
                // The same file under two names costs no time and no space.
                Some(from) if fs::hard_link(from, &to).is_ok() => {}
                Some(from) => drop(fs::copy(from, &to).map_err(io)?),
                None => zip::unpack(&mut zip, e, &to)?,
            }
        }
        drop(zip);
        self.exchange(version)
    }

    /// The files of the game that is here and also in the new one, by size and checksum.
    fn here(&self, entries: &[Entry]) -> HashMap<(u64, u32), PathBuf> {
        // One that may be run and one that may not are never exchanged for each other: only the program is.
        let want: std::collections::HashSet<(u64, u32)> = entries.iter().map(|e| (e.size, e.crc)).collect();
        let sizes: std::collections::HashSet<u64> = want.iter().map(|w| w.0).collect();
        let mut files = Vec::new();
        let mut folders = vec![self.dir()];
        while let Some(d) = folders.pop() {
            for e in fs::read_dir(d).into_iter().flatten().flatten() {
                match e.file_type() {
                    Ok(t) if t.is_dir() => folders.push(e.path()),
                    Ok(t) if t.is_file() => files.push(e.path()),
                    _ => {}
                }
            }
        }
        let mut found = HashMap::new();
        for f in files {
            let Ok(size) = f.metadata().map(|m| m.len()) else { continue };
            if sizes.contains(&size)
                && let Ok(crc) = checksum(&f)
                && want.contains(&(size, crc))
            {
                found.insert((size, crc), f);
            }
        }
        found
    }

    fn exchange(&self, version: &str) -> Result<()> {
        let (cur, old, new) = (self.dir(), self.home.join("old"), self.home.join("new").join(ROOT));
        if !new.join(PROGRAM).is_file() {
            return Err("the update holds no game".into());
        }
        if cur.exists() {
            let busy = "Loamhold is open. Close it, then try again to update.";
            if self.running() {
                return Err(busy.into());
            }
            fs::create_dir_all(&old).map_err(|e| e.to_string())?;
            patient(|| fs::rename(&cur, old.join(ROOT))).map_err(|e| format!("{busy} ({e})"))?;
        }
        if let Err(e) = patient(|| fs::rename(&new, &cur)) {
            let _ = fs::rename(old.join(ROOT), &cur);
            return Err(format!("cannot put the update in place: {e}"));
        }
        fs::write(self.home.join("version"), version).map_err(|e| format!("cannot save the update: {e}"))
    }

    /// Is the game open? Windows does not let an open one be moved, so there the exchange itself finds out.
    fn running(&self) -> bool {
        cfg!(target_os = "macos")
            && Command::new("/usr/bin/pgrep")
                .arg("-f")
                .arg(self.dir().join(PROGRAM))
                .output()
                .is_ok_and(|o| o.status.success())
    }

    pub fn play(&self) -> Result<Child> {
        let mut c = if cfg!(target_os = "macos") {
            let mut c = Command::new("/usr/bin/open");
            c.arg(self.dir());
            c
        } else {
            let mut c = Command::new(self.dir().join(PROGRAM));
            c.current_dir(self.dir());
            c
        };
        c.spawn().map_err(|e| format!("Loamhold did not start: {e}"))
    }
}

/// A virus scanner may hold a fresh file for a moment.
fn patient(mut f: impl FnMut() -> std::io::Result<()>) -> std::io::Result<()> {
    for _ in 0..20 {
        if f().is_ok() {
            return Ok(());
        }
        std::thread::sleep(Duration::from_millis(150));
    }
    f()
}

fn read(path: &Path, (from, to): (u64, u64)) -> Result<Vec<u8>> {
    let mut b = vec![0; (to - from) as usize];
    let r = File::open(path).and_then(|mut f| {
        f.seek(SeekFrom::Start(from))?;
        f.read_exact(&mut b)
    });
    r.map(|_| b).map_err(|e| format!("cannot read the download: {e}"))
}

fn checksum(path: &Path) -> std::io::Result<u32> {
    let mut f = File::open(path)?;
    let mut h = crc32fast::Hasher::new();
    let mut buf = [0; 64 << 10];
    loop {
        match f.read(&mut buf)? {
            0 => return Ok(h.finalize()),
            n => h.update(&buf[..n]),
        }
    }
}
