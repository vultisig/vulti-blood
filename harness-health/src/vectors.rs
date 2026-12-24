//! vectors/health.jsonl: one case a line,
//! `{"op":..,"now":..,"args":[..],"out":..}`. An input or a result is
//! `"t:<text>"` when it is UTF-8, else `"x:<hex>"`; `out` is null for
//! `VB_NONE`.

use crate::{Call, OPS};
use serde_json::{json, Value};
use std::path::PathBuf;

pub fn path() -> PathBuf {
    vb_kit::repo_root().join("vectors/health.jsonl")
}

fn write(b: &[u8]) -> Value {
    match std::str::from_utf8(b) {
        Ok(t) => json!(format!("t:{t}")),
        Err(_) => json!(format!(
            "x:{}",
            b.iter().map(|x| format!("{x:02x}")).collect::<String>()
        )),
    }
}

fn read(v: &Value) -> Vec<u8> {
    let s = v.as_str().expect("text");
    match s.split_at(2) {
        ("t:", t) => t.as_bytes().to_vec(),
        (_, x) => (0..x.len() / 2)
            .map(|i| u8::from_str_radix(&x[i * 2..i * 2 + 2], 16).unwrap())
            .collect(),
    }
}

pub fn line(c: &Call, out: Option<&[u8]>) -> String {
    json!({
        "op": c.op,
        "now": c.now,
        "args": c.args.iter().map(|a| write(a)).collect::<Vec<_>>(),
        "out": out.map(write),
    })
    .to_string()
}

pub fn load() -> Vec<(Call, Option<Vec<u8>>)> {
    let text =
        std::fs::read_to_string(path()).expect("vectors/health.jsonl: run the vectors binary");
    text.lines()
        .map(|l| {
            let v: Value = serde_json::from_str(l).unwrap();
            let op = OPS
                .into_iter()
                .find(|o| *o == v["op"])
                .expect("a known operation");
            let args = v["args"].as_array().unwrap().iter().map(read).collect();
            let out = (!v["out"].is_null()).then(|| read(&v["out"]));
            (Call::new(op, args, v["now"].as_u64().unwrap()), out)
        })
        .collect()
}
