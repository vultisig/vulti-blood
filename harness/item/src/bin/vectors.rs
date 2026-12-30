//! Writes vectors/item.jsonl: the Rust reference's answers at the pin, one
//! case a line, the same file every run.
//! `{"op":..,"args":[..],"out":..}`: bytes that are UTF-8 as a string,
//! others as `{"hex":..}`, no result as null.

use vb_item::{gen, reference::RustRef, vectors, ItemOps};

fn main() {
    let mut text = String::new();
    let mut count = std::collections::BTreeMap::new();
    let mut none = 0;
    for c in gen::cases() {
        let args: Vec<&[u8]> = c.args.iter().map(Vec::as_slice).collect();
        let out = RustRef.run(c.op, &args);
        none += out.is_none() as usize;
        *count.entry(c.op).or_insert(0usize) += 1;
        text += &vectors::line(&c, out.as_deref());
        text.push('\n');
    }
    std::fs::write(vectors::path(), &text).expect("vectors/item.jsonl is written");
    let total: usize = count.values().sum();
    println!("vectors/item.jsonl: {total} cases, {} bytes, {none} with no result", text.len());
    println!("{count:?}");
}
