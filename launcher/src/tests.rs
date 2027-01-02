//! Updates from a small server on this computer, which can also fail on purpose.

use std::collections::HashMap;
use std::io::{BufRead, BufReader, Write};
use std::net::TcpListener;
use std::path::PathBuf;
use std::sync::atomic::{AtomicU64, Ordering};
use std::sync::{Arc, Mutex};

use crate::game::Game;
use crate::net::Feed;
use crate::{net, own, zip};

const ROOT: &str = if cfg!(target_os = "macos") { "Loamhold.app" } else { "Loamhold" };
const PROGRAM: &str = if cfg!(target_os = "macos") { "Contents/MacOS/Loamhold" } else { "Loamhold.exe" };

fn temp(name: &str) -> PathBuf {
    let d = std::env::temp_dir().join(format!("loamhold-launcher-{}-{name}", std::process::id()));
    let _ = std::fs::remove_dir_all(&d);
    std::fs::create_dir_all(&d).unwrap();
    d
}

/// Bytes that do not pack well.
fn noise(seed: u64, n: usize) -> Vec<u8> {
    let mut x = seed.wrapping_mul(0x9E37_79B9_7F4A_7C15) | 1;
    (0..n)
        .map(|_| {
            x ^= x << 13;
            x ^= x >> 7;
            x ^= x << 17;
            x as u8
        })
        .collect()
}

fn make_zip(files: &[(&str, &[u8])]) -> Vec<u8> {
    let (mut out, mut list) = (Vec::new(), Vec::new());
    let root = format!("{ROOT}/");
    let named = files.iter().map(|(n, d)| (format!("{root}{n}"), *d));
    let all: Vec<(String, &[u8])> = std::iter::once((root.clone(), &[][..])).chain(named).collect();
    for (name, data) in &all {
        let mut z = flate2::write::DeflateEncoder::new(Vec::new(), flate2::Compression::fast());
        z.write_all(data).unwrap();
        let packed = z.finish().unwrap();
        let at = out.len() as u32;
        let mut same = vec![20, 0, 0, 0, 8, 0, 0, 0, 0, 0];
        for n in [crc32fast::hash(data), packed.len() as u32, data.len() as u32] {
            same.extend(n.to_le_bytes());
        }
        same.extend((name.len() as u16).to_le_bytes());
        same.extend([0, 0]);
        out.extend(b"PK\x03\x04");
        out.extend(&same);
        out.extend(name.as_bytes());
        out.extend(&packed);
        list.extend(b"PK\x01\x02\x14\x03");
        list.extend(&same);
        list.extend([0; 6]);
        list.extend((0o100755u32 << 16).to_le_bytes());
        list.extend(at.to_le_bytes());
        list.extend(name.as_bytes());
    }
    let at = out.len() as u32;
    out.extend(&list);
    out.extend(b"PK\x05\x06\0\0\0\0");
    out.extend([(all.len() as u16).to_le_bytes(); 2].concat());
    out.extend((list.len() as u32).to_le_bytes());
    out.extend(at.to_le_bytes());
    out.extend([0, 0]);
    out
}

struct Server {
    feed: Feed,
    files: Arc<Mutex<HashMap<String, Vec<u8>>>>,
    newest: Arc<Mutex<String>>,
    sent: Arc<AtomicU64>,
    /// This many answers stop half way.
    breaks: Arc<AtomicU64>,
}

impl Server {
    fn new() -> Server {
        let l = TcpListener::bind("127.0.0.1:0").unwrap();
        let at = format!("http://{}", l.local_addr().unwrap());
        let s = Server {
            feed: Feed { repo: at.clone(), api: at },
            files: Default::default(),
            newest: Default::default(),
            sent: Default::default(),
            breaks: Default::default(),
        };
        let (files, newest, sent, breaks) = (s.files.clone(), s.newest.clone(), s.sent.clone(), s.breaks.clone());
        std::thread::spawn(move || {
            for c in l.incoming().flatten() {
                let (files, newest, sent, breaks) = (files.clone(), newest.clone(), sent.clone(), breaks.clone());
                std::thread::spawn(move || {
                    let mut lines = BufReader::new(c.try_clone().unwrap()).lines().map_while(Result::ok);
                    let mut c = c;
                    let path = lines.next().unwrap_or_default().split(' ').nth(1).unwrap_or_default().to_string();
                    let mut range = None;
                    for l in lines.by_ref().take_while(|l| !l.is_empty()) {
                        if let Some(r) = l.to_lowercase().strip_prefix("range: bytes=") {
                            let (a, b) = r.split_once('-').unwrap();
                            range = Some((a.parse::<usize>().unwrap(), b.trim().parse::<usize>().unwrap() + 1));
                        }
                    }
                    if path == "/releases/latest" {
                        let v = newest.lock().unwrap();
                        let _ = write!(c, "HTTP/1.1 302 Found\r\nLocation: /releases/tag/loamhold-v{v}\r\nContent-Length: 0\r\nConnection: close\r\n\r\n");
                        return;
                    }
                    let files = files.lock().unwrap();
                    let Some(f) = files.get(&path) else {
                        let _ = write!(c, "HTTP/1.1 404 Not Found\r\nContent-Length: 0\r\nConnection: close\r\n\r\n");
                        return;
                    };
                    let (a, b) = range.unwrap_or((0, f.len()));
                    let b = b.min(f.len());
                    let what = if range.is_some() { "206 Partial Content" } else { "200 OK" };
                    let _ = write!(
                        c,
                        "HTTP/1.1 {what}\r\nContent-Length: {}\r\nContent-Range: bytes {a}-{}/{}\r\nConnection: close\r\n\r\n",
                        b - a,
                        b - 1,
                        f.len()
                    );
                    let cut = b - a > 1000 && breaks.try_update(Ordering::SeqCst, Ordering::SeqCst, |n| n.checked_sub(1)).is_ok();
                    let body = if cut { &f[a..a + (b - a) / 2] } else { &f[a..b] };
                    sent.fetch_add(body.len() as u64, Ordering::SeqCst);
                    let _ = c.write_all(body);
                });
            }
        });
        s
    }

    fn release(&self, version: &str, files: &[(&str, &[u8])]) {
        let path = self.feed.zip(version).strip_prefix(&self.feed.repo).unwrap().to_string();
        self.files.lock().unwrap().insert(path, make_zip(files));
        *self.newest.lock().unwrap() = version.into();
    }

    fn update(&self, g: &Game) -> net::Result<()> {
        let v = self.feed.newest()?;
        g.update(&self.feed.zip(&v), &v, &|_| ())
    }
}

fn holds(g: &Game, files: &[(&str, &[u8])]) {
    for (n, d) in files {
        assert_eq!(std::fs::read(g.dir().join(n)).ok().as_deref(), Some(*d), "{n}");
    }
}

#[test]
fn installs_then_fetches_only_what_changed() {
    let s = Server::new();
    let g = Game::open(temp("changed")).unwrap().unwrap();
    assert_eq!(g.version(), None);
    let (big, sound) = (noise(1, 9_000_000), noise(2, 3_000_000));
    let one: Vec<(&str, &[u8])> = vec![(PROGRAM, &big), ("game/a.luau", b"one"), ("game/gone", b"x"), ("game/s.wav", &sound), ("game/empty", b"")];
    s.release("0.9.0", &one);
    s.update(&g).unwrap();
    assert_eq!(g.version().as_deref(), Some("0.9.0"));
    holds(&g, &one);

    s.sent.store(0, Ordering::SeqCst);
    let two: Vec<(&str, &[u8])> = vec![(PROGRAM, &big), ("game/a.luau", b"two"), ("game/b/new", b"new"), ("game/moved.wav", &sound), ("game/empty", b"")];
    s.release("0.10.0", &two);
    s.update(&g).unwrap();
    assert_eq!(g.version().as_deref(), Some("0.10.0"));
    holds(&g, &two);
    assert!(!g.dir().join("game/gone").exists());
    assert!(!g.dir().join("game/s.wav").exists());
    let sent = s.sent.load(Ordering::SeqCst);
    assert!(sent < 400_000, "sent {sent} bytes for two small files");

    // A file somebody changed is put right again.
    std::fs::write(g.dir().join("game/a.luau"), b"bad").unwrap();
    s.update(&g).unwrap();
    holds(&g, &two);
    g.tidy();
    assert!(!g.home.join("old").exists() && !g.home.join("download").exists());
    std::fs::remove_dir_all(&g.home).unwrap();
}

#[test]
fn goes_on_after_a_dropped_connection() {
    let s = Server::new();
    let g = Game::open(temp("dropped")).unwrap().unwrap();
    let big = noise(3, 10_000_000);
    s.release("1.0.0", &[(PROGRAM, &big)]);
    s.breaks.store(6, Ordering::SeqCst);
    s.update(&g).unwrap();
    holds(&g, &[(PROGRAM, &big)]);
}

#[test]
fn a_failed_update_leaves_the_game_alone() {
    let s = Server::new();
    let g = Game::open(temp("failed")).unwrap().unwrap();
    let one: Vec<(&str, &[u8])> = vec![(PROGRAM, b"program"), ("game/a", b"one")];
    s.release("1.0.0", &one);
    s.update(&g).unwrap();
    // No zip for this kind of computer.
    *s.newest.lock().unwrap() = "1.1.0".into();
    assert!(s.update(&g).is_err());
    // A zip with a broken file in it.
    let fresh = noise(4, 5000);
    s.release("1.2.0", &[(PROGRAM, b"program"), ("game/a", &fresh)]);
    let path = s.feed.zip("1.2.0").strip_prefix(&s.feed.repo).unwrap().to_string();
    s.files.lock().unwrap().get_mut(&path).unwrap()[3000] ^= 0xff;
    assert!(s.update(&g).is_err());
    assert_eq!(g.version().as_deref(), Some("1.0.0"));
    holds(&g, &one);
}

#[test]
fn stopped_between_old_and_new() {
    let s = Server::new();
    let home = temp("stopped");
    let g = Game::open(home.clone()).unwrap().unwrap();
    s.release("1.0.0", &[(PROGRAM, b"program")]);
    s.update(&g).unwrap();
    assert!(Game::open(home.clone()).unwrap().is_none(), "two launchers at once");
    g.tidy();
    std::fs::create_dir(home.join("old")).unwrap();
    std::fs::rename(g.dir(), home.join("old").join(ROOT)).unwrap();
    assert_eq!(g.version(), None);
    drop(g);
    let g = Game::open(home).unwrap().unwrap();
    assert_eq!(g.version().as_deref(), Some("1.0.0"));
}

/// Needs a program that runs for a while: this test itself, waiting.
#[cfg(windows)]
#[test]
fn an_open_game_is_not_replaced() {
    if std::env::var_os("LAUNCHER_TEST_WAIT").is_some() {
        std::thread::sleep(std::time::Duration::from_secs(60));
        return;
    }
    let s = Server::new();
    let g = Game::open(temp("open")).unwrap().unwrap();
    let me = std::fs::read(std::env::current_exe().unwrap()).unwrap();
    s.release("1.0.0", &[(PROGRAM, &me), ("game/a", b"one")]);
    s.update(&g).unwrap();
    let mut c = std::process::Command::new(g.dir().join(PROGRAM))
        .args(["an_open_game_is_not_replaced", "--nocapture"])
        .env("LAUNCHER_TEST_WAIT", "1")
        .current_dir(g.dir())
        .spawn()
        .unwrap();
    std::thread::sleep(std::time::Duration::from_secs(1));
    s.release("1.1.0", &[(PROGRAM, &me), ("game/a", b"two")]);
    let e = s.update(&g).unwrap_err();
    assert!(e.contains("Close it"), "{e}");
    holds(&g, &[("game/a", b"one")]);
    assert_eq!(g.version().as_deref(), Some("1.0.0"));
    c.kill().unwrap();
    c.wait().unwrap();
    s.update(&g).unwrap();
    holds(&g, &[("game/a", b"two")]);
}

#[test]
fn a_zip_cannot_write_elsewhere() {
    for bad in ["../x", "game/../../x", "C:/x", "a\\b"] {
        let z = make_zip(&[(bad, b"x")]);
        let (from, to) = zip::directory(&z[z.len() - 22..]).unwrap();
        assert!(zip::entries(&z[from as usize..to as usize], from).is_err(), "{bad}");
    }
}

#[test]
fn versions() {
    assert!(own::newer("1.10.0", "1.9.3") && !own::newer("1.0.0", "1.0.0") && !own::newer("", "1.0.0"));
}
