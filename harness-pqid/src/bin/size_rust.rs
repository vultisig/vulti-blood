//! size_none, and public(), sign and verify from the Rust module.
use vq_pqid::rust;
fn main() {
    let a: Vec<u8> = std::env::args().map(|s| s.len() as u8).collect();
    let seed = [a[0]; 32];
    let (mut pk, mut sig) = (vec![0u8; 1952], vec![0u8; 3309]);
    let mut r = rust::public(&seed, &mut pk);
    r += rust::sign(&seed, &a, &seed, &mut sig);
    r += rust::verify(&pk, &a, &sig);
    std::process::exit((r + sig[0] as i32) & 127);
}
