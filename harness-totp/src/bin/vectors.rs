//! Writes vectors/totp.txt: the golden answers of the totp seam, from the
//! Rust reference at the pin (`Case::line` is the format). The same file
//! on every run; `cargo test -p vb-totp` checks it.

use std::collections::BTreeMap;
use vb_totp::{gen, RustRef};

fn main() {
    let mut text = String::new();
    let mut count: BTreeMap<&str, (usize, usize)> = BTreeMap::new();
    for c in gen::cases() {
        let out = c.run(&RustRef);
        let e = count.entry(c.op()).or_default();
        e.0 += 1;
        e.1 += out.is_none() as usize;
        text.push_str(&c.line(out.as_deref()));
        text.push('\n');
    }
    std::fs::write(vb_kit::repo_root().join("vectors/totp.txt"), &text).expect("written");
    let total: usize = count.values().map(|e| e.0).sum();
    println!("vectors/totp.txt: {total} cases, {} bytes", text.len());
    for (op, (n, none)) in count {
        println!("  {op}: {n}, {none} with no result");
    }
}
