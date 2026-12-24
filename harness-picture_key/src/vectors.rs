//! `vectors/picture_key.txt`: the reference's answers to the fixed cases of
//! gen.rs, one line each, in order: the case's name, its operation, its
//! numbers, the SHA-256 of its slices (each with its length before it), and
//! `none` or the answer's length and SHA-256. The inputs are pictures of
//! megabytes, so the file has their hashes and gen.rs makes them again; an
//! answer may hold a key (a made-up one), so it is there as a hash.
//! Pictures made with attack.rs go through the Mac's libm.

use crate::api::{Case, Seam};
use sha2::{Digest, Sha256};
use std::path::PathBuf;
use vb_kit::Out;

pub fn path() -> PathBuf {
    vb_kit::repo_root().join("vectors/picture_key.txt")
}

pub fn hex(d: &[u8]) -> String {
    d.iter().map(|b| format!("{b:02x}")).collect()
}

/// A line's part before the answer.
pub fn input(name: &str, c: &Case) -> String {
    let mut h = Sha256::new();
    for s in &c.slices {
        h.update((s.len() as u64).to_le_bytes());
        h.update(s);
    }
    let nums: Vec<String> = c.nums.iter().map(|n| n.to_string()).collect();
    let nums = if nums.is_empty() { "-".into() } else { nums.join(",") };
    format!("{name} {} {nums} {}", c.name(), hex(&h.finalize()))
}

pub fn answer(out: &Out) -> String {
    match out {
        Out::Bytes(b) => format!("{} {}", b.len(), hex(&Sha256::digest(b))),
        Out::None => "none".into(),
        Out::Trapped0 => "trap".into(),
    }
}

pub fn write(cases: &[(String, Case)], by: &impl Seam) -> String {
    let mut s = String::from("# name, operation, numbers, sha256 of the slices, then the answer's length and sha256\n");
    for (name, c) in cases {
        s += &format!("{} {}\n", input(name, c), answer(&by.run(c)));
    }
    s
}
