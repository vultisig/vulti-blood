//! Writes vectors/usage.jsonl: the golden answers of the usage seam, from
//! the Rust reference at the pin. One case a line, every buffer in hex:
//! `{"a":"..","b":"..","now":N,"op":"add"|"entry"|"summary","out":".."|null}`
//! (`a` and `b` as in `gen::Case`: for `add` the notes before and the own
//! uses, for `entry` the records and the id, for `summary` the records).
//! The same file on every run; `cargo test --test vectors` checks it.

use std::io::Write;
use vb_harness::gen;
use vb_harness::usage::RustRef;

fn main() {
    let path = concat!(env!("CARGO_MANIFEST_DIR"), "/../../vectors/usage.jsonl");
    let mut text = Vec::new();
    let mut count = std::collections::BTreeMap::new();
    let mut none = 0;
    for c in gen::cases() {
        let out = c.run(&RustRef);
        none += out.is_none() as usize;
        *count.entry(c.op).or_insert(0usize) += 1;
        let line = serde_json::json!({
            "op": c.op, "a": gen::hex(&c.a), "b": gen::hex(&c.b), "now": c.now,
            "out": out.as_deref().map(gen::hex),
        });
        writeln!(text, "{line}").unwrap();
    }
    std::fs::write(path, &text).expect("vectors/usage.jsonl is written");
    let total: usize = count.values().sum();
    println!("vectors/usage.jsonl: {total} cases, {} bytes, {none} with no result", text.len());
    for (op, n) in count {
        println!("  {op}: {n}");
    }
}
