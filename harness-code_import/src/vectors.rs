//! vectors/code_import.jsonl: one case a line,
//! `{"name":..,"op":..,"in":[hex,..],"out":hex or null}`.

use crate::{gen, reference::Reference, Case, Seam};
use std::path::PathBuf;
use vb_kit::Rng;

pub fn path() -> PathBuf {
    vb_kit::repo_root().join("vectors/code_import.jsonl")
}

pub fn hex(b: &[u8]) -> String {
    b.iter().map(|x| format!("{x:02x}")).collect()
}

fn unhex(s: &str) -> Vec<u8> {
    assert!(s.len().is_multiple_of(2));
    (0..s.len() / 2)
        .map(|i| u8::from_str_radix(&s[i * 2..i * 2 + 2], 16).expect("hex"))
        .collect()
}

/// The cases of the file: the edges by name, then random ones.
pub fn cases() -> Vec<(String, Case)> {
    let mut out = gen::edges();
    let mut r = Rng::new(0xC0DE_1009);
    for i in 0..800 {
        let (c, damaged) = gen::case(&mut r);
        out.push((format!("random {i}{}", if damaged { ", damaged" } else { "" }), c));
    }
    for i in 0..200 {
        let (entries, codes) = gen::plan_sites(&mut r);
        out.push((format!("random sites {i}"), gen::plan_case(&entries, &codes)));
    }
    out
}

pub fn text() -> String {
    let mut s = String::new();
    for (name, c) in cases() {
        let ins: Vec<String> = c.inputs().iter().map(|b| hex(b)).collect();
        let out = Reference.call(&c).into_bytes().map(|b| hex(&b));
        let line = serde_json::json!({ "name": name, "op": c.op(), "in": ins, "out": out });
        s.push_str(&line.to_string());
        s.push('\n');
    }
    s
}

/// The file's cases and answers.
#[allow(clippy::type_complexity)]
pub fn read() -> Vec<(String, Case, Option<Vec<u8>>)> {
    let p = path();
    let text = std::fs::read_to_string(&p).unwrap_or_else(|e| panic!("{}: {e}", p.display()));
    text.lines()
        .map(|l| {
            let v: serde_json::Value = serde_json::from_str(l).expect("a vector");
            let parts = v["in"].as_array().unwrap().iter().map(|x| unhex(x.as_str().unwrap()));
            let c = Case::from_parts(v["op"].as_str().unwrap(), parts.collect()).expect("a case");
            (v["name"].as_str().unwrap().into(), c, v["out"].as_str().map(unhex))
        })
        .collect()
}
