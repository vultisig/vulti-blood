//! For its size once stripped: create, register and assert from blood.
use vpk_passkey::blood;
fn main() {
    let a: Vec<u8> = std::env::args().map(|s| s.len() as u8).collect();
    let j = blood::create("a.com", &a, "", "", 1, &[1; 48]).unwrap_or_default();
    let r = blood::register(&j, &[1; 32]).map_or(0, |v| v.len()) + blood::assert(&j, &[1; 32]).map_or(0, |v| v.len());
    std::process::exit((r & 127) as i32 + a[0] as i32 % 2);
}
