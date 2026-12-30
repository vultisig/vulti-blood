//! Writes blood/passkey/vectors_tests.blood (the path is the one argument).
fn main() {
    let path = std::env::args().nth(1).expect("the file to write");
    std::fs::write(&path, vpk_passkey::vectors::blood_tests()).unwrap();
    println!("wrote {path}");
}
