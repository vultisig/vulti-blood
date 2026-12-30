//! size_none, and the four operations from the Rust crates.
use vx_xchacha::rust;
fn main() {
    let a: Vec<u8> = std::env::args().map(|s| s.len() as u8).collect();
    let (key, nonce) = ([a[0]; 32], [a[0]; 24]);
    let mut sealed = vec![0u8; a.len() + 40];
    let mut back = vec![0u8; a.len()];
    let mut k = [0u8; 32];
    let mut r = rust::seal(&key, &nonce, b"", &a, &mut sealed) as i64;
    r += rust::open(&key, b"", &sealed, &mut back) as i64;
    r += rust::hkdf(b"", &a, b"x", &mut k) as i64;
    rust::hchacha20(&key, nonce[..16].try_into().unwrap(), &mut k);
    std::process::exit((r as i32 + k[0] as i32) & 127);
}
