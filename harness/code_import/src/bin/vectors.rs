//! Writes vectors/code_import.jsonl from the Rust reference.

fn main() {
    let text = vb_code_import::vectors::text();
    let path = vb_code_import::vectors::path();
    std::fs::write(&path, &text).expect("write the vectors");
    println!("{}: {} cases", path.display(), text.lines().count());
}
