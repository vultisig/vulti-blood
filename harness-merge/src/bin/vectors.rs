//! Writes vectors/merge.jsonl from the Rust reference: one case a line,
//! `{"op", "docs", "out"}` (and `field`, `domains`), bytes that are not
//! UTF-8 as `{"hex"}`. The same bytes every run.

use vb_merge::gen::{cases, run, to_line};
use vb_merge::reference::RustRef;

fn main() {
    let cases = cases();
    let mut text = String::new();
    let mut with = 0;
    for c in &cases {
        let out = run(&RustRef, c);
        with += out.is_some() as usize;
        text.push_str(&to_line(c, out.as_deref()));
        text.push('\n');
    }
    let path = vb_kit::repo_root().join("vectors/merge.jsonl");
    std::fs::write(&path, &text).expect("vectors/merge.jsonl is written");
    println!("{} cases ({with} with a result), {} bytes: {}", cases.len(), text.len(), path.display());
}
