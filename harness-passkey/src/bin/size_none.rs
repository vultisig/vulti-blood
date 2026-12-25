//! For its size once stripped: nothing of a passkey (the baseline).
fn main() {
    let a: Vec<u8> = std::env::args().map(|s| s.len() as u8).collect();
    let r = a.len();
    std::process::exit((r & 127) as i32 + a[0] as i32 % 2);
}
