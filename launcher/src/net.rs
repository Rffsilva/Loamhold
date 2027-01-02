//! Getting things from GitHub: what the newest version is, and parts of files.

use std::fs::{File, OpenOptions};
use std::io::{Read, Seek, SeekFrom, Write};
use std::path::Path;
use std::sync::atomic::{AtomicU64, AtomicUsize, Ordering};
use std::sync::{Mutex, OnceLock};
use std::time::Duration;

use ureq::http::{Response, StatusCode};
use ureq::tls::{RootCerts, TlsConfig};
use ureq::{Agent, Body};

pub type Result<T> = std::result::Result<T, String>;

/// Parts downloaded at the same time, and how big each is.
const WORKERS: usize = 4;
const PART: u64 = 4 << 20;
/// Tries in a row without a single new byte before giving up.
const TRIES: u32 = 5;

/// Where the releases are. Tests put a server of their own here.
#[derive(Clone)]
pub struct Feed {
    pub repo: String,
    pub api: String,
}

impl Default for Feed {
    fn default() -> Self {
        Feed {
            repo: "https://github.com/Rffsilva/Loamhold".into(),
            api: "https://api.github.com/repos/Rffsilva/Loamhold".into(),
        }
    }
}

impl Feed {
    /// The live version, from where "releases/latest" leads: unlike GitHub's API, that has no hourly limit.
    pub fn newest(&self) -> Result<String> {
        let url = format!("{}/releases/latest", self.repo);
        let r = agent(0).get(&url).call().map_err(|e| e.to_string())?;
        let to = r.headers().get("location").and_then(|l| l.to_str().ok()).unwrap_or_default();
        let v = to.rsplit_once("/loamhold-v").map(|(_, v)| v).unwrap_or_default();
        if v.is_empty() || !v.chars().all(|c| c.is_ascii_digit() || c == '.') {
            return Err("GitHub did not say what the newest version is".into());
        }
        Ok(v.into())
    }

    /// The game's zip for this kind of computer.
    pub fn zip(&self, version: &str) -> String {
        let os = if cfg!(target_os = "macos") { "mac" } else { "windows" };
        format!("{}/releases/download/loamhold-v{version}/Loamhold-{version}-{os}.zip", self.repo)
    }

    /// What is new in a version, as written on its release.
    pub fn notes(&self, version: &str) -> Result<String> {
        let text = text(&format!("{}/releases/tags/loamhold-v{version}", self.api))?;
        let v: serde_json::Value = serde_json::from_str(&text).map_err(|e| e.to_string())?;
        v["body"].as_str().map(str::to_string).ok_or_else(|| "no notes".into())
    }

    /// A file of the launcher's own release, whose address never changes.
    pub fn launcher(&self, file: &str) -> String {
        format!("{}/releases/download/launcher/{file}", self.repo)
    }
}

fn agent(redirects: u32) -> &'static Agent {
    static FOLLOW: OnceLock<Agent> = OnceLock::new();
    static STAY: OnceLock<Agent> = OnceLock::new();
    (if redirects == 0 { &STAY } else { &FOLLOW }).get_or_init(|| {
        Agent::config_builder()
            .user_agent(concat!("loamhold-launcher/", env!("CARGO_PKG_VERSION")))
            .tls_config(TlsConfig::builder().root_certs(RootCerts::PlatformVerifier).build())
            .max_redirects(redirects)
            .max_redirects_will_error(false)
            .timeout_connect(Some(Duration::from_secs(15)))
            .timeout_recv_response(Some(Duration::from_secs(30)))
            .timeout_per_read(Some(Duration::from_secs(30)))
            .build()
            .new_agent()
    })
}

pub fn text(url: &str) -> Result<String> {
    let mut r = agent(5).get(url).call().map_err(|e| e.to_string())?;
    r.body_mut().read_to_string().map_err(|e| e.to_string())
}

/// A whole small file, up to 100 MB.
pub fn bytes(url: &str) -> Result<Vec<u8>> {
    let mut r = agent(5).get(url).call().map_err(|e| e.to_string())?;
    r.body_mut().with_config().limit(100 << 20).read_to_vec().map_err(|e| e.to_string())
}

/// Bytes `from..to` of a file on the web.
fn range(url: &str, from: u64, to: u64) -> Result<Response<Body>> {
    let r = agent(5)
        .get(url)
        .header("Range", format!("bytes={from}-{}", to - 1))
        .call()
        .map_err(|e| e.to_string())?;
    if r.status() != StatusCode::PARTIAL_CONTENT {
        return Err(format!("the server sent {} instead of a part of the file", r.status()));
    }
    Ok(r)
}

/// How long a file on the web is.
pub fn length(url: &str) -> Result<u64> {
    let r = range(url, 0, 1)?;
    let total = r.headers().get("content-range").and_then(|h| h.to_str().ok()).and_then(|h| h.rsplit('/').next());
    total.and_then(|t| t.parse().ok()).ok_or_else(|| "the server did not say how long the file is".into())
}

/// Put these parts of a file on the web at the same places in `into`.
/// `got` grows with every byte. A dropped connection goes on where it stopped.
pub fn parts(url: &str, spans: &[(u64, u64)], into: &Path, got: &AtomicU64) -> Result<()> {
    let mut todo = Vec::new();
    for &(mut from, to) in spans {
        while from < to {
            let end = to.min(from + PART);
            todo.push((from, end));
            from = end;
        }
    }
    let next = AtomicUsize::new(0);
    let failed: Mutex<Option<String>> = Mutex::new(None);
    std::thread::scope(|s| {
        for _ in 0..WORKERS.min(todo.len()) {
            s.spawn(|| {
                while let Some(&(from, to)) = todo.get(next.fetch_add(1, Ordering::Relaxed)) {
                    if let Err(e) = part(url, from, to, into, got) {
                        next.store(todo.len(), Ordering::Relaxed);
                        failed.lock().unwrap().get_or_insert(e);
                    }
                }
            });
        }
    });
    failed.into_inner().unwrap().map_or(Ok(()), Err)
}

fn part(url: &str, mut from: u64, to: u64, into: &Path, got: &AtomicU64) -> Result<()> {
    let mut file: File = OpenOptions::new().write(true).open(into).map_err(|e| e.to_string())?;
    file.seek(SeekFrom::Start(from)).map_err(|e| e.to_string())?;
    let mut buf = vec![0; 64 << 10];
    let mut tries = 0;
    while from < to {
        let before = from;
        let broke = match range(url, from, to) {
            Err(e) => e,
            Ok(mut r) => {
                let mut body = r.body_mut().as_reader();
                loop {
                    match body.read(&mut buf) {
                        Ok(0) => break "the connection closed early".into(),
                        Err(e) => break e.to_string(),
                        Ok(n) => {
                            let n = n.min((to - from) as usize);
                            file.write_all(&buf[..n]).map_err(|e| format!("cannot save the download: {e}"))?;
                            from += n as u64;
                            got.fetch_add(n as u64, Ordering::Relaxed);
                            if from == to {
                                return Ok(());
                            }
                        }
                    }
                }
            }
        };
        tries = if from > before { 0 } else { tries + 1 };
        if tries == TRIES {
            return Err(broke);
        }
        std::thread::sleep(Duration::from_millis(500 << tries));
    }
    Ok(())
}
