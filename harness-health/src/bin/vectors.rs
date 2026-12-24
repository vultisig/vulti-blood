//! Writes vectors/health.jsonl from the Rust reference: the same bytes
//! every run.

use std::collections::BTreeMap;
use vb_health::{gen, vectors, Health, RustRef};

fn main() {
    let mut text = String::new();
    let mut count: BTreeMap<&str, (usize, usize)> = BTreeMap::new();
    for c in gen::cases() {
        let out = RustRef.run(&c);
        let n = count.entry(c.op).or_default();
        n.0 += 1;
        n.1 += out.is_none() as usize;
        text += &vectors::line(&c, out.as_deref());
        text.push('\n');
    }
    std::fs::write(vectors::path(), &text).expect("vectors/health.jsonl is written");
    println!(
        "vectors/health.jsonl: {} cases, {} bytes",
        count.values().map(|n| n.0).sum::<usize>(),
        text.len()
    );
    for (op, (n, none)) in count {
        println!("  {op}: {n}, {none} with no result");
    }
}
