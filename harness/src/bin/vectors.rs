//! Writes vectors/usage.jsonl: the golden answers of the usage seam, from
//! the Rust reference at the pin. One case a line:
//! `{"args":{...},"op":"add"|"entry"|"summary","out":<text or null>}`.
//! The same file on every run; `cargo test --test vectors` checks it.

use std::io::Write;
use vb_harness::gen;
use vb_harness::usage::RustRef;

fn main() {
    let path = concat!(env!("CARGO_MANIFEST_DIR"), "/../vectors/usage.jsonl");
    let mut text = Vec::new();
    let mut count = std::collections::BTreeMap::new();
    let mut none = 0;
    for c in gen::cases() {
        let out = gen::run(&RustRef, c.op, &c.args).expect("a generated case runs");
        none += out.is_none() as usize;
        *count.entry(c.op).or_insert(0usize) += 1;
        let line = serde_json::json!({"op": c.op, "args": c.args, "out": out});
        writeln!(text, "{line}").unwrap();
    }
    std::fs::write(path, &text).expect("vectors/usage.jsonl is written");
    let total: usize = count.values().sum();
    println!("vectors/usage.jsonl: {total} cases, {} bytes, {none} with no result", text.len());
    for (op, n) in count {
        println!("  {op}: {n}");
    }
}
