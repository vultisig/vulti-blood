//! The vectors file's lines (see src/bin/vectors.rs).

use crate::gen::Case;
use serde_json::{json, Value};
use std::path::PathBuf;

pub fn path() -> PathBuf {
    vb_kit::repo_root().join("vectors/item.jsonl")
}

fn enc(b: &[u8]) -> Value {
    match std::str::from_utf8(b) {
        Ok(s) => Value::from(s),
        Err(_) => json!({"hex": b.iter().map(|x| format!("{x:02x}")).collect::<String>()}),
    }
}

fn dec(v: &Value) -> Vec<u8> {
    match v {
        Value::String(s) => s.clone().into_bytes(),
        v => {
            let h = v["hex"].as_str().expect("a string or {hex}");
            (0..h.len()).step_by(2).map(|i| u8::from_str_radix(&h[i..i + 2], 16).unwrap()).collect()
        }
    }
}

pub fn line(c: &Case, out: Option<&[u8]>) -> String {
    let args: Vec<Value> = c.args.iter().map(|a| enc(a)).collect();
    json!({"op": c.op, "args": args, "out": out.map(enc)}).to_string()
}

/// (op, args, the answer) of every line of the file.
pub fn read() -> Vec<(String, Vec<Vec<u8>>, Option<Vec<u8>>)> {
    let text = std::fs::read_to_string(path()).expect("vectors/item.jsonl: run the vectors binary");
    text.lines()
        .map(|l| {
            let v: Value = serde_json::from_str(l).expect("a vectors line");
            let args = v["args"].as_array().unwrap().iter().map(dec).collect();
            let out = (!v["out"].is_null()).then(|| dec(&v["out"]));
            (v["op"].as_str().unwrap().to_owned(), args, out)
        })
        .collect()
}
