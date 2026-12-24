//! Writes vectors/genpass.tsv from the Rust reference at the pin.

use vb_genpass::{gen, vectors, RustRef};

fn main() {
    let cases = gen::cases();
    let text = vectors::write(&cases, &RustRef);
    std::fs::write(vectors::path(), &text).expect("vectors/genpass.tsv is written");
    let mut count = std::collections::BTreeMap::<&str, (usize, usize)>::new();
    for (c, l) in cases.iter().zip(text.lines()) {
        let e = count.entry(c.op()).or_default();
        e.0 += 1;
        e.1 += l.ends_with("\t-") as usize;
    }
    println!("vectors/genpass.tsv: {} cases, {} bytes", cases.len(), text.len());
    for (op, (n, none)) in count {
        println!("  {op}: {n}, {none} with no result");
    }
}
