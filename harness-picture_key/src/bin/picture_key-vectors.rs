//! Writes vectors/picture_key.txt from the reference, the same bytes every
//! run. `cargo run --release -p vb-picture_key --bin picture_key-vectors`

use vb_picture_key::{api::Direct, gen, vectors};

fn main() {
    let cases = gen::vector_cases();
    let file = vectors::write(&cases, &Direct);
    std::fs::write(vectors::path(), &file).expect("vectors/ is writable");
    println!("{}: {} cases, {} bytes", vectors::path().display(), cases.len(), file.len());
}
