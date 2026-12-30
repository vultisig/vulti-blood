//! Writes vectors/behind.tsv, the golden answers of the Rust reference:
//! the same bytes on every run.

use std::collections::BTreeMap;
use vb_behind::{gen, vectors, RustRef};

fn main() {
    let (mut text, mut count) = (String::new(), BTreeMap::new());
    for c in gen::cases() {
        let out = c.run(&RustRef);
        let n: &mut [usize; 2] = count.entry(c.op()).or_default();
        n[0] += 1;
        n[1] += out.is_none() as usize;
        text.push_str(&vectors::line(&c, out.as_deref()));
    }
    std::fs::write(vectors::path(), &text).expect("vectors/behind.tsv is written");
    println!("vectors/behind.tsv: {} cases, {} bytes", text.lines().count(), text.len());
    for (op, [n, none]) in count {
        println!("  {op}: {n} ({none} VB_NONE)");
    }
}
