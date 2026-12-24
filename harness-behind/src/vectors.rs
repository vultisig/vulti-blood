//! `vectors/behind.tsv`: one case a line, tab-separated: the operation,
//! its inputs in the header's order (bytes as hex, numbers in decimal),
//! and the output as hex, `-` for `VB_NONE`.

use crate::gen::Case;
use std::path::PathBuf;

pub fn path() -> PathBuf {
    vb_kit::repo_root().join("vectors/behind.tsv")
}

fn hex(b: &[u8]) -> String {
    b.iter().map(|x| format!("{x:02x}")).collect()
}

fn unhex(s: &str) -> Vec<u8> {
    assert!(s.len() % 2 == 0, "whole bytes");
    (0..s.len()).step_by(2).map(|i| u8::from_str_radix(&s[i..i + 2], 16).expect("hex")).collect()
}

pub fn line(c: &Case, out: Option<&[u8]>) -> String {
    let args = match c {
        Case::Unseen { behind, me, roster, now } => format!("{}\t{me}\t{}\t{now}", hex(behind), hex(roster)),
        Case::OfDevices { devices, changes } => format!("{}\t{}", hex(devices), hex(changes)),
        Case::OfEntries { entries } => hex(entries),
    };
    format!("{}\t{args}\t{}\n", c.op(), out.map_or("-".into(), hex))
}

/// The file's cases and their golden outputs.
pub fn read() -> Vec<(Case, Option<Vec<u8>>)> {
    let text = std::fs::read_to_string(path()).expect("vectors/behind.tsv is there");
    text.lines()
        .map(|l| {
            let mut f: Vec<&str> = l.split('\t').collect();
            let out = f.pop().expect("an output");
            let c = match f[..] {
                ["unseen_devices", b, me, r, now] => Case::Unseen {
                    behind: unhex(b),
                    me: me.parse().expect("me"),
                    roster: unhex(r),
                    now: now.parse().expect("now"),
                },
                ["of_devices", d, c] => Case::OfDevices { devices: unhex(d), changes: unhex(c) },
                ["of_entries", e] => Case::OfEntries { entries: unhex(e) },
                _ => panic!("not a vectors line: {l}"),
            };
            (c, (out != "-").then(|| unhex(out)))
        })
        .collect()
}
