//! The vectors file, vectors/idscan.jsonl: written and read back.

use crate::gen::{self, Case};
use crate::{Idscan, RustRef};
use serde_json::{json, Value};
use std::collections::BTreeMap;
use std::path::PathBuf;
use vb_kit::{Frame, Out, Reader};

pub fn path() -> PathBuf {
    vb_kit::repo_root().join("vectors/idscan.jsonl")
}

fn hex(b: &[u8]) -> String {
    b.iter().map(|x| format!("{x:02x}")).collect()
}

fn unhex(s: &str) -> Vec<u8> {
    (0..s.len() / 2)
        .map(|i| u8::from_str_radix(&s[i * 2..i * 2 + 2], 16).expect("hex"))
        .collect()
}

/// An ITEM (seam/idscan.h) as JSON.
fn item(b: &[u8]) -> Value {
    let mut r = Reader::new(b);
    assert_eq!(r.u8(), Some(1), "the tag");
    let (kind, title) = (r.str().unwrap(), r.str().unwrap());
    let fields: Vec<Value> = (0..r.count().unwrap())
        .map(|_| json!([r.str().unwrap(), r.str().unwrap()]))
        .collect();
    assert!(r.finished());
    json!({"kind": kind, "title": title, "fields": fields})
}

fn unitem(v: &Value) -> Vec<u8> {
    let s = |v: &Value| v.as_str().expect("text").to_string();
    let fields = v["fields"].as_array().expect("fields");
    let mut f = Frame::new();
    f.u8(1).str(&s(&v["kind"])).str(&s(&v["title"])).count(fields.len() as u32);
    for p in fields {
        f.str(&s(&p[0])).str(&s(&p[1]));
    }
    f.into_vec()
}

/// Whether a case's answer is the same whenever it is made: the reference
/// answers (it can panic), and no birth year is one that this century
/// reaches before 2060 (27 is 1927 in 2026 and 2027 a year later).
fn lasting(c: &Case) -> bool {
    match RustRef.run(c) {
        Out::Trapped0 => false,
        Out::None => true,
        Out::Bytes(b) => {
            let v = item(&b);
            let born = v["fields"].as_array().unwrap().iter().find(|f| f[0] == "birth");
            c.op != "mrz"
                || !born.is_some_and(|f| ("1927".."1960").contains(&f[1].as_str().unwrap()))
        }
    }
}

pub fn made() -> (String, String) {
    // The reference's panics are expected and left out: keep them quiet.
    let hook = std::panic::take_hook();
    std::panic::set_hook(Box::new(|_| {}));
    let cases = gen::vector_cases(lasting);
    std::panic::set_hook(hook);
    let mut text = String::new();
    let mut count: BTreeMap<&str, (usize, usize)> = BTreeMap::new();
    for c in &cases {
        let out = RustRef.run(c).into_bytes();
        let e = count.entry(c.op).or_default();
        e.0 += 1;
        e.1 += out.is_some() as usize;
        let shown: Vec<Value> = c
            .args
            .iter()
            .map(|a| match c.op {
                "aamva" => std::str::from_utf8(a).ok().into(),
                _ => crate::read_lines(a).into(),
            })
            .collect();
        let line = json!({
            "op": c.op,
            "args": c.args.iter().map(|a| hex(a)).collect::<Vec<_>>(),
            "text": shown,
            "out": out.as_deref().map(item),
        });
        text.push_str(&line.to_string());
        text.push('\n');
    }
    let mut note = format!("vectors/idscan.jsonl: {} cases, {} bytes", cases.len(), text.len());
    for (op, (n, some)) in count {
        note.push_str(&format!("\n  {op}: {n}, {some} with an item"));
    }
    (text, note)
}

/// The file's cases, each with the answer as the seam writes it.
pub fn read() -> Vec<(Case, Option<Vec<u8>>)> {
    std::fs::read_to_string(path())
        .expect("vectors/idscan.jsonl is there")
        .lines()
        .map(|l| {
            let v: Value = serde_json::from_str(l).expect("a case");
            let op = match v["op"].as_str().unwrap() {
                "mrz" => "mrz",
                "aamva" => "aamva",
                "printed" => "printed",
                op => panic!("no operation {op}"),
            };
            let args = v["args"].as_array().unwrap().iter().map(|a| unhex(a.as_str().unwrap())).collect();
            let out = (!v["out"].is_null()).then(|| unitem(&v["out"]));
            (Case { op, args }, out)
        })
        .collect()
}
