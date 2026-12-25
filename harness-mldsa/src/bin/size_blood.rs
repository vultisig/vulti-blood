//! size_none, and key generation, signing and verification from Blood.
use vd_mldsa::blood;
fn main() {
    let a: Vec<u8> = std::env::args().map(|s| s.len() as u8).collect();
    let seed = [a[0]; 32];
    let (mut pk, mut sk, mut sig) = (vec![0u8; 1952], vec![0u8; 4032], vec![0u8; 3309]);
    let mut r = blood::keygen(&seed, &mut pk, &mut sk);
    r += blood::sign(&sk, &a, b"x", &seed, &mut sig);
    r += blood::verify(&pk, &a, b"x", &sig);
    std::process::exit((r + sig[0] as i32) & 127);
}
