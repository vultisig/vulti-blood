//! `vectors/login_page.tsv`: one case a line, tab-separated: the
//! operation, its inputs in the header's order, and the output with its
//! tag byte, `-` for `VB_NONE`. Every field is ASCII, other bytes as
//! `\xNN` (Rust's `escape_ascii`); so an input that is `-` is no problem,
//! only the last field reads it as "none".

use crate::gen::Case;
use std::path::PathBuf;

pub fn path() -> PathBuf {
    vb_kit::repo_root().join("vectors/login_page.tsv")
}

pub fn line(c: &Case, out: Option<&[u8]>) -> String {
    let mut s = c.op.to_string();
    for a in &c.args {
        s.push('\t');
        s.push_str(&a.escape_ascii().to_string());
    }
    s.push('\t');
    match out {
        Some(o) => s.push_str(&o.escape_ascii().to_string()),
        None => s.push('-'),
    }
    s.push('\n');
    s
}

/// The undoing of `escape_ascii`.
fn unescape(s: &str) -> Vec<u8> {
    let b = s.as_bytes();
    let (mut v, mut i) = (Vec::new(), 0);
    while i < b.len() {
        if b[i] != b'\\' {
            v.push(b[i]);
            i += 1;
            continue;
        }
        i += 2;
        v.push(match b[i - 1] {
            b't' => b'\t',
            b'n' => b'\n',
            b'r' => b'\r',
            b'x' => {
                i += 2;
                u8::from_str_radix(&s[i - 2..i], 16).expect("two hex digits")
            }
            c => c,
        });
    }
    v
}

/// The file's cases and their golden outputs.
pub fn read() -> Vec<(Case, Option<Vec<u8>>)> {
    let text = std::fs::read_to_string(path()).expect("vectors/login_page.tsv is there");
    text.lines()
        .map(|l| {
            let mut f: Vec<&str> = l.split('\t').collect();
            let out = f.pop().expect("an output");
            let op = *crate::gen::OPS.iter().find(|o| **o == f[0]).expect("an operation");
            let args = f[1..].iter().map(|a| unescape(a)).collect();
            (Case { op, args }, (out != "-").then(|| unescape(out)))
        })
        .collect()
}
