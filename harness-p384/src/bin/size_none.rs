//! The size of a program that does none of it: what the two below are
//! measured against.
fn main() {
    let a: Vec<u8> = std::env::args().map(|s| s.len() as u8).collect();
    std::process::exit(a.len() as i32);
}
