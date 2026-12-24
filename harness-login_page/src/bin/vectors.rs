//! Writes vectors/login_page.tsv, the golden answers of the Rust
//! reference: the same bytes on every run.

use std::collections::BTreeMap;
use vb_login_page::{gen, vectors, RustRef};

fn main() {
    let (mut text, mut count) = (String::new(), BTreeMap::new());
    for c in gen::cases() {
        let out = gen::run(&RustRef, &c);
        // Cases, with an address, the operation's none, not UTF-8.
        let n: &mut [usize; 4] = count.entry(c.op).or_default();
        n[0] += 1;
        n[match out.as_deref() {
            None => 3,
            Some([0]) => 2,
            Some(_) => 1,
        }] += 1;
        text.push_str(&vectors::line(&c, out.as_deref()));
    }
    std::fs::write(vectors::path(), &text).expect("vectors/login_page.tsv is written");
    println!("vectors/login_page.tsv: {} cases, {} bytes", text.lines().count(), text.len());
    for (op, [n, some, none, bad]) in count {
        println!("  {op}: {n} ({some} with an address, {none} none, {bad} not UTF-8)");
    }
}
