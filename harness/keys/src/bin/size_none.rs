//! The program of size_blood and size_rust without the operations.
fn main() {
    let a: Vec<String> = std::env::args().collect();
    println!("{}", a.len());
}
