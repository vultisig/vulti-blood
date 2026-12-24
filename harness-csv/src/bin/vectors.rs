//! Writes vectors/csv.jsonl from the Rust reference.

fn main() {
    let text = vb_csv::vectors::text();
    let path = vb_csv::vectors::path();
    std::fs::write(&path, &text).unwrap();
    println!(
        "{}: {} cases, {} bytes",
        path.display(),
        text.lines().count(),
        text.len()
    );
}
