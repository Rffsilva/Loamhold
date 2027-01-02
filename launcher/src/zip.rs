//! Just enough of the zip format to read single files out of a zip that is only partly downloaded.

use std::fs::File;
use std::io::{BufWriter, Read, Seek, SeekFrom, Write};
use std::path::Path;

use crate::net::Result;

/// The longest end record there can be: 22 bytes and a comment.
pub const TAIL: u64 = 22 + 65535;

#[derive(Clone, Debug)]
pub struct Entry {
    /// The path inside the zip, with `/` between the parts.
    pub name: String,
    pub crc: u32,
    pub size: u64,
    packed: u64,
    deflated: bool,
    pub at: u64,
    /// Where the next entry begins: this one is within `at..end`.
    pub end: u64,
    /// May it be run?
    #[cfg_attr(not(unix), allow(dead_code))]
    pub run: bool,
}

fn n16(b: &[u8], at: usize) -> u64 {
    u16::from_le_bytes([b[at], b[at + 1]]) as u64
}
fn n32(b: &[u8], at: usize) -> u64 {
    u32::from_le_bytes([b[at], b[at + 1], b[at + 2], b[at + 3]]) as u64
}

/// Where the list of files is, `(from, to)`, out of the zip's last bytes.
pub fn directory(tail: &[u8]) -> Result<(u64, u64)> {
    let end = (0..=tail.len().saturating_sub(22)).rev().find(|&i| tail[i..].starts_with(b"PK\x05\x06"));
    let e = &tail[end.filter(|_| tail.len() >= 22).ok_or("this is not a zip")?..];
    let (size, at) = (n32(e, 12), n32(e, 16));
    if at == u32::MAX as u64 || n16(e, 10) == 0xffff {
        return Err("the zip is too big for this launcher".into());
    }
    Ok((at, at + size))
}

/// The files in the list `b`, which begins at `start` in the zip. Folders are left out, and so are the
/// "._" files a Mac adds beside every file.
pub fn entries(mut b: &[u8], start: u64) -> Result<Vec<Entry>> {
    let mut all = Vec::new();
    while b.starts_with(b"PK\x01\x02") && b.len() >= 46 {
        let (name, extra, comment) = (n16(b, 28) as usize, n16(b, 30) as usize, n16(b, 32) as usize);
        let long = 46 + name + extra + comment;
        if b.len() < long {
            return Err("the zip's list of files is cut short".into());
        }
        let method = n16(b, 10);
        if method != 0 && method != 8 {
            return Err("the zip is packed in an unknown way".into());
        }
        all.push(Entry {
            name: String::from_utf8(b[46..46 + name].to_vec()).map_err(|_| "a file name is not UTF-8")?,
            crc: n32(b, 16) as u32,
            size: n32(b, 24),
            packed: n32(b, 20),
            deflated: method == 8,
            at: n32(b, 42),
            end: start,
            run: (n32(b, 38) >> 16) & 0o111 != 0,
        });
        b = &b[long..];
    }
    all.sort_by_key(|e| e.at);
    for i in 1..all.len() {
        all[i - 1].end = all[i].at;
    }
    all.retain(|e| !e.name.ends_with('/') && !e.name.rsplit('/').next().unwrap().starts_with("._"));
    if all.is_empty() {
        return Err("the zip is empty".into());
    }
    for e in &all {
        let odd = |p: &str| p.is_empty() || p == "." || p == ".." || p.contains(['\\', ':']);
        if e.name.split('/').any(odd) {
            return Err(format!("the zip holds a file with an odd name: {}", e.name));
        }
    }
    Ok(all)
}

/// Unpack one file, and check that it is whole.
pub fn unpack(zip: &mut File, e: &Entry, to: &Path) -> Result<()> {
    let io = |x: std::io::Error| format!("cannot unpack {}: {x}", e.name);
    let mut head = [0; 30];
    zip.seek(SeekFrom::Start(e.at)).map_err(io)?;
    zip.read_exact(&mut head).map_err(io)?;
    if !head.starts_with(b"PK\x03\x04") {
        return Err(format!("{} did not arrive whole", e.name));
    }
    zip.seek(SeekFrom::Current((n16(&head, 26) + n16(&head, 28)) as i64)).map_err(io)?;
    let packed = zip.take(e.packed);
    let mut from: Box<dyn Read> =
        if e.deflated { Box::new(flate2::read::DeflateDecoder::new(packed)) } else { Box::new(packed) };
    let mut out = BufWriter::new(File::create(to).map_err(io)?);
    let (mut crc, mut size) = (crc32fast::Hasher::new(), 0);
    let mut buf = [0; 32 << 10];
    loop {
        let n = from.read(&mut buf).map_err(io)?;
        if n == 0 {
            break;
        }
        crc.update(&buf[..n]);
        size += n as u64;
        out.write_all(&buf[..n]).map_err(io)?;
    }
    out.flush().map_err(io)?;
    if size != e.size || crc.finalize() != e.crc {
        return Err(format!("{} did not arrive whole", e.name));
    }
    #[cfg(unix)]
    if e.run {
        use std::os::unix::fs::PermissionsExt;
        std::fs::set_permissions(to, std::fs::Permissions::from_mode(0o755)).map_err(io)?;
    }
    Ok(())
}
