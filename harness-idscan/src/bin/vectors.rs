//! Writes vectors/idscan.jsonl: the golden answers of the idscan seam from
//! the Rust reference at the pin, one case a line:
//! `{"op":...,"args":[<hex>...],"text":[...],"out":{"kind","title","fields"}|null}`.
//! `args` are the framed inputs and what the tests use; `text` is the same
//! to read (null when it does not frame). The same file on every run.

use vb_idscan::vectors;

fn main() {
    let (text, note) = vectors::made();
    std::fs::write(vectors::path(), text).expect("vectors/idscan.jsonl is written");
    println!("{note}");
}
